extends SceneTree
## Solve the shipped campaign independently, then play exactly the inputs
## printed in CAMPAIGN.csv. No dependency on editor overrides or player saves.
const Catalog := preload("res://core/catalog.gd")
const Solver := preload("res://core/solver.gd")
const Rules := preload("res://core/rules.gd")
const Items := preload("res://core/items.gd")
const TOTAL := 840
var book := []
var cache := []
var sheet := []
var issues := []
var lengths := []
var carried := []
var times := []

func _initialize() -> void:
	var start := Time.get_ticks_msec()
	book = Catalog.campaign()
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://levels/routes.json"))
	if not saved is Array or saved.size()!=TOTAL:
		printerr("Missing or incomplete campaign solution cache")
		quit(1)
		return
	cache = saved
	var csv := FileAccess.open("res://CAMPAIGN.csv", FileAccess.READ)
	csv.get_csv_line()
	while not csv.eof_reached():
		var row := csv.get_csv_line()
		if row.size()>1:
			sheet.append(row)
	if book.size()!=TOTAL or sheet.size()!=TOTAL:
		printerr("Expected %d levels. Found %d designs, %d rows." % [TOTAL,book.size(),sheet.size()])
		quit(1)
		return
	var errors := []
	var names := {}
	var layouts := {}
	var boards := {}
	var places := {}
	var features := {}
	var mixed := 0
	for index in TOTAL:
		var level: Dictionary = book[index]
		var n := index+1
		if level.is_empty():
			printerr("Cannot decode level ",n)
			quit(1)
			return
		if level.title.to_lower() in names:
			errors.append("Duplicate name at %d" % n)
		names[level.title.to_lower()] = true
		var key := JSON.stringify([level["size"],level.boards])
		if key in layouts:
			errors.append("Duplicate layout at %d and %d" % [layouts[key],n])
		layouts[key] = n
		if n<=200:
			places[level.place] = true
		if level.boards.size()!=(1 if n<=200 else 2):
			errors.append("Wrong board count at %d" % n)
		if level.boards.size()==2 and Rules.side(level,0)!=Rules.side(level,1):
			mixed+=1
			if n<=260:
				errors.append("Early size change at %d" % n)
		for board: Dictionary in level.boards:
			var blocks: Array = board.blocked.duplicate()
			blocks.sort()
			var geometry := [board.get("size",level["size"]),board.start,board.goal,blocks]
			if geometry in boards:
				errors.append("Reused board geometry at %d and %d" % [boards[geometry],n])
			boards[geometry] = n
			for item: String in board.get("items",{}).values():
				var family := item.get_slice("_",0)
				features[item if item in Items.TUNNELS else family] = true
				if Items.sheep(item) and level.place not in ["orchard","ajusco","marquesa"]:
					errors.append("Flock out of place at %d" % n)
				if family=="scooter" and level.place not in ["redmond","kirkland","seattle"]:
					errors.append("Scooter out of place at %d" % n)
				if family=="bike" and level.place not in ["coyoacan","san_angel"]:
					errors.append("Bike out of place at %d" % n)
	if places.size()!=Catalog.PLACES.size() or mixed<400:
		errors.append("Check the introduction of places or mixed board sizes")
	for kind: String in Items.POWERS+Items.TERRAIN+Items.TUNNELS+Items.TRAFFIC+["mud","roam"]:
		if kind not in features:
			errors.append("No puzzles featuring "+kind)
	# Load the shared cache before the parallel reads and verify that changing
	# the layout triggers live search even when the campaign index matches.
	var edited: Dictionary = book[7].duplicate(true)
	edited.boards[0].blocked.append(10)
	if Solver.campaign_answer(7,edited).minimum!=5:
		errors.append("An edited campaign level reused the original solution")
	issues.resize(TOTAL)
	lengths.resize(TOTAL)
	carried.resize(TOTAL)
	times.resize(TOTAL)
	var group := WorkerThreadPool.add_group_task(check_level,TOTAL,4)
	WorkerThreadPool.wait_for_group_task_completion(group)
	for i in TOTAL:
		if issues[i]!="":
			errors.append("Level %d. %s" % [i+1,issues[i]])
	if carried.count(true)<10:
		errors.append("Too few solutions carry powers between boards")
	for problem: String in errors:
		printerr(problem)
	if errors.is_empty():
		print("%d unique puzzles, %d mixed pairs, %d power transfers, %d moves replayed." % [
			TOTAL,mixed,carried.count(true),lengths.reduce(func(a:int,b:int)->int:return a+b,0)])
		print("Checks completed in %d ms. Longest solve took %d ms at level %d." % [
			Time.get_ticks_msec()-start,times.max(),times.find(times.max())+1])
	quit(1 if errors else 0)

func check_level(index: int) -> void:
	var level: Dictionary = book[index]
	var before := level.duplicate(true)
	var start := Time.get_ticks_msec()
	var answer := Solver.solve(level)
	times[index] = Time.get_ticks_msec()-start
	lengths[index] = answer.minimum
	if answer.minimum<1 or answer.limit!=answer.minimum+level.extra or level.extra<1:
		issues[index] = "Invalid move allowance or no route. "+answer.reason
		return
	if index>=29 and (answer.limit not in answer.lengths or answer.lengths.size()<2):
		issues[index] = "No recoverable detour"
		return
	var stored: Variant = cache[index]
	if not stored is Dictionary or stored.get("layout")!=JSON.stringify(level).sha256_text():
		issues[index] = "Stale cached layout"
		return
	# JSON reads integers as floats. Round-trip the freshly solved answer
	# through the very same parser and compare every field, including lengths.
	var expected: Dictionary = JSON.parse_string(JSON.stringify(answer))
	for key in expected:
		if stored.get(key)!=expected[key]:
			issues[index] = "Stale cached "+str(key)
			return
	if Solver.campaign_answer(index,level)!=answer:
		issues[index] = "In-game answer differs from solver"
		return
	var row: PackedStringArray = sheet[index]
	if row.size()!=17 or row[0].to_int()!=index+1 or row[2]!=level.title or row[4].to_int()!=level.boards.size() or row[10].to_int()!=answer.minimum or row[11].to_int()!=level.extra or row[12].to_int()!=answer.limit:
		issues[index] = "Worksheet metadata"
		return
	issues[index] = replay(level,index,answer,row[13])
	if before!=level:
		issues[index] = "Solver or replay modified a puzzle"

func tile(label: String, side: int) -> int:
	if label.length()!=2:
		return -1
	var x := label.unicode_at(0)-65
	var y := label.right(1).to_int()-1
	return x+y*side if x>=0 and y>=0 and x<side and y<side else -1

func replay(level: Dictionary, index: int, answer: Dictionary, example: String) -> String:
	var run := Rules.new(level,answer.limit)
	var powers := []
	var combined := false
	for board: Dictionary in level.boards:
		for item: String in board.get("items",{}).values():
			if item in Items.POWERS:
				powers.append(item)
	var sections := example.split(" / ")
	if sections.size()!=level.boards.size():
		return "Missing transfer"
	for f in sections.size():
		var board: Dictionary = level.boards[f]
		var side := Rules.side(level,f)
		var steps := sections[f].split(" ")
		var gate: Variant = board.get("items",{}).find_key("gate")
		if run.state.x!=f or run.state.y!=tile(steps[0],side):
			return "Starting square"
		if index>=29 and run.targets().size()<2:
			return "Forced opening move"
		if f>0:
			carried[index] = not run.powers().is_empty()
		for token: String in steps.slice(1):
			var input := token.get_slice("→",0)
			var powered := "(" in input
			var held := input.get_slice("(",0).to_lower() if powered else ""
			if powered:
				if held not in run.powers() or held.capitalize()!=input.get_slice("(",0):
					return "Missing power "+token
				powers.erase(held)
				input = input.get_slice("(",1).trim_suffix(")")
			var cell := tile(input,side)
			if run.powers().size()>1:
				combined = true
			if run.state.x!=f or cell not in run.targets(held) or not run.move_to(cell,held):
				return "Illegal move "+token
			var landed: int = board.goal if run.state.x!=f else run.state.y
			if landed==gate:
				gate = null
			if not (powered and held=="bark") and landed!=tile(token.get_slice("→",1) if "→" in token else input,side):
				return "Unexpected landing "+token
		if gate!=null:
			return "Bypassed shepherd gate"
	if index+1 in [69,538] and not combined:
		return "Missing simultaneous pickups"
	if powers:
		return "Unused powers "+str(powers)
	if not run.won() or run.turns!=answer.minimum or run.lost() or not run.targets().is_empty():
		return "Incorrect finish"
	return ""
