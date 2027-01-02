extends SceneTree

## Exercise the actual player at the small portrait and fold boundaries.
## Use an isolated profile. No screenshot is written to Pictures.
const Main := preload("res://game/main.gd")
const SHAPES := [Vector2i(320,500),Vector2i(390,844),Vector2i(360,926),
	Vector2i(844,390),Vector2i(740,770),Vector2i(1000,733),Vector2i(400,840)]

class View extends "res://journey/player.gd":
	var captions: Array[String] = []

	func _draw() -> void:
		captions.clear()
		super._draw()

	func lettering(value: String, center: Vector2, pts: int, width: float, ink := WHITE, outline := 0, font: Font = TITLE, stroke := NIGHT) -> void:
		captions.append(value)
		super.lettering(value,center,pts,width,ink,outline,font,stroke)

var app := View.new()
var shell := Main.new()
var folder := "user://walk-ui-%d"%Time.get_ticks_usec()
var errors := 0

func _initialize() -> void:
	app.introductions=false # Returning player. See stories and campaign_input for first visits.
	call_deferred("check_walk")

func check(ok: bool, label: String) -> void:
	if not ok:
		printerr("FAIL ",app.screen," ",shell.size," ",label)
		errors+=1

func inspect() -> void:
	app.queue_redraw()
	await process_frame
	await process_frame
	check(not app.hits.is_empty(),"Actions are visible")
	for hit: Dictionary in app.hits:
		var r: Rect2 = hit.surface
		check(Rect2(Vector2.ZERO,app.size).encloses(r),"Action fits its pane "+hit.id)
		check(app.pick(r.get_center()).get("id")==hit.id,"Action responds at its center "+hit.id)
		if app.screen=="walk":
			check(not r.intersects(app.board.get_rect()),"Action outside board "+hit.id)
		for other: Dictionary in app.hits:
			if other.id!=hit.id:
				check(not r.intersects(other.surface),"Separate actions "+hit.id+" / "+other.id)

func check_inset(view: SubViewport) -> void:
	# Walk 4 on a phone with a tall camera inset. Only the artwork should
	# reach the top of the screen. Keep the actions in the safe area.
	view.size=Vector2i(864,1873)
	shell.size=view.size
	var safe := Rect2(0,146,864,1727)
	shell.apply_layout(safe,[])
	app.route_index=3
	app.start_level(3)
	app.age=1
	await inspect()
	app.queue_redraw()
	await RenderingServer.frame_post_draw
	var image := view.get_texture().get_image()
	var colors := {}
	for x in range(8,view.size.x,16):
		colors[image.get_pixel(x,10)]=true
	check(colors.size()>1,"Scenery fills the top inset")
	var transform := app.get_global_transform()
	for hit: Dictionary in app.hits:
		check(safe.encloses(transform*hit.surface),"Action inside safe area "+hit.id)
	var field := app.board.get_rect()
	check(safe.encloses(transform*field),"Board inside safe area")
	check(app.captions.count(app.finish_text())==1,"Show the door objective once")
	check("Restart" in app.captions and "Guide" not in app.captions and "Sound" not in app.captions,"Simple play controls")
	check(app.walk_powers().is_empty(),"No unavailable powers on the first walks")
	for hit: Dictionary in app.hits:
		check(hit.id!="map","No map icon on the walk")
		if hit.id=="again":
			check(hit.surface.position.y>field.end.y and hit.surface.size.y>=64,"Large restart under board")
		else:
			check(hit.surface.end.y<field.position.y,"Keep other actions up top")
	app.board.tap(app.board.run.state.y)
	await inspect()
	check(app.captions.count(app.finish_text())==1,"No duplicate objective on selection")
	check(app.board.get_rect()==field,"Selection keeps the board in place")

func check_walk() -> void:
	app.book=app.Designs.new(folder)
	app.profile_path=folder+"/prefs.cfg"
	shell.player=app
	var view := SubViewport.new()
	root.add_child(view)
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	view.add_child(shell)
	app.audio.enabled=false
	app.set_process(false)
	app.board.set_process(false)
	app.print_texture=ImageTexture.create_from_image(Image.create_empty(8,10,false,Image.FORMAT_RGBA8))
	await check_inset(view)
	for shape: Vector2i in SHAPES:
		view.size=shape
		app.tabletop=shape==Vector2i(400,840)
		shell.size=Vector2(shape)
		shell.fit_screen()
		app.route_index=0
		app.start_level(0)
		await inspect()
		check(app.captions.any(func(s: String) -> bool: return s.contains("Tap Turing")),"First jump cue")
		check("Find the door" in app.captions,"Explain the finish")
		app.board.tap(app.board.run.state.y)
		await inspect()
		check("Two, then one across" in app.captions,"Explain the first jump in the sign")
		app.route_index=68
		app.introductions=true
		if app.profile.has_section_key("lessons","inventory"):
			app.profile.erase_section_key("lessons","inventory")
		app.start_level(68)
		await inspect()
		var showed_inventory := false
		while app.screen=="story":
			showed_inventory=showed_inventory or "Carry powers" in app.captions
			app.turn_story()
			await inspect()
		check(showed_inventory,"Power collection tip before selection")
		app.introductions=false
		app.board.tap(app.board.run.state.y)
		await inspect()
		check("Carry powers" not in app.captions,"No repeated tip on selection")
		app.board.tap(app.board.run.targets()[0])
		app.board.advance_time(2.0)
		app.board.tap(app.board.run.state.y)
		await inspect()
		check("Carry powers" not in app.captions,"Regular guidance after the first move")
		app.route_index=94
		app.start_level(94)
		await inspect()
		check(app.goal_items().size()==3,"All task counters")
		app.route_index=321
		app.start_level(321)
		await inspect()
		check(app.captions.any(func(s: String) -> bool: return s.contains("Board 1/2")),"Separate the walk and board numbers")
		app.goto("lost")
		await inspect()
		app.daily_walk()
		await inspect()
		check(app.captions.any(func(s: String) -> bool: return s.begins_with("Daily Walk")),"Daily context")
		app.goto("won")
		await inspect()
		check(app.captions.count("Home")==1 and "Map" in app.captions,"Distinct daily return controls")
		app.goto("card")
		await inspect()
		check("Save image" in app.captions,"Save action")
		if app.compact():
			for hit: Dictionary in app.hits:
				check(hit.surface.end.y<app.size.y-121,"Confirmation stays below controls")
	app.route_index=50
	app.start_level(50)
	for action: int in app.book.answer.route:
		app.board.take_off(action)
		app.board.advance_time(2)
		if not app.board.run.powers().is_empty():
			break
	var moves := app.board.run.turns
	app.power_pressed("diagonal")
	await inspect()
	check(app.board.powered and app.board.selected and app.board.active_power=="diagonal","Power tray auto-selects Turing and arms Diagonal")
	app.power_pressed("diagonal")
	check(not app.board.powered and app.board.run.turns==moves,"Cancel spends no move")
	app.route_index=200
	app.start_level(200)
	await inspect()
	check(app.hits.any(func(h: Dictionary) -> bool: return h.id=="peek"),"Two-board Board 1 exposes Board 2 Peek")
	app.toggle_peek()
	await inspect()
	check(app.board.peeking,"Board 2 Peek activates cleanly")
	app.toggle_peek()
	check(not app.board.peeking,"Board 2 Peek returns to Board 1")
	view.queue_free()
	await process_frame
	for file in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)
	print("Walk interface checks, ",errors," failures")
	quit(int(errors>0))
