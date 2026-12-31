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

func check_walk() -> void:
	app.book=app.Designs.new(folder)
	app.profile_path=folder+"/prefs.cfg"
	shell.player=app
	root.add_child(shell)
	app.audio.enabled=false
	app.set_process(false)
	app.board.set_process(false)
	app.print_texture=ImageTexture.create_from_image(Image.create_empty(8,10,false,Image.FORMAT_RGBA8))
	for shape: Vector2i in SHAPES:
		app.tabletop=shape==Vector2i(400,840)
		shell.size=Vector2(shape)
		shell.fit_screen()
		app.start_level(0)
		await inspect()
		check(app.captions.any(func(s: String) -> bool: return s.begins_with("Tap Turing")),"First jump cue")
		check("Find the door" in app.captions,"Explain the finish")
		app.board.tap(app.board.run.state.y)
		await inspect()
		check("Tap a blue square" in app.captions,"Explain a selected landing")
		app.start_level(68)
		await inspect()
		check(app.FIRST_JUMP[69] not in app.captions,"Tip waits for selection")
		app.board.tap(app.board.run.state.y)
		await inspect()
		check(app.FIRST_JUMP[69] in app.captions,"Power swap tip")
		app.board.tap(app.board.run.targets()[0])
		app.board.advance_time(2.0)
		app.board.tap(app.board.run.state.y)
		await inspect()
		check(app.FIRST_JUMP[69] not in app.captions,"Regular guidance after the first move")
		app.start_level(94)
		await inspect()
		check(app.goal_items().size()==3,"All task counters")
		app.start_level(321)
		await inspect()
		check(app.captions.any(func(s: String) -> bool: return s.contains("Board 1/2")),"Separate the walk and board numbers")
		app.goto("lost")
		await inspect()
		app.daily_walk()
		await inspect()
		check("Daily Walk" in app.captions,"Daily context")
		app.goto("won")
		await inspect()
		check(app.captions.count("Home")==1 and "Map" in app.captions,"Distinct daily return controls")
		app.goto("card")
		await inspect()
		check("Save image" in app.captions,"Save action")
		if app.compact():
			for hit: Dictionary in app.hits:
				check(hit.surface.end.y<app.size.y-121,"Confirmation stays below controls")
	app.start_level(50)
	for action: int in app.book.answer.route:
		app.board.take_off(action)
		app.board.advance_time(2)
		if not app.board.run.power().is_empty():
			break
	var moves := app.board.run.turns
	app.power_pressed()
	await inspect()
	check(not app.board.powered and not app.board.selected,"Inventory cannot auto-select Turing")
	check("Held • Diagonal" in app.captions and app.notice.contains("Tap Turing"),"Prompt before power use")
	app.board.tap(app.board.run.state.y)
	await inspect()
	check("Use Diagonal" in app.captions,"Use after tapping Turing")
	app.power_pressed()
	await inspect()
	check(app.board.powered and app.board.selected,"Power activates after selection")
	check("Cancel Diagonal" in app.captions,"Name the active power")
	app.power_pressed()
	check(not app.board.powered and app.board.run.turns==moves,"Cancel spends no move")
	shell.queue_free()
	await process_frame
	for file in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)
	print("Walk interface checks, ",errors," failures")
	quit(int(errors>0))
