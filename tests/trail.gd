extends SceneTree
## Draw the real trail on an isolated account. No update to the player's
## Continue point, wardrobe, journey log or workbench is needed.
const Main := preload("res://game/main.gd")
const PHONES := {
	"phone":Vector2i(390,844),"narrow":Vector2i(320,568),"landscape":Vector2i(844,390),
	"tablet":Vector2i(768,1024),"wide":Vector2i(1024,768),"book":Vector2i(713,817),"tabletop":Vector2i(400,840)
}
const RIDES := [[39,40,"bus"],[54,55,"ferry"],[119,120,"plane"],[134,135,"trajinera"]]
var app := Main.Player.new()
var shell := Main.new()
var surface := SubViewport.new()
var folder := "user://trail-%d"%Time.get_ticks_usec()
var output := ""
var form := ""
var failures := 0
var samples := 0
var taps := 0

func _initialize() -> void:
	call_deferred("tour")

func check(ok: bool, message: String) -> void:
	if not ok:
		if failures<12:
			printerr("FAIL ",form," ",app.screen," ",app.nearest_stop()+1," ",message)
		failures+=1

func frame(name: String) -> void:
	app.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	samples+=1
	if not output.is_empty() and not name.is_empty():
		check(surface.get_texture().get_image().save_png(output.path_join(form+"-"+name+".png"))==OK,"Save image")
	var bounds := Rect2(Vector2.ZERO,surface.size).grow(1.0)
	var seen: Array[Rect2]=[]
	for hit: Dictionary in app.hits:
		taps+=1
		var rect: Rect2=app.get_global_transform()*hit.surface
		check(bounds.encloses(rect),"Outside visible area "+hit.id)
		check(app.pick(hit.rect.get_center()).get("id","")==hit.id,"Hit target "+hit.id)
		for prev in seen:
			var conflict := prev.intersection(rect)
			check(minf(conflict.size.x,conflict.size.y)<3,"Overlap "+hit.id+" "+str(conflict))
		seen.append(rect)
	if app.screen=="map":
		check(app.hits.any(func(hit: Dictionary) -> bool: return hit.id=="level%d"%app.nearest_stop()),"Missing preview pin")

func press(key: String) -> void:
	for hit: Dictionary in app.hits:
		if hit.id==key:
			var p: Vector2=hit.surface.get_center()
			app.begin(p)
			app.release_at(p)
			return
	check(false,"Missing "+key)

func fit(label: String) -> void:
	form=label
	var shape: Vector2i=PHONES[label]
	app.tabletop=label=="tabletop"
	surface.size=shape
	shell.size=shape
	shell.fit_screen()

func examine() -> void:
	for i in app.chapters.size():
		var c := app.chapters[i]
		var pins := [c.start,c.last]
		if i<16:
			pins.insert(1,floori((c.start+c.last)*0.5))
		for index: int in pins:
			app.arrive(index,false)
			app.age=1.5
			await frame("%03d-%s"%[index+1,c.place] if i<16 and form=="phone" else "")
	for row: Array in RIDES:
		app.arrive(row[0],false)
		app.travel(row[1])
		check(app.vehicle==row[2] and app.screen in ["flight","ride"],"Enter "+row[2])
		app.age=app.Transit.length(row[2])/2.0
		await frame(row[2])
		press("land")
		check(app.screen=="map" and app.selected==row[1],"Skip to destination")
		app.travel(row[0])
		app._process(4.0)
		check(app.screen=="map" and app.selected==row[0],"Automatic return")
	app.arrive(21,false)
	for z in [0.72,1.55]:
		app.zoom=z
		for offset in [-0.49,0.0,0.49]:
			app.focus_index=21.0+offset
			app.age=1.5
			await frame("")
	app.zoom=1.0

func interactions() -> void:
	fit("phone")
	app.arrive(21,false)
	var resume := app.route_index
	app.begin(Vector2(184,384))
	app.drag_to(Vector2(184,492))
	app.release_at(Vector2(184,492))
	app.velocity=0.0
	app._process(0.15)
	check(app.dog_index==22 and app.hop_clock<0.29,"Bound to the next marker")
	await frame("hop")
	app._process(0.55)
	await frame("arrival")
	check(app.selected==21 and app.route_index==resume,"Browsing leaves both saved positions intact")
	press("playpin")
	check(app.screen=="walk" and app.selected==22 and app.route_index==resume,"Ticket launches preview")
	app.exit_walk()
	await frame("")
	press("level23")
	check(app.screen=="walk" and app.selected==23,"Direct pin launches its walk")
	app.exit_walk()
	await frame("")
	press("pup")
	check(app.screen=="walk" and app.selected==23,"Turing launches the same walk")
	app.arrive(39,false)
	await frame("")
	press("nextstop")
	check(app.vehicle=="bus" and app.screen=="ride","Travel from the final marker")
	fit("book")
	await frame("fold")
	app.back()
	check(app.selected==40 and app.screen=="map","Back skips after changing displays")
	app.arrive(54,false)
	app.travel(55,true)
	app._process(4.0)
	check(app.selected==55 and app.screen=="walk" and app.board.run.turns==0,"Automatic arrival starts intended puzzle")
	app.arrive(120,false)
	app.open_jump()
	app.jump_digits="56"
	app.play_jump()
	check(app.selected==55 and app.screen=="walk","Lookup bypasses transfers")
	app.travel_motion=false
	for row: Array in RIDES:
		app.arrive(row[0],false)
		app.travel(row[1])
		check(app.selected==row[1] and app.screen=="map","Travel motion off "+row[2])
	app.ambient_motion=false
	app.arrive(119,false)
	await frame("")
	var quiet := surface.get_texture().get_image().get_data()
	app._process(0.71)
	await frame("")
	check(quiet==surface.get_texture().get_image().get_data(),"No incidental motion when disabled")

func tour() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		output=args[0]
		if not output.is_absolute_path() or DirAccess.make_dir_recursive_absolute(output)!=OK or not DirAccess.get_files_at(output).is_empty():
			printerr("Choose an empty output directory")
			quit(1)
			return
	app.book=app.Designs.new(folder)
	app.profile_path=folder+"/trail.cfg"
	shell.player=app
	root.add_child(surface)
	surface.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	surface.add_child(shell)
	app.audio.enabled=false
	app.set_process(false)
	app.board.set_process(false)
	app.clock=3.4
	for label: String in PHONES:
		fit(label)
		await examine()
	await interactions()
	surface.queue_free()
	await process_frame
	for file in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)
	print("Trail review: ",samples," frames, ",taps," actions, ",failures," failures")
	quit(int(failures>0))
