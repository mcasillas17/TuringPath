extends SceneTree

var failures := 0

func check(ok: bool, why: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL  ", why)

func _initialize() -> void:
	if not ResourceLoader.exists("res://game/workbench.gd"):
		printerr("FAIL  Missing playtest workbench")
		quit(1)
		return
	call_deferred("exercise")

func open_workbench(folder: String, editor_default := false) -> Control:
	var ui: Control = load("res://game/workbench.gd").new()
	ui.book = load("res://core/designs.gd").new(folder)
	ui.editing = editor_default
	ui.size = Vector2(1060,780)
	root.add_child(ui)
	return ui

func exercise() -> void:
	var folder := "user://replay-test-%d" % Time.get_ticks_usec()
	var ui := open_workbench(folder)
	await process_frame
	check(not ui.editing and ui.book.current == 0, "First launch starts in Play")
	ui.choose(10)
	var recovered := open_workbench(folder, true)
	check(not recovered.editing and recovered.book.current == 10 and recovered.board.run != null, "Remember Play and the selected level even with an editor default")
	recovered.queue_free()
	ui.edit()
	recovered = open_workbench(folder)
	check(recovered.editing and recovered.book.current == 10 and recovered.board.editing, "Remember Editor without changing the layout")
	recovered.queue_free()
	ui.book.levels[3] = preload("res://tests/fetch.gd").layout()
	ui.choose(3)
	ui.restart()
	var board: Control = ui.board
	check(board.highlights().is_empty(), "No hints before tapping Turing")
	board.tap(10)
	check(not board.busy() and board.run.turns == 0, "First move requires tapping Turing")
	ui.restart()
	board.tap(12)
	check(board.highlights().size() == 2 and 10 in board.highlights(), "Show possible landings")
	board.tap(12)
	check(board.highlights().is_empty() and board.run.turns == 0, "Free toggle")
	board.tap(10)
	check(not board.busy() and board.run.turns == 0, "Deselecting Turing cancels the move")
	ui.restart()
	board.tap(12)
	board.tap(4)
	check(board.run.turns == 0, "Blocked landing")
	board.tap(10)
	check(board.busy() and board.highlights().is_empty(), "Hop hides hints")
	board.tap(3)
	check(board.run.turns == 0, "No double input or mid-air collection")
	board.advance_time(board.HOP_SECONDS)
	check(board.run.state.y == 10 and board.run.remaining() == 0, "Landing collects ball")
	for delta in [0.0, 0.14, 0.02, 0.14]:
		board.advance_time(delta)
		board.tap(10)
		board.tap(3)
		check(board.busy() and not board.selected and board.hop_target == -1, "Ignore input during the landing and turn")
	board.advance_time(0.011)
	check(not board.busy() and board.run.turns == 1 and board.hop_target == -1, "No queued moves after the turn")
	board.tap(3)
	check(not board.busy() and board.run.turns == 1, "Second move requires tapping Turing again")
	board.tap(10)
	check(3 in board.highlights(), "Hints return after the turn")
	board.tap(3)
	check(board.hop_target == 3, "A fresh tap starts the next move")
	board.advance_time(board.HOP_SECONDS)
	check(board.run.won(), "Fetch finish")
	check(board.get("facing") == Vector2i(1,-2), "Winning move replaces the previous direction")
	board.advance_time(0.14)
	check(board.get("facing") == Vector2i(1,-2), "Hold the winning direction for 0.15 seconds")
	board.advance_time(0.18)
	check(board.get("facing") == Vector2i.ZERO and board.idle_frame == 0, "Face player again after the short turn")
	check(ui.done.has(3), "Finishing marks the tested layout")
	ui.edit()
	ui.brush = "Block"
	board.tap(10)
	check(not ui.done.has(3), "Painted layouts need a new playtest")
	ui.restore()
	ui.choose(0)
	ui.restart()
	board.tap(12)
	board.tap(10)
	board.advance_time(0.64)
	ui.edit()
	check(board.get("facing") == Vector2i.ZERO, "Changing mode cancels the look-back")
	ui.choose(preload("res://tests/elevator.gd").add_to(ui.book))
	ui.restart()
	for tile in [5,3]:
		board.tap(board.run.state.y)
		board.tap(tile)
		board.advance_time(board.HOP_SECONDS)
		board.advance_time(0.42)
	check(board.riding and board.run.turns == 2, "Elevator plays between boards")
	check(board.get("facing") == Vector2i.ZERO, "No lingering direction in the lift")
	board.skip_ride()
	check(not board.busy() and board.run.turns == 2 and board.run.state.x == 1, "Skip keeps progress")
	var skipped: Vector3i = board.run.state
	ui.restart()
	for tile in [5,3]:
		board.tap(board.run.state.y)
		board.tap(tile)
		board.advance_time(board.HOP_SECONDS)
		board.advance_time(0.42)
	board.advance_time(3.5)
	check(skipped == board.run.state and not board.riding and board.run.turns == 2, "Full ride and skip are equivalent")
	ui.restart()
	check(board.run.state == Vector3i(0,12,0), "Restart whole puzzle")
	var saw_wag := false
	var saw_blink := false
	for tick in 800:
		board.advance_time(0.05)
		saw_wag = saw_wag or board.idle_frame >= 4
		saw_blink = saw_blink or board.idle_frame in [1,2,3]
	check(saw_blink and saw_wag and board.run.turns == 0, "Idle poses leave turns untouched")
	ui.choose(7)
	ui.edit()
	ui.brush = "Block"
	board.tap(10)
	check(ui.book.answer.minimum == 5, "Editing recalculates immediately")
	ui.brush = "Erase"
	board.tap(10)
	check(ui.book.answer.minimum == 3, "Erasing updates the solver")
	var completed := 0
	var campaign_size: int = ui.book.originals.size()
	check(campaign_size == 840,"The editor includes the full campaign")
	var sample := range(29)
	if campaign_size >= 840:
		sample.append_array([29,99,199,200,399,599,719,764,839])
	for j in sample:
		ui.choose(j)
		ui.replay()
		# Allow the startup pause and the full hop and landing for every move.
		for k in 50+20*ui.book.answer.minimum:
			board.advance_time(0.1)
			if board.run.won():
				break
		if board.run.won() and board.run.turns == ui.book.answer.minimum:
			completed += 1
		check(board.floor_id == ui.book.active().boards.size()-1 and not board.riding,"Reach the final board in level %d" % (j+1))
	check(completed == sample.size(), "Play sampled solver routes in the actual board")
	ui.edit()
	ui.toggle_levels()
	var menu: Control = ui.levels_menu
	check(menu.rows.size()==10 and menu.matches.size()==ui.book.levels.size(),"Only one page of controls for the campaign")
	menu.search("Marymoor")
	check(10 in menu.matches and 0 not in menu.matches,"Search by setting")
	menu.search(str(campaign_size))
	menu.select_row(0)
	check(ui.book.current==campaign_size-1 and not menu.visible,"Jump directly to a level number")
	ui.book.create({"title":"Pocket across floors","place":"park","size":4,"extra":2,"boards":[
		{"start":12,"goal":3,"balls":[],"blocked":[10],"items":{5:"dash"}},
		{"size":8,"start":56,"goal":63,"balls":[],"blocked":[]}
	]})
	ui.change_floor(1)
	check(ui.describe_route()=="A4 → B2 → D1 → Lift → A8 → Dash H8","Each route coordinate uses its own grid size")
	ui.replay()
	for tick in 40:
		board.advance_time(0.5)
	check(board.run.won() and board.floor_id==1 and board.run.turns==3,"Replay a carried power on a larger grid")
	ui.edit()
	ui.change_floor(0)
	ui.change_size(1)
	check(ui.book.active()["size"]==5 and ui.book.active().boards[1]["size"]==8,"Changing the first grid preserves the second")
	ui.show_tools("Trail")
	ui.change_floor(1)
	for tool: String in ["dig","hoop","scooter_e","bike_e","dog_e"]:
		ui.set_brush(tool)
		board.tap(48)
		check(ui.book.active().boards[1].items[48]==tool,"Paint "+tool+" on a larger grid")
		if tool.ends_with("_e"):
			board.tap(48)
			check(ui.book.active().boards[1].items[48]==tool.left(-1)+"s","Rotate "+tool)
	for j in ui.examples.size():
		var previous_size: int = ui.book.levels.size()
		ui.example(j)
		check(ui.editing and ui.book.current == previous_size and ui.book.dirty(), "Examples open in a fresh draft")
		check(ui.book.answer.minimum==[6,4,8,4,3,5,3,3][j], "Shortest route for " + ui.examples[j].title)
		ui.replay()
		for k in 200:
			board.advance_time(0.1)
			if board.run.won():
				break
		check(board.run.won() and board.run.turns==ui.book.answer.minimum, "Play example " + ui.examples[j].title)
	ui.choose(0)
	ui.edit()
	ui.set_brush("Erase")
	board.tap(ui.book.active().boards[0].goal)
	check(ui.label_state.text == "Draft autosaved", "Incomplete puzzle reports successful autosave")
	ui.choose(1)
	ui.rename_puzzle("Paws on the path")
	recovered = open_workbench(folder)
	check(recovered.editing and recovered.book.current == 1 and recovered.book.active().title == "Paws on the path", "Start on the last edited draft")
	recovered.queue_free()
	ui.restart()
	recovered = open_workbench(folder)
	check(not recovered.editing and recovered.book.current == 1 and recovered.book.dirty(), "A playable draft reopens in Play when requested")
	recovered.queue_free()
	ui.choose(9)
	ui.board.tap(ui.board.run.state.y)
	ui.board.tap(ui.board.highlights()[0])
	ui.board.advance_time(1.0)
	recovered = open_workbench(folder)
	check(not recovered.editing and recovered.book.current == 9 and recovered.board.run.turns == 0, "Last level takes priority over older drafts and starts a fresh attempt")
	recovered.queue_free()
	ui.choose(0)
	recovered = open_workbench(folder)
	check(recovered.editing and recovered.book.active().boards[0].goal == -1, "Unfinished draft survives changing levels and reopening")
	recovered.queue_free()
	var view_file := folder.path_join("workbench.json")
	for invalid: String in ['{"level": 999, "mode": "play"}', '{"level": 3, "mode": "bad"}', '{broken']:
		var file := FileAccess.open(view_file,FileAccess.WRITE)
		file.store_string(invalid)
		file.close()
		recovered = open_workbench(folder)
		check(recovered.editing and recovered.book.current == 1, "Invalid preferences fall back to the most recent draft")
		recovered.queue_free()
	DirAccess.remove_absolute(view_file)
	recovered = open_workbench(folder)
	recovered.save()
	recovered.queue_free()
	recovered = open_workbench(folder)
	check(recovered.editing and recovered.book.current == 1 and not recovered.book.dirty(), "Saving a recovered draft keeps the editor on that level")
	recovered.queue_free()
	ui.choose(ui.book.levels.size())
	ui.rename_puzzle("By the dog park")
	ui.save()
	recovered = open_workbench(folder)
	check(recovered.editing and recovered.book.active().title == "By the dog park" and not recovered.book.dirty(), "Remember a custom level after saving it")
	recovered.queue_free()
	for file in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)
	print("Workbench tested ", completed, " campaign replays and ",ui.examples.size()," example replays, ", failures, " failures")
	ui.queue_free()
	await process_frame
	quit(int(failures > 0))
