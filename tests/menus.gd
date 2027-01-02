extends SceneTree
## Exercise the actual player shell. To keep the renders, append
## -- /absolute/path/to/an/empty/folder to the Godot invocation.
const Main := preload("res://game/main.gd")
var shell := Main.new()
var app := Main.Player.new()
var surface := SubViewport.new()
var folder := "user://menus-%d"%Time.get_ticks_usec()
var output := ""
var form := ""
var failures := 0
var frames := 0
var actions := 0
var seen := {}
var small := {}
var tours := 0

func _initialize() -> void:
	app.introductions=false # Returning player. See stories and campaign_input for first visits.
	call_deferred("review")

func check(condition: bool, reason: String) -> void:
	if not condition:
		printerr("FAIL ",form," ",app.screen," ",reason)
		failures+=1

func verify_contrast() -> void:
	var minimum := INF
	for pair: Array in [[app.WHITE,app.JADE[0]],[app.WHITE,app.WOOD[0]],[app.WHITE,app.ROSE[0]],
			[app.WHITE,app.DEEP],[app.PLUM,app.CREAM[0]],[app.PLUM,app.GOLD[0]],[app.DEEP,app.CREAM[0]],
			[app.MUTED,app.PARCHMENT],[app.WHITE,app.SPRUCE],[app.DEEP,app.PARCHMENT],[app.EMERALD,app.CREAM[0]],[app.YELLOW,app.DEEP],[app.MINT,app.DEEP]]:
		var a: float=pair[0].srgb_to_linear().get_luminance()+0.05
		var b: float=pair[1].srgb_to_linear().get_luminance()+0.05
		var ratio := maxf(a,b)/minf(a,b)
		minimum=minf(minimum,ratio)
		check(ratio>=4.5,"Contrast %s %s"%[pair,ratio])
	print("Minimum measured palette contrast %.2f:1"%minimum)

func snap(label: String) -> void:
	if app.screen!="flight" and label!="return":
		app.age=2.4
	await process_frame
	app.queue_redraw()
	await RenderingServer.frame_post_draw
	frames+=1
	var transform := app.get_global_transform()
	var bounds := Rect2(Vector2.ZERO,surface.size).grow(1.0)
	var visible: Array[Rect2] = []
	for hit: Dictionary in app.hits:
		actions+=1
		if hit.id in ["skip","land"]:
			continue
		var target: Rect2 = transform * hit.rect
		var rect: Rect2 = transform * hit.surface
		check(bounds.encloses(rect),"Off screen %s %s"%[hit.id,rect])
		check(app.pick(hit.rect.get_center()).get("id","")==hit.id,"Obscured tap "+hit.id)
		for other in visible:
			var overlap := other.intersection(rect)
			check(minf(overlap.size.x,overlap.size.y)<3,"Overlapping artwork %s %s"%[hit.id,overlap])
		visible.append(rect)
		if minf(target.size.x,target.size.y)<47.9:
			small[form+" "+label+" "+hit.id]=floori(minf(target.size.x,target.size.y))
	seen[app.screen]=true
	if not output.is_empty():
		var path := output.path_join(form+"-"+label+".png")
		check(surface.get_texture().get_image().save_png(path)==OK,"Writing "+path)

func tour(shape: Vector2i, tag: String) -> void:
	form=tag
	# Start each viewport with its own clean profile so the first visit,
	# reward and detour are exercised on every shape.
	var local := folder.path_join(tag)
	app.book=Main.Player.Designs.new(local)
	app.profile_path=local+"/trail.cfg"
	app.profile=ConfigFile.new()
	app.load_campaign()
	app.load_route()
	tours+=1
	surface.size=shape
	shell.size=shape
	app.tabletop=tag=="tabletop"
	app.goto("title")
	shell.fit_screen()
	await snap("title")
	app.goto("world")
	await snap("world")
	check(app.hits.any(func(h: Dictionary) -> bool: return h.id=="area_next"),"Map starts inside the home subworld")
	check(not app.hits.any(func(h: Dictionary) -> bool: return h.id=="place2"),"Downtown is on the next detailed map")
	app.enter_place(1)
	await snap("world-locked")
	check(app.screen=="world" and app.world_stop==1 and app.route_index==0,"Locked place previews only")
	for i in range(1,7):
		app.turn_chart(1)
		app._process(.5)
		await snap("area%d"%i)
		check(app.area_id()==i and not app.hits.any(func(h: Dictionary) -> bool: return h.id=="explore"),"Future areas offer previews only")
	app.open_overview()
	app._process(.5)
	await snap("mexico")
	app.switch_region(false)
	app._process(.5)
	await snap("washington")
	app.enter_place(2)
	app._process(.6)
	check(app.screen=="world" and not app.overview and app.world_stop==2,"Inspect a locked area via overview")
	app.find_turing()
	check(app.world_stop==0,"Return to the current place")
	app.back()
	shell.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(app.screen=="quit","Back opens the exit question")
	await snap("exit-prompt")
	check(app.hits.map(func(h: Dictionary) -> String: return h.id)==["stay","exit"],"Only exit choices are active")
	shell.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	check(app.screen=="title","Switching apps cancels exit")
	app.goto("settings")
	await snap("settings")
	shell.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(app.screen=="title","Backing out of a menu never arms exit")
	for i in 21:
		app.complete[i]=true
		app.chapters[app.find_chapter(i)].count+=1
	app.route_index=21
	app.arrive(21,false)
	await snap("map")
	app.pan_map(Vector2(0,-110))
	await snap("scroll")
	app.open_section(1)
	app._process(1.0)
	await snap("stamps")
	app.directory()
	app.directory_page=3
	await snap("places")
	app.guide("title")
	await snap("guide")
	app.turn_guide(-1)
	await snap("last-guide")
	app.closet()
	await snap("outfits")
	app.change_style(1)
	await snap("locked")
	app.album()
	await snap("album")
	app.switch_album()
	await snap("keepsakes")
	app.edit_name()
	await snap("profile")
	app.goto("title")
	app.complete.clear()
	for visit in app.chapters:
		visit.count=0
	app.route_index=400
	app.travel(400)
	app.age=1.6
	await snap("plane")
	app.route_index=21
	app.start_level(21)
	await snap("walk")
	app.board.tap(app.board.run.state.y)
	await snap("selected")
	app.board.tap(13)
	app.board.advance_time(1.0)
	await snap("pickup")
	check(app.board.run.stacked()==0 and app.board.run.remaining()==0,"Fetch before rings")
	while app.screen=="walk" and app.board.run.turns<app.limit:
		app.board.tap(app.board.run.state.y)
		app.board.tap(24 if app.board.run.state.y==13 else 13)
		app.board.advance_time(1.0)
		if not app.board.run.state.y in [13,24] or app.board.selected:
			check(false,"Failed to retrace the first fetch")
			break
	check(app.screen=="lost" and app.board.visible and app.board.frozen,"Show an exhausted position")
	await snap("retry")
	app.guide("lost",app.course,0,app.board.run)
	await snap("retry-guide")
	app.daily_walk()
	await snap("daily")
	app.route_index=699
	app.start_level(699)
	app.board.tap(app.board.run.state.y)
	await snap("harvest")
	for action: int in app.book.answer.route:
		app.board.take_off(action)
		app.board.advance_time(2.0)
		if app.board.riding:
			app.board.skip_ride()
			await snap("harvest-two")
			break
	app.route_index=200
	app.start_level(200)
	for action: int in app.book.answer.route:
		app.board.take_off(action)
		app.board.advance_time(2.0)
		if app.board.riding:
			app.board.advance_time(1.7)
			await snap("elevator")
			app.board.skip_ride()
			break
	while app.screen=="walk" and app.board.run.turns<app.limit:
		app.board.take_off(10 if app.board.run.state.y==4 else 4)
		app.board.advance_time(1.0)
	check(app.screen=="lost" and app.board.floor_id==1,"Exhaust second board")
	await snap("retry-two")
	# The editor supports a busier combination than any shipped walk.
	# Carry an actual pickup through the exit into an 8×8 three-task board.
	var custom: Dictionary=app.book.levels[699].duplicate(true)
	var second_field: Dictionary=custom.boards[0]
	custom.boards=[{"size":4,"start":12,"goal":3,"blocked":[],"balls":[],"items":{5:"diagonal"}},second_field]
	app.course=custom
	app.limit=42
	app.selected=699
	app.retry()
	for target in [5,3]:
		app.board.take_off(target)
		app.board.advance_time(1.0)
	app.board.skip_ride()
	app.board.tap(app.board.run.state.y)
	check(app.goal_items().size()==3 and app.board.floor_id==1 and "diagonal" in app.board.run.powers(),"Three tasks and held power")
	await snap("power")
	app.power_pressed("diagonal")
	await snap("powered")
	app.route_index=400
	app.start_level(400)
	for action in app.book.answer.route:
		app.board.take_off(action)
		app.board.advance_time(2.0)
		if app.board.riding:
			app.board.advance_time(1.7)
			await snap("crossing")
			app.board.skip_ride()
			app.leave_attempt(true)
			await snap("confirm")
			break
	app.route_index=0
	app.start_level(0)
	app.board.tap(5)
	await snap("miss")
	app.board.tap(app.board.run.state.y)
	await snap("learn")
	for action in app.book.answer.route:
		app.board.take_off(action)
		app.board.advance_time(2)
	check(app.screen=="won","Result")
	await snap("win")
	await app.print_postcard()
	await snap("postcard")
	for i in range(1,9):
		app.book.current=i
		app.book.record_completion()
		app.complete[i]=true
		app.chapters[0].count+=1
	app.route_index=9
	app.start_level(9)
	for action in app.book.answer.route:
		app.board.take_off(action)
		app.board.advance_time(2)
	check(app.reward=="park" and app.book.favorite=="auto","Optional reward")
	await snap("reward")
	app.put_on_reward()
	await snap("wear")
	app.route_index=10
	app.start_level(10)
	for action in app.book.answer.route:
		app.board.take_off(action)
		app.board.advance_time(2)
	await snap("memory")
	app.album()
	await snap("record")
	app.route_index=21
	app.start_level(21)
	for action in app.book.answer.route:
		app.board.take_off(action)
		app.board.advance_time(2)
	app.age=0.23
	await snap("return")
	app.goto("title")
	await snap("continue")
	for file in DirAccess.get_files_at(local):
		DirAccess.remove_absolute(local.path_join(file))
	DirAccess.remove_absolute(local)

func review() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()>0:
		output=args[0]
		if not output.is_absolute_path() or DirAccess.make_dir_recursive_absolute(output)!=OK or not DirAccess.get_files_at(output).is_empty():
			printerr("Choose an empty output directory")
			quit(1)
			return
	app.book=Main.Player.Designs.new(folder)
	app.profile_path=folder+"/trail.cfg"
	shell.player=app
	root.add_child(surface)
	surface.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	surface.add_child(shell)
	app.audio.enabled=false
	app.set_process(false)
	app.board.set_process(false)
	app.clock=3.8
	verify_contrast()
	await tour(Vector2i(390,844),"phone")
	await tour(Vector2i(320,568),"narrow")
	await tour(Vector2i(844,390),"landscape")
	await tour(Vector2i(768,1024),"tablet")
	await tour(Vector2i(1024,768),"wide")
	await tour(Vector2i(713,817),"book")
	await tour(Vector2i(400,840),"tabletop")
	check(small.is_empty(),"Undersized tap targets")
	check(seen.size()==16,"Missing screen "+str(seen.keys()))
	surface.queue_free()
	await process_frame
	for file in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)
	print("Menu coverage: ",seen.keys(),", ",tours," sizes, ",frames," frames, ",actions," controls, ",failures," failures")
	if not small.is_empty():
		print("Tap areas below 48 preview pixels: ",small)
	quit(int(failures>0))
