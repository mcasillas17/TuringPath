extends SceneTree

const Main := preload("res://game/main.gd")
const Player := Main.Player
const Designs := Player.Designs
var shell := Main.new()
var player := Player.new()
var folder := "user://shape-check-%d"%Time.get_ticks_usec()
var errors := 0

func _initialize() -> void:
	player.introductions=false # Returning player. See stories and campaign_input for first visits.
	call_deferred("check_shapes")

func check(condition: bool, reason: String) -> void:
	if not condition:
		errors+=1
		printerr("FAIL ",reason)

func resize_game(shape: Vector2i, safe := Rect2(), hinges: Array = []) -> void:
	root.size=shape
	shell.size=Vector2(shape)
	shell.apply_layout(Rect2(Vector2.ZERO,shape) if not safe.has_area() else safe,hinges)
	await process_frame
	await process_frame
	check(player.board.get_global_rect().intersection(Rect2(Vector2.ZERO,shape)).size.is_equal_approx(player.board.get_global_rect().size),"Board fits %s"%shape)
	for hinge: Rect2 in hinges:
		check(not player.board.get_global_rect().intersects(hinge),"No tile on the hinge")
	for hit: Dictionary in player.hits:
		var r: Rect2=player.get_global_transform()*hit.rect
		if hit.id!="land":
			check(Rect2(Vector2.ZERO,shape).has_point(r.get_center()),"Tap inside screen "+hit.id)
			for hinge: Rect2 in hinges:
				check(not r.intersects(hinge),"Hit target avoids hinge")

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
	await process_frame

func tap_cell(cell: int) -> void:
	await click(player.board.get_global_transform()*player.board.cell_center(cell))

func check_shapes() -> void:
	player.book=Designs.new(folder)
	player.profile_path=folder+"/test.cfg"
	shell.player=player
	root.add_child(shell)
	player.audio.enabled=false
	player.board.set_process(false)
	player.route_index=21
	player.start_level(21)
	check(shell.shell.router.active_screen() == player, "Production shell keeps its player")
	check(shell.shell.router.active_screen_id() == "walk", "ScreenRouter follows gameplay navigation")
	check(player.board.scene_file_path == "res://game/board_view.tscn", "Use layered board scene")
	check(root.get_node("AudioService").foley == player.audio, "Only one active mixer")
	var ref := player.board.run
	var shapes := [Vector2i(320,740),Vector2i(393,852),Vector2i(768,1024),Vector2i(1280,800),Vector2i(844,390),Vector2i(690,829),Vector2i(850,880),Vector2i(1040,810),Vector2i(1536,2048),Vector2i(344,882)]
	for size: Vector2i in shapes:
		await resize_game(size)
		check(player.board.run==ref,"No restart after resize")
		await tap_cell(ref.state.y)
		check(player.board.selected,"Can select in layout %s"%size)
		await tap_cell(ref.state.y)
		check(not player.board.selected,"Can cancel in layout %s"%size)
	await resize_game(Vector2i(850,800),Rect2(0,27,850,735),[Rect2(414,0,22,800)])
	await tap_cell(ref.state.y)
	await resize_game(Vector2i(390,837),Rect2(0,40,390,770))
	check(player.board.selected and not player.spread(),"Fold onto cover without losing a selection")
	await tap_cell(13)
	player.board.advance_time(0.16)
	await resize_game(Vector2i(810,900),Rect2(0,10,810,880),[Rect2(0,430,810,35)])
	check(player.board.busy() and ref.turns==0,"Preserve animation through rotation")
	player.board.advance_time(1.0)
	check(ref.turns==1 and ref.remaining()==0,"Exactly one pickup")
	player.toggle_tabletop()
	await resize_game(Vector2i(388,840))
	check(player.board.get_global_rect().end.y<420 and player.spread(),"Tabletop mode on a tall folding screen")
	await tap_cell(ref.state.y)
	check(player.board.selected and ref.turns==1,"Tabletop controls work")
	player.toggle_tabletop()
	check(not player.spread(),"Return to one column")
	player.goto("map")
	player.open_section(1)
	player._process(1)
	await resize_game(Vector2i(850,800),Rect2(0,27,850,735),[Rect2(414,0,22,800)])
	check(player.spread() and player.focus_index==21,"Opening a fold preserves the current stamp")
	check(not player.hits.any(func(hit: Dictionary) -> bool: return hit.id=="level%d"%(21+player.FRONTIER)),"Stamps beyond the rolling frontier stay locked")
	await resize_game(Vector2i(390,837),Rect2(0,40,390,770))
	check(not player.spread() and player.focus_index==21,"Folding back keeps the preview")
	shell.queue_free()
	await process_frame
	for file in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)
	print("Adaptive layouts: ",errors," failures")
	quit(1 if errors else 0)
