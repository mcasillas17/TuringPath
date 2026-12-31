extends SceneTree

const Rules := preload("res://core/rules.gd")
const Solver := preload("res://core/solver.gd")
const Catalog := preload("res://core/catalog.gd")
const Designs := preload("res://core/designs.gd")
var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		printerr("FAIL  ",label)
		failures += 1

func _initialize() -> void:
	var level := {"title":"Stack","place":"park","size":5,"extra":2,
		"boards":[{"start":20,"goal":17,"blocked":[],"balls":[],
			"tower":{"peg":12,"large":11,"medium":3,"small":1}}]}
	var game: RefCounted = Rules.new(level,20)
	check(game.move_to(17) and not game.won(), "Early exit stays open until the tower is complete")
	if not game.has_method("stacked"):
		check(false, "The rules track stacked rings")
		quit(1)
		return
	var board: Dictionary = level.boards[0]
	board.tower = {"peg":12,"large":11,"medium":3,"small":17}
	board.goal = 4
	game = Rules.new(level,20)
	check(game.move_to(17) and game.stacked() == 0, "A small ring is left in place before the large one")
	check(game.move_to(20) and game.move_to(11) and game.stacked() == 1, "Large ring goes on the peg")
	check(game.move_to(20) and game.move_to(11) and game.stacked() == 1, "Revisiting a collected ring does nothing")
	check(game.move_to(2) and game.move_to(9) and 12 not in game.targets() and not game.move_to(12), "Cannot jump onto the peg")
	var answer := Solver.solve(level)
	check(answer.minimum > 0, "Tower is solvable")
	game = Rules.new(level,answer.limit)
	var rings := 0
	for tile in answer.route:
		check(game.move_to(tile), "Replay step")
		if rings < 3 and tile == [11,3,17][rings]:
			rings += 1
		check(game.stacked() == rings and game.remaining() == 0, "Separate ring and ball counters")
	check(rings == 3 and game.won() and game.state.y == board.goal, "Stack all three rings, then finish")
	board.balls = [10]
	level.boards.append(Designs.empty_board(5))
	answer = Solver.solve(level)
	game = Rules.new(level,answer.limit)
	for tile in answer.route:
		if game.state.x == 0 and tile == board.goal and game.remaining() == 0 and game.stacked() == 3:
			check(game.move_to(tile) and game.state.x == 1 and game.stacked() == 0, "Tower progress resets after a ride")
		else:
			check(game.move_to(tile), "Combined objectives replay")
	check(game.won() and game.state.x == 1, "Fetch, rings and elevator share completion rules")
	var bad := level.duplicate(true)
	bad.boards[0].tower.peg = 10
	check(not Rules.problem(bad).is_empty(), "Peg cannot overlap a ball")
	bad.boards[0].tower.peg = 1.5
	check(Catalog.decode(bad,true).is_empty(), "Reject non-integral tower cells in drafts")
	var folder := "user://tower-test-%d" % Time.get_ticks_usec()
	var book := Designs.new(folder)
	book.create()
	book.resize(5)
	book.paint(0,20,"Start")
	book.paint(0,4,"Goal")
	book.paint(0,12,"peg")
	book.paint(0,11,"large")
	var draft := Designs.new(folder)
	check(draft.dirty() and draft.answer.minimum < 0 and draft.active() == book.active(), "Preserve an incomplete tower as a draft")
	book.paint(0,3,"medium")
	book.paint(0,17,"small")
	check(book.answer.minimum > 0 and book.save().is_empty(), "Save a complete tower")
	var restored := Designs.new(folder)
	restored.select(book.current)
	check(restored.active() == book.active(), "Restore all four pieces in their positions")
	restored.swap_tiles(0,11,17)
	check(restored.active().boards[0].tower.large == 17 and restored.active().boards[0].tower.small == 11, "Swap preserves sizes")
	restored.resize(6)
	check(restored.active().boards[0].tower.peg == 14 and restored.active().boards[0].tower.large == 20, "Resize preserves coordinates")
	restored.paint(0,14,"Erase")
	check(restored.answer.minimum < 0 and not restored.save().is_empty(), "Missing peg prevents play and save")
	for tile in [20,3,13]:
		restored.paint(0,tile,"Erase")
	check(not restored.active().boards[0].has("tower") and restored.answer.minimum > 0, "Removing the last piece clears the objective")
	for file in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)
	print("Tower checks, ",failures," failures")
	quit(int(failures > 0))
