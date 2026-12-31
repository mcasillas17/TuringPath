extends SceneTree
const Player := preload("res://journey/player.gd")
const Designs := preload("res://core/designs.gd")
const Rules := Designs.Rules
var app: Player
var failures := 0
var folder := "user://journey-test-%d"%Time.get_ticks_usec()
var clicks := 0

func _initialize() -> void:
	call_deferred("start")

func expect(ok: bool, why: String) -> void:
	if not ok:
		failures+=1
		printerr("FAIL ",why)

func boot() -> void:
	app=Player.new()
	app.book=Designs.new(folder)
	app.profile_path=folder+"/trail.cfg"
	root.add_child(app)
	app.size=Vector2(432,844)
	app.audio.enabled=false
	app.board.set_process(false)
	await render()

func render() -> void:
	app.queue_redraw()
	await process_frame
	await process_frame

func click(point: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position=point
	motion.global_position=point
	root.push_input(motion,true)
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position=point
		event.global_position=point
		event.button_index=MOUSE_BUTTON_LEFT
		event.pressed=down
		root.push_input(event,true)
	clicks+=1
	await render()

func press(key: String) -> void:
	for hit: Dictionary in app.hits:
		if hit.id==key:
			await click(hit.rect.get_center())
			return
	expect(false,"Missing button '%s' on %s (got %s)"%[key,app.screen,app.hits.map(func(e: Dictionary) -> String: return e.id)])

func tile(index: int) -> void:
	await click(app.board.get_global_transform()*app.board.cell_center(index))

func key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode=code
	event.pressed=true
	root.push_input(event,true)
	await render()

func check_jump() -> void:
	var before := app.selected
	var resume := app.route_index
	var focus := app.focus_index
	await press("jump")
	expect(app.screen=="jump" and app.jump_index()==-1,"Empty walk lookup")
	for n in app.book.levels.size():
		app.jump_digits=str(n+1)
		expect(app.jump_index()==n,"Number resolves to walk %d"%(n+1))
	await press("digit_clear")
	await press("digit_0")
	await key(KEY_ENTER)
	expect(app.screen=="jump" and app.jump_index()==-1,"Reject zero")
	await press("digit_clear")
	for digit in ["8","4","1"]:
		await press("digit_"+digit)
	expect(app.jump_index()==-1 and not app.hits.any(func(h: Dictionary) -> bool: return h.id=="jump_play"),"Reject numbers past the last walk")
	await press("digit_erase")
	await press("digit_0")
	await press("back")
	expect(app.screen=="map" and app.selected==before and app.focus_index==focus,"Cancel preserves position")
	expect(app.profile.get_value("walk","next")==resume,"Preview leaves resume untouched")
	await press("jump")
	for digit in ["8","4","0"]:
		await press("digit_"+digit)
	await press("jump_play")
	expect(app.screen=="walk" and app.selected==839 and app.board.run.turns==0,"Start final walk without a flight")
	expect(app.course==app.book.levels[839] and app.limit==app.book.answer.limit,"Use the chosen design and move allowance")
	expect(app.complete.is_empty() and app.book.unlocked==["home"],"Lookup grants no wins or outfits")
	expect(app.profile.get_value("walk","last")==839 and app.profile.get_value("walk","next")==resume,"Jump stores a separate pin")
	await press("back")
	expect(app.screen=="map" and app.chapter==47 and app.focus_index==839,"Return to the chosen pin")
	await key(KEY_G)
	await key(KEY_1)
	await key(KEY_0)
	await key(KEY_0)
	await key(KEY_0)
	await key(KEY_ENTER)
	expect(app.screen=="jump" and app.jump_index()==-1,"No accidental start for 1000")
	await key(KEY_DELETE)
	await key(KEY_KP_2)
	await key(KEY_KP_3)
	await key(KEY_BACKSPACE)
	await key(KEY_KP_2)
	await key(KEY_KP_ENTER)
	expect(app.screen=="walk" and app.selected==21,"Numpad with correction")
	await press("back")
	await press("show")
	await key(KEY_6)
	await key(KEY_ESCAPE)
	expect(app.screen=="directory","Cancel to Destinations")
	await press("back")
	await press("home")
	await key(KEY_1)
	await key(KEY_ENTER)
	expect(app.screen=="walk" and app.selected==0,"Type directly from title")
	await press("back")

func check_recovery() -> void:
	# This puzzle permits fetching the ball before touching any ring.
	app.start_level(21)
	await render()
	var board := app.board
	var turn_limit := app.limit
	var image_rect := board.get_rect()
	await tile(13)
	expect(not board.selected and board.attention_tile==24 and board.attention_time>0,"Point back to Turing")
	await tile(24)
	expect(board.highlights().has(13) and not board.highlights().has(4),"Ball is a valid first target, red isn't")
	await tile(4)
	expect(board.selected and board.run.turns==0 and board.attention_tile==4,"Bad landing stays selected and costs nothing")
	await tile(13)
	board.advance_time(1)
	await render()
	expect(app.last_pickup=="Ball collected!" and board.run.stacked()==0,"Fetch feedback")
	for i in turn_limit-1:
		await tile(board.run.state.y)
		await tile(24 if i%2==0 else 13)
		board.advance_time(1)
		await render()
	expect(app.screen=="lost" and board.frozen and board.visible and board.get_rect()==image_rect,"Preserve the final board in place")
	var snapshot := board.run.state
	var tick := board._scenery_tick
	await tile(snapshot.y)
	board.advance_time(1)
	expect(board.run.state==snapshot and tick==board._scenery_tick and not board.selected,"Frozen board ignores input and animation")
	await press("guide")
	expect(app.guide_from=="lost" and app.tips[0][0]=="ring","Outstanding goal first after losing")
	await press("back")
	expect(app.screen=="lost" and board.visible and board.frozen,"Guide preserves retry context")
	await press("nextwalk")
	expect(app.screen=="walk" and not board.frozen and board.run.turns==0 and board.run.remaining()==1,"Fresh retry with all objectives")

func check_detour() -> void:
	await press("back")
	await key(KEY_6)
	await key(KEY_9)
	await key(KEY_7)
	expect(app.screen=="jump" and app.jump_index()==696,"697 waits for confirmation")
	await key(KEY_ENTER)
	expect(app.screen=="walk" and app.selected==696 and app.route_index==1,"Direct jump protects Continue")
	app.queue_free()
	await process_frame
	await boot()
	expect(app.selected==696 and app.route_index==1,"Both positions survive restart")
	await press("map")
	await press("route")
	expect(app.screen=="map" and app.selected==1 and app.focus_index==1,"Explicit return to the campaign")
	await press("home")
	await press("play")
	expect(app.selected==1 and app.screen=="walk","Continue opens first unsolved campaign walk")

func play_level(index: int) -> void:
	app.start_level(index)
	await render()
	var route: Array=app.book.answer.route
	var board := app.board
	for action: int in route:
		if app.screen!="walk":
			break
		await tile(board.run.state.y)
		expect(board.selected,"Select Turing on %d"%index)
		if action>=Rules.USE:
			await press("power_"+Rules.action_power(action))
			expect(board.powered,"Use pocket item")
		await tile(action%Rules.USE)
		expect(board.busy() and not board.selected,"Accept action %d on %d"%[action,index+1])
		board.advance_time(2.0)
		await render()
		if board.riding:
			await click(Vector2(215,380))
			expect(not board.riding and not board.selected,"Skippable crossing resets selection")
	expect(app.screen=="won" and app.complete.has(index),"Won on %d"%[index+1])

func check_inventory() -> void:
	app.start_level(68)
	await render()
	for pickup in [28,20]:
		await tile(app.board.run.state.y)
		await tile(pickup)
		app.board.advance_time(1.0)
		await render()
	var run := app.board.run
	expect(run.powers()==["dash","diagonal"] and run.turns==2,"Carry both powers")
	await tile(run.state.y)
	await press("power_dash")
	expect(app.board.highlights()==run.targets("dash") and app.board.active_power=="dash","Select Dash")
	await press("power_diagonal")
	expect(app.board.highlights()==run.targets("diagonal") and app.board.active_power=="diagonal","Switch to Diagonal")
	await press("power_diagonal")
	expect(not app.board.powered and run.turns==2 and run.powers().size()==2,"Cancel without spending a turn")
	await press("power_dash")
	await tile(app.board.highlights()[0])
	app.board.advance_time(1.0)
	await render()
	expect(run.turns==3 and run.powers()==["diagonal"] and not app.board.selected,"One use costs one turn")
	await press("again")
	expect(app.board.run.turns==0 and app.board.run.powers().is_empty(),"Restart clears the whole inventory")

func start() -> void:
	root.size=Vector2i(432,844)
	await boot()
	await press("settings")
	expect(app.screen=="settings","Title settings button")
	await press("ambient")
	await press("travel")
	expect(not app.ambient_motion and not app.board.ambient_motion,"Disable decorative motion")
	expect(not app.travel_motion and not app.board.travel_motion,"Disable both crossings and flights")
	await press("back")
	app.travel(400)
	await render()
	expect(app.screen=="map" and app.selected==400,"Travel without flight")
	app.start_level(400)
	for action: int in app.book.answer.route:
		app.board.take_off(action)
		app.board.advance_time(2)
		if app.board.riding:
			app.board.advance_time(0.05)
			break
	expect(not app.board.riding and app.board.floor_id==1,"Short crossing")
	await render()
	var prior := app.board.run
	await press("again")
	expect(app.screen=="confirm","Restart warns before losing the second board")
	await press("stay")
	expect(app.screen=="walk" and app.board.run==prior,"Resume same attempt")
	await press("back")
	expect(app.screen=="confirm","Confirm leaving an unfinished puzzle")
	app.back()
	await render()
	expect(app.screen=="walk" and app.board.run==prior,"Back cancels leaving")
	await press("again")
	await press("confirm")
	expect(app.screen=="walk" and app.board.floor_id==0 and app.board.run.turns==0,"Retry from the beginning")
	app.goto("title")
	app.queue_free()
	await process_frame
	await boot()
	expect(not app.ambient_motion and not app.travel_motion,"Motion settings survive restart")
	app.toggle_setting("ambient")
	app.toggle_setting("travel")
	app.start_level(0)
	app.goto("title")
	await render()
	expect(app.chapters.size()==48 and app.book.levels.size()==840,"Three tours")
	await press("play")
	expect(app.screen=="walk","Play opens walk")
	await tile(5)
	expect(app.board.run.turns==0 and not app.board.busy(),"No auto-selection")
	var before_sound := app.board.run
	await press("quiet")
	expect(app.audio.enabled and app.board.run==before_sound,"Enable sound without leaving the board")
	await press("sound")
	expect(not app.audio.enabled and app.board.run==before_sound,"Mute without spending a move")
	await press("help")
	expect(app.screen=="guide" and not app.board.visible,"Guide hides the board")
	await press("back")
	expect(app.screen=="walk" and app.board.visible,"Resume")
	await press("back")
	expect(app.screen=="map","Back to the trail")
	await check_inventory()
	await press("back")
	await check_jump()
	await press("show")
	await press("next")
	expect(app.directory_page==1,"Next places")
	await press("next")
	await press("next")
	await press("dest12")
	expect(app.screen=="flight","Trip to Mexico")
	await press("land")
	expect(app.screen=="map" and app.region(app.chapter),"Skip flight")
	app.magnify(1.33,Vector2(216,390))
	var initial := app.camera_at
	app.begin(Vector2(213,411))
	app.drag_to(Vector2(208,635))
	app.release_at(Vector2(208,635))
	expect(app.camera_at!=initial and app.screen=="map","Drag map without entering level")
	expect(app.zoom>1.0,"Zoom")
	await press("home")
	await press("scarf")
	await press("next")
	expect(app.wardrobe_index==1 and app.book.unlocked==["home"],"Preview a locked bandana")
	await press("back")
	await press("book")
	await press("heart")
	app.name_box.text="Turing"
	await press("save")
	expect(app.author()=="Turing","Profile saved")
	await press("back")
	await press("daily")
	var day := app.day
	expect(not day.is_empty() and app.screen=="walk","New daily")
	for action: int in app.Solver.solve(app.course).route:
		app.board.tap(app.board.run.state.y)
		if action>=64:
			app.board.toggle_power(Rules.action_power(action))
		app.board.tap(action%64)
		app.board.advance_time(2)
	expect(app.screen=="won" and app.profile.has_section_key("daily",day) and app.complete.is_empty(),"Daily win independent of story")
	app.audio.enabled=true
	app.start_level(29)
	expect(not app.audio._last.has("car"),"No car at the park")
	app.start_level(40)
	expect(app.audio._last.has("car"),"Passing car on a city arrival")
	var cue := app.audio._next
	app.retry()
	expect(app.audio._next==cue,"No street sound on restart")
	app.audio.enabled=false
	for index in [0,9,21,29,40,52,54,68,70,74,80,87,90,100,140,200,210,260,537,695,839]:
		await play_level(index)
		if index==0:
			expect(app.first_memory and app.profile.get_value("memories","home").walk==1,"First place gets a memory")
			await check_recovery()
			await check_detour()
			await play_level(0)
			expect(not app.first_memory and app.route_index==1,"Replay preserves the trail and first memory")
		if index==9:
			expect(app.reward=="park" and app.book.favorite=="auto","Unlock doesn't auto-equip a favorite")
			await press("wear")
			expect(app.book.favorite=="park" and app.board.outfit=="park","Wear directly on the reward")
			expect(app.profile.get_value("memories","home").style=="home","Original outfit stays on the first memory")
	expect(app.book.unlocked==["home","park","redmond","orcas"],"Only reached milestones")
	app.wear("park")
	app.queue_free()
	await process_frame
	await boot()
	expect(app.author()=="Turing" and app.book.favorite=="park","Profile and outfit survive a restart")
	expect(app.complete.size()==21 and app.profile.has_section_key("daily",day),"Story and daily survive")
	expect(app.route_index==1 and app.selected==839,"Out-of-order wins never replace Continue")
	app.profile.erase_section_key("walk","last")
	app.profile.set_value("walk","next",696)
	app.load_route()
	expect(app.route_index==1 and app.selected==696,"Recover campaign and old map pin from legacy profile")
	app.queue_free()
	await process_frame
	for file in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)
	print("Player checks: ",clicks," clicks, ",failures," failures")
	quit(int(failures>0))
