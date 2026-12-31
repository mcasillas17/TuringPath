extends SceneTree

var failures: int = 0
var checks: int = 0

func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		printerr("FAIL  ", message)
		failures += 1

func _initialize() -> void:
	var required := ["rules", "solver", "catalog"]
	for module: String in required:
		expect(ResourceLoader.exists("res://core/%s.gd" % module), "Missing " + module)
	if failures == 0:
		check_puzzles(load("res://core/rules.gd"), load("res://core/solver.gd"), load("res://core/catalog.gd"))
	print("%d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func check_puzzles(rules: Script, solver: Script, catalog: Script) -> void:
	var book: Array = catalog.opening()
	var lengths := [2,3,5,4,4,4,3,3,5,6,6,7,8,9,11,10,11,12,13,14,10,12,12,14,16,15,17,18,20]
	expect(book.size() == lengths.size(), "29 playable levels")
	if book.size() != lengths.size():
		return
	for i in book.size():
		var level: Dictionary = book[i]
		var number := i+1
		var side := 4 if number <= 15 else (5 if number <= 25 else 6)
		expect(level.boards.size() == 1 and level["size"] == side, "Board size for level %d" % number)
		var before := level.duplicate(true)
		var answer: Dictionary = solver.solve(level)
		expect(answer.minimum == lengths[i], "Shortest path for level %d" % number)
		expect(answer.limit == lengths[i] + level.extra, "Move allowance for %d" % number)
		var run: RefCounted = rules.new(level, answer.limit)
		if number <= 10:
			expect(run.remaining() == 0, "No Fetch in the apartment")
		elif number <= 20:
			expect(run.remaining() == [1,1,1,2,3,2,2,3,3,4][i-10], "Fetch on level %d" % number)
			expect(run.targets().size() >= 2, "Offer a first move choice on level %d" % number)
			expect(lengths[i]+2 in answer.lengths, "Allow a detour on level %d" % number)
		elif number==21:
			expect(run.rings_left()==3 and run.remaining()==0, "Introduce stacking after Fetch")
		else:
			expect(level.place=="park" and run.rings_left()==3, "Marymoor tower on level %d" % number)
			expect(run.remaining()==[1,1,2,2,2,3,3,4][number-22], "Fetch count on level %d" % number)
			expect(run.targets().size()>=2, "Opening choice on level %d" % number)
			expect(answer.minimum+2 in answer.lengths and answer.limit in answer.lengths, "A recoverable detour on level %d" % number)
		for target: int in answer.route:
			expect(run.move_to(target), "Replay into %s on %d" % [target,number])
			if target==level.boards[0].goal and run.turns<lengths[i]:
				expect(not run.won() and (run.remaining()>0 or run.rings_left()>0), "Early basket visits keep playing")
		expect(run.won() and run.turns == lengths[i], "Winning route for level %d" % number)
		expect(not run.move_to(1), "Win freezes play")
		expect(level == before, "Solver and run preserve design")
	var early_blue: RefCounted = rules.new(book[22],14)
	expect(early_blue.move_to(11) and early_blue.stacked()==0, "Blue can wait keeps the small ring on an early visit")
	var corners: RefCounted = rules.new(book[28],22)
	expect(corners.remaining()==4 and book[28].boards[0].balls==[0,5,30,35], "Four corners has a ball in every corner")
	var fetch: RefCounted = rules.new(preload("res://tests/fetch.gd").layout(), 4)
	expect(not fetch.move_to(13) and not fetch.move_to(-1) and not fetch.move_to(25), "Reject non-knight and off-grid moves")
	expect(fetch.turns == 0 and fetch.targets().size() == 2, "Bad moves cost nothing")
	for target: int in [5,12,10,3]:
		expect(fetch.move_to(target), "Detour to %d" % target)
	expect(fetch.won() and not fetch.lost(), "A last-turn win beats exhaustion")
	var early: RefCounted = rules.new(preload("res://tests/fetch.gd").early_finish(),5)
	expect(early.move_to(9) and not early.won(), "Visiting the basket early keeps the puzzle open")
	for p: int in [15,9,15,9]:
		expect(early.move_to(p), "Early route revisits a square")
	expect(early.lost() and not early.move_to(15), "Out of moves is final")
	var lift: RefCounted = rules.new(preload("res://tests/elevator.gd").layout(),6)
	expect(not lift.move_to(10), "A plant blocks a destination")
	expect(lift.move_to(5) and lift.move_to(3), "Elevator route")
	expect(lift.state == Vector3i(1,0,0) and lift.turns == 2, "Free transfer to lobby")
	var altered: Dictionary = book[7].duplicate(true)
	altered.boards[0].blocked.append(10)
	var answer: Dictionary = solver.solve(altered)
	expect(answer.minimum == 5 and answer.limit == 7, "Recompute after blocking C3")
	expect(answer.lengths == [5,7], "Only possible completion lengths")
	altered.boards[0].blocked.append(5)
	expect(solver.solve(altered).minimum == -1, "Report a sealed start")
	altered.boards[0].balls.append(12)
	expect(not rules.problem(altered).is_empty(), "Reject overlapping objects")
	var test: Dictionary = book[0].duplicate(true)
	test.boards[0].goal = 10
	test.boards[0].blocked = [5]
	expect(solver.solve(test).lengths == [1], "Forced immediate finish has no detours")
	test.boards[0].blocked = [6]
	test.boards[0].balls = [10]
	expect(not rules.problem(test).is_empty(), "A ball cannot be an exit")
	for side in range(4,9):
		var layout := {"size": side, "extra": 2, "boards":[{"start":0,"goal":2*side+1,"balls":[],"blocked":[]}]}
		expect(solver.solve(layout).minimum == 1, "Supports board size %d" % side)
