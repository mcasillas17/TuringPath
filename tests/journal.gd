extends SceneTree
## Exercise real menu hit targets and LineEdit focus with an isolated profile.
## Simulate the presence of an on-screen keyboard on desktop.
const Main := preload("res://game/main.gd")

class TouchPlayer extends "res://journey/player.gd":
	func keyboard_open() -> bool:
		return name_box.has_focus()

var shell := Main.new()
var app := TouchPlayer.new()
var folder := "user://journal-test-%d"%Time.get_ticks_usec()
var failures := 0
var checks := 0

func _initialize() -> void:
	call_deferred("start")

func expect(ok: bool, message: String) -> void:
	checks+=1
	if not ok:
		printerr("FAIL ",message," ",shell.size," ",app.screen)
		failures+=1

func render() -> void:
	app.queue_redraw()
	await process_frame
	await process_frame
	for hit: Dictionary in app.hits:
		var point: Vector2 = hit.rect.get_center()
		var physical := app.get_global_transform()*point
		expect(Rect2(Vector2.ZERO,shell.size).has_point(physical),"Outside safe area "+hit.id)
		expect(app.pick(point).get("id","")==hit.id,"Control obscured "+hit.id)

func click(point: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position=point
	motion.global_position=point
	root.push_input(motion,true)
	for down in [true,false]:
		var e := InputEventMouseButton.new()
		e.button_index=MOUSE_BUTTON_LEFT
		e.position=point
		e.global_position=point
		e.pressed=down
		root.push_input(e,true)
	await render()

func press(key: String) -> void:
	for hit: Dictionary in app.hits:
		if hit.id==key:
			await click(app.get_global_transform()*hit.rect.get_center())
			return
	expect(false,"Missing control "+key)

func start() -> void:
	root.size=Vector2i(432,700)
	shell.size=Vector2(432,700)
	app.book=app.Designs.new(folder)
	app.profile_path=folder+"/profile.cfg"
	shell.player=app
	root.add_child(shell)
	app.audio.enabled=false
	app.board.set_process(false)
	await render()
	await press("scarf")
	expect(app.screen=="closet","Wardrobe opened")
	await press("next")
	await press("unlock")
	expect(app.screen=="map" and app.selected==0,"Locked outfit points to the current walk")
	app.goto("title")
	app.book.unlocked.assign(app.Designs.BANDANAS.keys())
	for shape in [Vector2i(432,700),Vector2i(390,924),Vector2i(1000,733),Vector2i(844,390),Vector2i(432,844)]:
		root.size=shape
		shell.size=Vector2(shape)
		app.tabletop=shape==Vector2i(432,844)
		shell.fit_screen()
		await render()
		await press("scarf")
		await press("prev")
		await press("equip")
		expect(app.book.favorite=="orcas","Outfit wraps around")
		await press("auto")
		expect(app.book.favorite=="auto","Resume location matching")
		await press("back")
		await press("book")
		await press("switch")
		expect(app.medals,"Keepsakes open")
		await press("heart")
		expect(app.screen=="profile","Profile opens from keepsakes")
		await press("next")
		await click(app.name_box.get_global_rect().get_center())
		expect(app.name_box.has_focus(),"Text field focused")
		app.name_box.text="WWWWWWWWWWWWWWWWWW"
		app.fit_name(app.name_box.text)
		var width := app.name_box.get_theme_font("font").get_string_size(app.name_box.text,HORIZONTAL_ALIGNMENT_LEFT,-1,app.name_box.get_theme_font_size("font_size")).x
		expect(width<=app.name_box.size.x,"Wide name fits")
		expect(app.name_box.get_global_rect().end.y<shape.y*0.5,"Field above keyboard")
		for hit: Dictionary in app.hits:
			var panel: Rect2=app.get_global_transform()*hit.rect
			expect(panel.end.y<shape.y*0.5,"Action above keyboard "+hit.id)
		await press("save")
		expect(app.author()=="WWWWWWWWWWWWWWWWWW" and app.screen=="album","Name saved")
		await press("heart")
		app.name_box.text="Cancel me"
		await press("back")
		expect(app.author()!="Cancel me" and not app.name_box.visible,"Back leaves the saved name intact")
		await press("switch")
		await press("next")
		expect(app.album_page==1,"Turn to the next page")
		expect(not app.hits.any(func(h: Dictionary) -> bool: return h.id=="visit"),"Album cannot skip to Marymoor")
		await press("back")
		expect(app.screen=="title","Back to title")
	shell.queue_free()
	await process_frame
	for file in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)
	print("Journal screens. ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
