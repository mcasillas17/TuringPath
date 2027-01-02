extends SceneTree
## Real-frame checks for animation, input and reduced motion. Optionally
## pass -- /absolute/path/to/an/empty/directory to keep the timing samples.
const Main := preload("res://game/main.gd")
const PHONE := Vector2i(390,844)
const TIMES := [0,80,180,350,800]
var app := Main.Player.new()
var shell := Main.new()
var viewport := SubViewport.new()
var profile := "user://motion-%d"%Time.get_ticks_usec()
var output := ""
var failures := 0
var samples := 0

func _initialize() -> void:
	app.introductions=false # Returning player. See stories and campaign_input for first visits.
	call_deferred("review")

func expect(ok: bool, reason: String) -> void:
	if not ok:
		printerr("FAIL ",reason," on ",app.screen," at ",app.age)
		failures+=1

func fit(shape: Vector2i) -> void:
	viewport.size=shape
	shell.size=shape
	shell.fit_screen()

func control(id: String) -> Rect2:
	for hit: Dictionary in app.hits:
		if hit.id==id:
			return hit.surface
	expect(false,"Missing "+id)
	return Rect2()

func capture(label: String, ms: int) -> Image:
	app.age=ms/1000.0
	await process_frame
	app.queue_redraw()
	await RenderingServer.frame_post_draw
	var img := viewport.get_texture().get_image()
	samples+=1
	if not output.is_empty():
		expect(img.save_png(output.path_join("%s-%03d.png"%[label,ms]))==OK,"Write sample")
	return img

func sequence(label: String, id: String) -> void:
	var first: Rect2
	var opening: PackedByteArray
	var last := 0
	for t: int in TIMES:
		if app.screen=="walk":
			app.board.advance_time((t-last)/1000.0)
		last=t
		var image := await capture(label,t)
		var r := control(id)
		if t==0:
			first=r
			opening=image.get_data()
		if t==180:
			expect(opening!=image.get_data(),label+" animates")
		expect(r==first and app.pick(r.get_center()).get("id")==id,label+" keeps its primary action fixed")
	app.ambient_motion=false
	app.board.ambient_motion=false
	var still := await capture(label+"-still",0)
	var later := await capture(label+"-still",800)
	expect(still.get_data()==later.get_data(),label+" is stationary with ambient motion off")
	app.ambient_motion=true
	app.board.ambient_motion=true

func finish(actions: Array) -> void:
	for action: int in actions:
		app.board.take_off(action)
		app.board.advance_time(2.0)
		if app.board.riding:
			app.board.skip_ride()
	expect(app.screen=="won","Solver reaches result")

func review() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		output=args[0]
		if not output.is_absolute_path() or DirAccess.make_dir_recursive_absolute(output)!=OK or not DirAccess.get_files_at(output).is_empty():
			printerr("Choose an empty sample directory")
			quit(1)
			return
	app.book=app.Designs.new(profile)
	app.profile_path=profile+"/profile.cfg"
	shell.player=app
	root.add_child(viewport)
	viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	viewport.add_child(shell)
	app.set_process(false)
	app.board.set_process(false)
	app.audio.enabled=false
	fit(PHONE)
	app.goto("title")
	await sequence("title","play")
	# Exercise the actual refresh scheduler, independently of forced captures.
	app.age=0
	for i in 12:
		app._process(1.0/60)
		expect(app.last_redraw==app.clock,"Entrance refreshes on each tick")
	app._process(0.65)
	app._process(0.01)
	expect(app.last_redraw<app.clock,"Idle redraw throttling resumes")
	app.route_index=0
	app.start_level(0)
	expect(app.board.attention_time>0 and app.board.highlights().is_empty(),"First cue never selects")
	await sequence("walk","again")
	expect(app.board.attention_time==0 and not app.board.selected,"Opening cue retires by itself")
	app.board.tap(5)
	expect(app.board.attention_time>0 and app.board.run.turns==0,"Miss cues Turing without moving")
	app.board.tap(app.board.run.state.y)
	expect(app.board.attention_time==0 and app.board.selected,"Selection immediately removes ear marks")
	app.board.tap(5)
	app.board.advance_time(1.0)
	expect(app.walk_cue()=="Tap Turing again","First walk explains reselection")
	app.retry()
	expect(not app.entering and app.board.attention_time==0,"Instant restart")
	finish(app.book.answer.route)
	await sequence("first","nextwalk")
	await capture("rotate",80)
	fit(Vector2i(713,817))
	await capture("book",100)
	expect(app.spread() and app.pick(control("nextwalk").get_center()).get("id")=="nextwalk","Resize during entrance")
	fit(PHONE)
	app.route_index=0
	app.start_level(0)
	finish(app.book.answer.route)
	await sequence("replay","nextwalk")
	for i in range(1,9):
		app.book.current=i
		app.book.record_completion()
		app.complete[i]=true
		app.chapters[0].count+=1
	app.route_index=9
	app.start_level(9)
	finish(app.book.answer.route)
	expect(app.reward=="park","Reward is available")
	await sequence("reward","nextwalk")
	app.route_index=10
	app.start_level(10)
	finish(app.book.answer.route)
	app.route_index=21
	app.start_level(21)
	expect(app.board.attention_time==0 and app.board.highlights().is_empty(),"Quiet park start")
	app.board.tap(24)
	app.board.tap(13)
	app.board.advance_time(1.0)
	expect(not app.last_pickup.is_empty(),"Collecting a ball gives feedback")
	app._process(1.5)
	expect(app.last_pickup.is_empty(),"Pickup releases the instruction line")
	app.retry()
	finish(app.book.answer.route)
	await sequence("basket","nextwalk")
	app.goto("card")
	app.goto("won")
	expect(not app.entering,"Postcard return skips celebration")
	app.daily_walk()
	finish(app.Solver.solve(app.course).route)
	await sequence("daily","nextwalk")
	app.route_index=200
	app.start_level(200)
	for action: int in app.book.answer.route:
		app.board.take_off(action)
		app.board.advance_time(2.0)
		if app.board.riding:
			app.board.skip_ride()
			break
	expect(app.board.floor_id==1 and app.board.attention_time==0 and app.board.highlights().is_empty(),"Quiet arrival on board two")
	await capture("board-two",500)
	app.route_index=699
	app.start_level(699)
	app.board.tap((app.board.run.state.y+1)%64)
	await capture("crowded",0)
	expect(not app.board.selected and app.board.attention_tile==app.board.run.state.y,"Miss cues Turing on a dense board")
	app.load_route()
	app.start_level(0)
	finish(app.book.answer.route)
	await capture("instant",0)
	var point := control("nextwalk").get_center()
	app.begin(point)
	app.release_at(point)
	expect(app.screen=="walk" and app.selected==1,"Next walk accepts a tap on frame zero")
	viewport.queue_free()
	await process_frame
	for file in DirAccess.get_files_at(profile):
		DirAccess.remove_absolute(profile.path_join(file))
	DirAccess.remove_absolute(profile)
	print("Motion checks, ",samples," rendered samples, ",failures," failures")
	quit(int(failures>0))
