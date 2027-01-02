extends SceneTree
const Player := preload("res://journey/player.gd")
const Designs := preload("res://core/designs.gd")
const Rules := Designs.Rules
var app: Player
var failures := 0
var folder := "user://journey-test-%d"%Time.get_ticks_usec()
var clicks := 0
var exits := 0

func _initialize() -> void:
	call_deferred("start")

func expect(ok: bool, why: String) -> void:
	if not ok:
		failures+=1
		printerr("FAIL ",why)

func boot() -> void:
	app=Player.new()
	app.introductions=false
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

func click(point: Vector2, cancel := false) -> void:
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
		event.canceled=cancel and not down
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

func check_no_lookup() -> void:
	for view in ["title","map","directory"]:
		app.goto(view)
		await render()
		for code in [KEY_G,KEY_6,KEY_KP_2,KEY_ENTER]:
			await key(code)
			expect(app.screen==view,"No keyboard walk lookup in "+view)
	app.goto("map")
	await render()
	expect(not app.hits.any(func(h: Dictionary) -> bool: return h.id=="jump"),"Map has no number button")

func check_recovery() -> void:
	app.route_index=21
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
	app.load_route()
	app.arrive(0,false)
	await render()
	await press("playpin")
	expect(app.screen=="walk" and app.selected==0 and app.route_index==1,"Replay protects Continue")
	app.queue_free()
	await process_frame
	await boot()
	expect(app.selected==0 and app.route_index==1,"Both positions survive restart")
	await press("map")
	expect(app.screen=="world" and app.world_stop==0,"The world opens at Continue")
	await press("place0")
	app._process(.6)
	await render()
	expect(app.screen=="map" and app.selected==1 and app.focus_index==1,"Explicit return to the campaign")
	await press("home")
	expect(app.screen=="world","Local trail returns to the world")
	await press("home")
	await press("play")
	expect(app.selected==1 and app.screen=="walk","Continue opens first unsolved campaign walk")

func play_level(index: int) -> void:
	# Stage the next walk for sparse mechanic and reward fixtures.
	if index not in app.complete:
		app.route_index=index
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
	app.route_index=68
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
	expect(app.screen=="confirm","Restart asks confirmation after 3+ turns")
	await press("confirm")
	expect(app.board.run.turns==0 and app.board.run.powers().is_empty(),"Restart clears the whole inventory")

func check_system_back() -> void:
	app.exit_requested.connect(func() -> void: exits+=1)
	app.system_back()
	await render()
	expect(app.screen=="quit" and exits==0,"First Back asks before closing")
	# Android cancels the emulated pointer at the screen edge before
	# delivering the Back gesture. It must not act like an outside tap.
	await click(Vector2(1,420),true)
	expect(app.screen=="quit" and not app.held and exits==0,"Gesture cancellation leaves the panel open")
	app._process(10.0)
	expect(app.screen=="quit","The player can take time to read the question")
	await press("stay")
	expect(app.screen=="title" and exits==0,"Stay cancels exit")
	app.system_back()
	await render()
	await click(Vector2(391,41))
	expect(app.screen=="title" and exits==0,"Outside tap dismisses without opening settings")
	app.system_back()
	await render()
	await key(KEY_ESCAPE)
	expect(app.screen=="title" and exits==0,"Escape dismisses the question")
	app.system_back()
	await render()
	await press("exit")
	expect(exits==1,"The exit button confirms")
	app.goto("title")
	app.system_back()
	app.system_back()
	expect(exits==2,"A second system Back confirms")
	app.goto("title")
	await render()

func start() -> void:
	root.size=Vector2i(432,844)
	await boot()
	await check_system_back()
	# Android edge-swipe cancellation on the puzzle board must never commit a move.
	app.route_index=0
	app.start_level(0)
	await render()
	await tile(app.board.run.state.y)
	expect(app.board.selected,"Select Turing before canceled swipe test")
	var legal_pos := app.board.get_global_transform()*app.board.cell_center(app.board.highlights()[0])
	await click(legal_pos,true)
	expect(app.board.run.turns==0 and app.board.selected and not app.board.busy(),"Canceled edge swipe on board never commits a move")
	# Keyboard board controls: Escape deselects, Space selects, Arrow moves cursor, Enter jumps.
	await key(KEY_ESCAPE)
	expect(not app.board.selected and app.screen=="walk","Escape deselects Turing")
	await key(KEY_SPACE)
	expect(app.board.selected and app.board.key_focus in app.board.highlights(),"Space selects Turing and focuses a legal tile")
	await key(KEY_RIGHT)
	var chosen := app.board.key_focus
	await key(KEY_ENTER)
	expect(app.board.busy() and app.board.hop_target==chosen,"Enter commits keyboard-focused move")
	app.board.advance_time(2.0)
	expect(app.board.run.turns==1,"Keyboard move completes")
	# Snappy pace halves animation time and keeps Turing selected.
	app.toggle_setting("snappy")
	expect(app.snappy_pace and app.board.snappy,"Snappy pace toggles cleanly")
	app.start_level(0)
	await render()
	await tile(app.board.run.state.y)
	await tile(app.board.highlights()[0])
	app.board.advance_time(0.45)
	expect(not app.board.busy() and app.board.selected and app.board.run.turns==1,"Snappy pace finishes in half time and keeps Turing selected")
	app.toggle_setting("snappy")
	app.goto("title")
	await render()
	await press("settings")
	expect(app.screen=="settings","Title settings button")
	await press("music")
	await press("haptics")
	await press("licenses")
	expect(app.screen=="licenses","Licenses screen opens from settings")
	await press("back")
	expect(app.screen=="settings","Back from licenses returns to settings")
	await press("ambient")
	await press("travel")
	expect(not app.ambient_motion and not app.board.ambient_motion,"Disable decorative motion")
	expect(not app.travel_motion and not app.board.travel_motion,"Disable both crossings and flights")
	await press("back")
	app.route_index=400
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
	# Desktop keyboard board play selects Turing, cycles legal target, and jumps.
	await key(KEY_SPACE)
	expect(app.board.selected and app.board.keyboard_cursor in app.board.highlights(),"Keyboard Space selects Turing")
	await key(KEY_SPACE)
	expect(app.board.busy(),"Keyboard Space jumps to highlighted target")
	app.board.advance_time(2.0)
	await render()
	app.retry()
	await render()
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
	app.load_route()
	await check_no_lookup()
	await press("show")
	await press("next")
	expect(app.directory_page==1,"Next places")
	await press("next")
	await press("next")
	app.route_index=app.chapters[12].start
	await render()
	await press("dest12")
	expect(app.screen=="flight","Trip to Mexico")
	await press("land")
	expect(app.screen=="map" and app.region(app.chapter),"Skip flight")
	var extent := app.map_extent()
	var initial := app.camera_at
	app.begin(Vector2(213,411))
	app.drag_to(Vector2(208,635))
	app.release_at(Vector2(208,635))
	expect(app.camera_at==initial and app.screen=="map","Short trail stays still during a drag")
	expect(app.map_extent()==extent,"Trail scale stays fixed")
	await press("home")
	expect(app.screen=="world","Local trail returns to the world")
	await press("home")
	await press("scarf")
	await press("grid_open")
	expect(app.wardrobe_grid,"Bandana 4x4 grid opens")
	await press("grid_1")
	expect(not app.wardrobe_grid and app.wardrobe_index==1 and app.book.unlocked==["home"],"Bandana grid picks locked bandana cleanly")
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
	app.route_index=29
	app.start_level(29)
	expect(not app.audio._last.has("car"),"No car at the park")
	app.route_index=40
	app.start_level(40)
	expect(app.audio._last.has("car"),"Passing car on a city arrival")
	var cue := app.audio._next
	app.retry()
	expect(app.audio._next==cue,"No street sound on restart")
	app.audio.enabled=false
	for index in [0,9,21,29,40,52,54,68,70,74,80,87,90,100,140,200,210,260,537,695,839]:
		if index==9:
			# Complete the apartment before testing the first reward.
			for earlier in range(1,9):
				app.book.current=earlier
				app.book.record_completion()
				app.complete[earlier]=true
				app.chapters[0].count+=1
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
	expect(app.book.unlocked==["home","park"],"Skipping ahead cannot earn later rewards")
	app.wear("park")
	app.queue_free()
	await process_frame
	await boot()
	expect(app.author()=="Turing" and app.book.favorite=="park","Profile and outfit survive a restart")
	expect(app.complete.size()==29 and app.profile.has_section_key("daily",day),"Story and daily survive")
	expect(app.route_index==10 and app.selected==10,"Completed replays never replace the next walk")
	app.profile.erase_section_key("walk","last")
	app.profile.set_value("walk","next",696)
	app.load_route()
	expect(app.route_index==10 and app.selected==10,"Ignore a locked map pin from a legacy profile")
	app.queue_free()
	await process_frame
	for file in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)
	print("Player checks: ",clicks," clicks, ",failures," failures")
	quit(int(failures>0))
