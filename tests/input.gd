extends SceneTree

var failures := 0
var app: Control
var folder := "user://input-test-%d" % Time.get_ticks_usec()

func check(value: bool, what: String) -> void:
	if not value:
		printerr("FAIL  ",what)
		failures += 1

func _initialize() -> void:
	call_deferred("play")

func button(text: String) -> Button:
	var controls: Control = app.wardrobe.ui if app.wardrobe.visible else app.ui
	if app.levels_menu.visible:
		controls = app.levels_menu.ui
	if app.sheet.visible:
		controls = app.sheet.ui
	for child: Node in controls.get_children():
		if child is Button and (child.text == text or child.accessibility_name.get_slice(".",0) == text):
			return child
	return null

func click(point: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	root.push_input(motion, true)
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event,true)
	await process_frame

func press(text: String) -> void:
	var b := button(text)
	check(b != null, "Visible button " + text)
	if b:
		await click(b.get_global_rect().get_center())

func tap_tile(index: int) -> void:
	await click(app.board.get_global_transform()*app.board.cell_center(index))

func shown(value: String) -> bool:
	for child in app.ui.get_children():
		if child is Label and child.text==value and child.is_visible_in_tree():
			return true
	return false

func play() -> void:
	app = load("res://game/workbench.gd").new()
	app.book = load("res://core/designs.gd").new(folder)
	var elevator := preload("res://tests/elevator.gd").add_to(app.book)
	root.add_child(app)
	app.board.set_process(false)
	for resolution: Vector2i in [Vector2i(1060,780),Vector2i(390,844),Vector2i(360,640),Vector2i(320,720)]:
		root.content_scale_size = Vector2i.ZERO
		root.size = resolution
		app.size = Vector2(resolution)
		app.choose(21)
		app.restart()
		await press("Choose a level")
		check(app.levels_menu.visible and app.levels_menu.offset==20,"Level picker opens on the active page")
		await press("Previous levels")
		check(app.levels_menu.offset==10,"Page through nearby puzzles")
		app.levels_menu.search("Coyoacan")
		check(not app.levels_menu.matches.is_empty(),"Find an accented location without accents")
		app.levels_menu.query.text = "zzzzzz"
		app.levels_menu.query.text_changed.emit("zzzzzz")
		check(app.levels_menu.empty_title.visible and not app.levels_menu.previous.visible,"An empty search shows its recovery action")
		await press("Clear search")
		check(app.levels_menu.query.text.is_empty() and app.levels_menu.offset==20,"Clear search returns to the active level")
		app.levels_menu.query.text = "22"
		app.levels_menu.query.text_changed.emit("22")
		await press(app.levels_menu.rows[0].text)
		check(not app.levels_menu.visible and app.book.current==21,"Jump by number and close the picker")
		check(shown("Moves left") and shown("Stacked") and shown("Balls left"),"Show both goals before the first turn")
		await tap_tile(24)
		await tap_tile(13)
		app.board.advance_time(1.0)
		check(app.board.run.remaining()==0 and shown("0 / 3") and shown("0"),"Fetch before stacking leaves the rings untouched")
		await tap_tile(13)
		await tap_tile(4)
		app.board.advance_time(1.0)
		check(shown("1 / 3") and shown("0") and not app.board.run.won(),"Red ring updates only the tower")
		app.choose(10)
		app.restart()
		await tap_tile(app.board.run.state.y)
		await press("Bandanas")
		check(app.wardrobe.visible and button("Snowman").disabled, "Locked styles are visible in Play")
		await click(Vector2(2,2))
		check(not app.wardrobe.visible and app.board.selected,"Tap outside the picker to return to the same selection")
		await press("Bandanas")
		await press("Red Heart")
		await press("Done")
		check(app.book.favorite == "home" and app.board.selected and app.board.run.turns == 0,"Equip through portrait without spending a turn")
		await press("Editor")
		await press("Full route")
		check(app.sheet.visible and app.sheet.description.contains("Winning lengths"),"View the complete solution without a pointer")
		await press("Done")
		await press("Restore original")
		check(app.sheet.visible and app.sheet.panel.size.x < app.frame.size.x,"Restore confirmation fits the visible area")
		await press("Cancel")
		check(not app.sheet.visible and app.confirmation.is_empty() and not app.book.dirty(),"Cancel preserves the level")
		await press("Bandanas")
		await press("More bandanas")
		await press("Little Sail")
		check(app.board.outfit=="kirkland" and app.wardrobe.page==1,"Preview an unlock on another page")
		await press("Previous bandanas")
		await press("Snowman")
		check(app.board.outfit == "snow" and not app.book.dirty(),"Preview a locked bandana in the editor")
		await press("Match the walk")
		await press("Done")
		check(app.board.outfit == "park" and app.book.favorite=="auto","Preview the location again")
		await press("Trail")
		for tool: String in ["Dig","Hoop","Scooter","Bike","Dog"]:
			await press(tool)
			check(app.brush.get_slice("_",0)==tool.to_lower(),"Select trail brush "+tool)
		app.example(6)
		await press("Links")
		await press("Plate")
		await tap_tile(1)
		await press("Gate")
		await tap_tile(2)
		await press("Play")
		await tap_tile(20)
		await tap_tile(11)
		app.board.advance_time(1.00)
		await tap_tile(11)
		check(2 in app.board.highlights(),"Sheep holds the gate open")
		await tap_tile(2)
		app.board.advance_time(1.00)
		check(app.board.run.items.get(1)=="plate","Sheep steps off the plate when Turing approaches")
		app.example(7)
		await press("Tunnel B")
		await tap_tile(20)
		check(app.book.active().boards[0].start==20,"A third tunnel end cannot overwrite Turing")
		await press("Tunnel A")
		await press("Play")
		await tap_tile(20)
		await tap_tile(11)
		app.board.advance_time(app.board.HOP_SECONDS+0.08)
		check(app.board.busy() and app.board.run.turns==0,"Keep input locked in the tunnel")
		app.board.advance_time(0.60)
		check(app.board.run.state.y==8 and app.board.run.turns==1 and not app.board.busy(),"Resolve the tunnel as one move")
		app.example(1)
		await press("Terrain")
		await press("Mud")
		await tap_tile(11)
		check(app.book.active().boards[0].items[11]=="mud_s", "Tap again to rotate mud")
		for turn in 3:
			await tap_tile(11)
		await press("Play")
		await tap_tile(20)
		await tap_tile(11)
		app.board.advance_time(app.board.HOP_SECONDS+0.02)
		check(app.board.busy() and app.board.run.turns==0,"Mud keeps input locked during the slide")
		app.board.advance_time(0.60)
		check(app.board.run.state.y==12 and app.board.run.turns==1 and app.board.run.remaining()==1,"Slide collects the ball in one turn")
		app.example(2)
		await press("Actors")
		await press("Green 2")
		await tap_tile(9)
		check(app.book.active().boards[0].items[9]=="green_n", "Green truck rotates from west to north")
		for turn in 3:
			await tap_tile(9)
		await press("Blue 1")
		await tap_tile(10)
		check(app.book.active().boards[0].items[10]=="blue_s", "Tap to turn a truck")
		for turn in 3:
			await tap_tile(10)
		await press("Play")
		await tap_tile(20)
		check(11 not in app.board.highlights(), "Truck destination is unavailable")
		await tap_tile(17)
		app.board.advance_time(1.0)
		check(app.board.run.items.get(11)=="blue_e" and app.board.run.items.get(7)=="green_w", "Trucks advance after the move")
		app.example(4)
		await press("Powers")
		await press("Diagonal")
		check(app.brush=="diagonal", "Select power brush")
		await press("Play")
		await tap_tile(20)
		await tap_tile(11)
		app.board.advance_time(1.0)
		check(button("Use Diagonal").disabled, "Power waits for selection")
		await tap_tile(11)
		await press("Use Diagonal")
		check(app.board.powered and 3 in app.board.highlights(), "Show only powered options")
		await tap_tile(3)
		app.board.advance_time(1.0)
		await tap_tile(3)
		await press("Use Dash")
		await tap_tile(13)
		app.board.advance_time(1.0)
		check(app.board.run.won() and app.board.run.powers().is_empty(), "Pick up and use both powers")
		app.choose(20)
		await press("Editor")
		await press("Tower")
		for tool in ["Peg","Large","Medium","Small"]:
			await press(tool)
			check(app.brush == tool.to_lower(), "Tower tool " + tool)
		await press("Tiles")
		await press("Swap")
		await tap_tile(11)
		await tap_tile(17)
		check(app.book.active().boards[0].tower.large == 17, "Swap tower rings through the editor")
		await tap_tile(11)
		await tap_tile(17)
		await press("Play")
		await tap_tile(20)
		await tap_tile(17)
		app.board.advance_time(1.0)
		check(app.board.run.stacked() == 0, "Small ring can be visited before pickup")
		await press("Restart")
		await tap_tile(20)
		await tap_tile(11)
		app.board.advance_time(app.board.HOP_SECONDS)
		check(app.board.run.stacked() == 1 and app.board.busy(), "Correct ring stacks during the landing")
		app.board.advance_time(0.42)
		check(not app.board.busy(), "Stacking adds no extra wait")
		app.restart()
		app.choose(elevator)
		await process_frame
		await press("Editor")
		check(app.editing, "Editor tab accepts input")
		if not app.editing:
			continue
		for node in app.ui.get_children():
			if node is Button and not node.disabled:
				var rect: Rect2 = node.get_global_rect()
				check(not rect.intersects(app.board.get_global_rect()), "%s overlaps board at %s" % [node.text,resolution])
				for other in app.ui.get_children():
					if other != node and other is Button and not other.disabled:
						check(not rect.grow(-1).intersects(other.get_global_rect()), "%s overlaps %s" % [node.text,other.text])
		var before: int = app.book.answer.limit
		await press("+")
		check(app.book.answer.limit == before+1, "Increase N")
		await press("−")
		check(app.book.answer.limit == before, "Decrease N")
		await press("Board 2")
		check(app.board.floor_id == 1, "Switch to second floor")
		await press("Ball")
		await tap_tile(6)
		check(app.book.active().boards[1].balls.has(6), "Paint the lobby")
		await press("Swap")
		check(app.brush == "Swap", "Select the Swap tool")
		var lobby: Dictionary = app.book.active().boards[1]
		await tap_tile(6)
		check(app.board.swap_from == 6 and lobby.balls == [6], "First tap selects without painting")
		await tap_tile(6)
		check(app.board.swap_from == -1 and lobby.balls == [6], "Tap again cancels")
		await tap_tile(6)
		await tap_tile(9)
		check(app.board.swap_from == -1 and lobby.balls == [9] and lobby.blocked == [6], "Swap a ball and a block")
		await tap_tile(9)
		await tap_tile(6)
		await tap_tile(0)
		await press("Board 1")
		check(app.board.swap_from == -1, "Changing floors cancels selection")
		await press("Board 2")
		await tap_tile(15)
		await press("Erase")
		check(app.board.swap_from == -1, "Changing tools clears the selection")
		await tap_tile(6)
		await press("Play")
		check(not app.editing and app.board.floor_id==0, "Playtest starts on the first board")
		await tap_tile(12)
		check(app.board.highlights().size()==1, "Clicking Turing only shows valid moves")
		await tap_tile(5)
		app.board.advance_time(app.board.HOP_SECONDS)
		check(app.board.run.turns==1, "Click landing")
		await tap_tile(3)
		app.board.advance_time(0.22)
		await tap_tile(3)
		check(button("Restart").disabled and app.board.hop_target == -1, "Lock input until the turn finishes")
		app.board.advance_time(0.1)
		check(not button("Restart").disabled and app.board.hop_target == -1, "Release controls without a queued move")
		await tap_tile(3)
		check(not app.board.busy() and app.board.run.turns == 1, "Ignore an unselected destination after landing")
		await tap_tile(5)
		check(3 in app.board.highlights(), "Reselect Turing on his new square")
		await tap_tile(3)
		check(app.board.hop_target == 3, "Move to the highlighted destination")
		app.board.advance_time(app.board.HOP_SECONDS)
		check(app.board.riding, "The selected move reaches the elevator")
		await press("Skip ride")
		await press("Restart")
		check(app.board.run.turns==0, "Restart button")
		await press("Editor")
		await press("+")
		check(app.label_state.text == "Draft autosaved", "Display the draft confirmation")
		var shortcut := InputEventKey.new()
		shortcut.keycode = KEY_S
		shortcut.pressed = true
		shortcut.command_or_control_autoremap = true
		root.push_input(shortcut,true)
		await process_frame
		check(not app.book.dirty() and app.label_state.text.begins_with("Saved level"), "Save shortcut makes a checkpoint")
		check(not button("Previous save").disabled, "Offer the previous checkpoint")
		await press("−")
		await press("Save level")
		check(not app.book.dirty() and app.book.answer.limit == before, "Save level keeps its confirmed limit")
	for file in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)
	print("Input checks, ",failures," failures")
	app.queue_free()
	await process_frame
	quit(int(failures > 0))
