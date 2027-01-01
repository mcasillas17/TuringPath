extends SceneTree

## Regenerate from the project root with
## godot --headless --script res://tools/build_journey.gd
## Each course has its own seeded RNG. No application or player saves are read.
const Rules := preload("res://core/rules.gd")
const Items := preload("res://core/items.gd")
const Solver := preload("res://core/solver.gd")
const Catalog := preload("res://core/catalog.gd")
const Worksheet := preload("res://tools/worksheet.gd")
const ACTORS := {"V":"blue","G":"green","S":"scooter","B":"bike","U":"dog"}
# Additional breathing room for routes with few recoverable choices.
# Indexed by original course seed so reordering never changes the layout.
const EXTRA_ROOM := [59,147,148,170,185,244,300,317,584,597,610,616,649,665,674,696,717,728,743,759,779,793,796]
const JOURNEY := "res://levels/journey.json"

class Course:
	var rng := RandomNumberGenerator.new()
	var side: int
	var board: Dictionary
	var field: Dictionary
	var free: Array[int]
	var code: String
	var level: int

	func _init(spec: String, index: int, floor_id: int) -> void:
		level = index
		side = spec.left(1).to_int()
		code = spec.substr(1)
		rng.seed = 9180056 + index * 11 + floor_id

	func choose(array: Array) -> Variant:
		return array[rng.randi_range(0,array.size()-1)]

	func take() -> int:
		return free.pop_at(rng.randi_range(0,free.size()-1))

	func nearby(origin: int) -> Array[int]:
		var cells: Array[int] = []
		for d in 4:
			var tile := Items.step(origin,d,side)
			if tile in free:
				cells.append(tile)
		return cells

	# Give a gate or rock exclusive control of the approach to a corner.
	func lock_exit() -> bool:
		var goal: int = board.goal
		var approaches: Array[int] = []
		for tile: int in free:
			if Items.distance_squared(tile,goal,side) == 5:
				approaches.append(tile)
		if not approaches:
			return false
		var door: int = choose(approaches)
		for tile in approaches:
			free.erase(tile)
			if tile == door:
				field[tile] = "gate" if "K" in code else "rock"
			else:
				board.blocked.append(tile)
		return true

	func lay_out() -> bool:
		field = {}
		board = {"start":0, "goal":0, "blocked":[], "balls":[], "items":field}
		free.clear()
		for tile in side*side:
			free.append(tile)
		if "K" in code or "R" in code:
			var goal: int = choose([0,side-1,side*(side-1),side*side-1])
			board.goal = goal
			free.erase(goal)
			if not lock_exit():
				return false
		else:
			board.goal = take()
		board.start = take()
		for letter in code:
			if letter.is_valid_int():
				for i in letter.to_int():
					board.balls.append(take())
			elif letter == "T":
				board.tower = {"peg":take(),"large":take(),"medium":take(),"small":take()}
			elif letter in ["H","D","F","X","R","L"]:
				field[take()] = {"H":"hoop","D":"dig","F":"dash","X":"diagonal","R":"bark","L":"bark"}[letter]
			elif letter == "A":
				var pair := "tunnel_b" if "tunnel_a" in field.values() else "tunnel_a"
				var a := take()
				var b := take()
				if Items.distance(a,b,side) < 3:
					return false
				field[a] = pair
				field[b] = pair
			elif letter in ["K","P","W"]:
				var target := take()
				field[target] = "plate" if letter=="K" else "pen"
				var options := nearby(target)
				if not options:
					return false
				var sheep: int = choose(options)
				if level > 82 and letter != "K" and rng.randf() < 0.65 and nearby(sheep):
					sheep = choose(nearby(sheep))
				free.erase(sheep)
				field[sheep] = "roam_"+choose(Items.DIRECTIONS) if letter == "W" else "sheep"
			elif letter in ACTORS:
				field[take()] = ACTORS[letter]+"_"+choose(Items.DIRECTIONS)
		# Aim each slide at an open square, a pickup, a second arrow or a tunnel.
		var tip := -1
		for i in code.count("M"):
			if tip < 0 or rng.randf() < 0.25:
				tip = choose(free+board.balls+field.keys()+[board.goal])
			var options := nearby(tip)
			if not options:
				return false
			var arrow: int = choose(options)
			free.erase(arrow)
			for d in 4:
				if Items.step(arrow,d,side)==tip:
					field[arrow] = "mud_"+Items.DIRECTIONS[d]
			tip = arrow
		# Some puzzles have hedges, aisles or clusters. Leave holes to jump through.
		var blocks := mini(free.size()-4,roundi(side*side*rng.randf_range(0.12,0.28)))
		var stride: int = choose([1,side,side+1,side-1,0,0])
		while board.blocked.size() < blocks:
			var tile := take()
			board.blocked.append(tile)
			while stride != 0 and tile+stride in free and board.blocked.size()<blocks and rng.randf()<0.78:
				tile += stride
				free.erase(tile)
				board.blocked.append(tile)
		board.blocked.sort()
		board.balls.sort()
		return true

	# Reject decorative features. The sample solution must activate every power,
	# use both ends of each tunnel as a pair, and meet moving traffic in range.
	func featured(run: RefCounted, route: Array) -> bool:
		var required := {}
		var crossings := {}
		var ice_candidates := {}
		for pos in field:
			var item: String = field[pos]
			if item in Items.POWERS or item in Items.TUNNELS:
				required[item] = true
			elif item.begins_with("mud_"):
				required[pos] = true
			elif Items.truck(item):
				crossings[item.get_slice("_",0)] = true
		for action: int in route:
			var landing := action % Rules.USE
			if action >= Rules.USE:
				required.erase(Rules.action_power(action))
			var plans := Items.traffic(board,run.items,side,{},run.state.z)
			for pos: int in plans:
				if Items.distance_squared(run.state.y,pos,side)==5 or Items.distance_squared(run.state.y,plans[pos][0],side)==5:
					crossings.erase(run.items[pos].get_slice("_",0))
			while field.get(landing,"").begins_with("mud_"):
				required.erase(landing)
				landing = Items.step(landing,Items.DIRECTIONS.find(field[landing].right(1)),side)
			required.erase(field.get(landing,""))
			if landing in free:
				ice_candidates[landing] = ice_candidates.get(landing,0)+1
			if not run.play_action(action):
				return false
		if crossings or required:
			return false
		if "f" in code or "x" in code:
			if ice_candidates.is_empty():
				return false
			field[ice_candidates.keys().back()] = "dash" if "f" in code else "diagonal"
		if "I" in code:
			# Place ice *on* the route. Respect all repeat visits on the original
			# solution. The final solve checks for a recoverable detour as well.
			var cells: Array = ice_candidates.keys()
			if cells.size() < 2:
				return false
			for i in mini(cells.size(),rng.randi_range(2,4)):
				var tile: int = cells.pop_at(rng.randi_range(0,cells.size()-1))
				if ice_candidates[tile] > 3:
					return false
				var uses := maxi(ice_candidates[tile],1 if i==0 else rng.randi_range(1,3))
				field[tile] = "ice%d" % uses
		return true

	func build() -> Dictionary:
		# Gather both movement powers on the way to the balls.
		if level==69:
			return {"start":17,"goal":10,"blocked":[2,7,9,14,21,23,26,32],
				"balls":[18,25],"items":{20:"dash",28:"diagonal"}}
		# Two pickups, with a chance to keep a power for the next board.
		if code=="Z":
			return {"start":22,"goal":17,"blocked":[3,4,9,14,19,20,21,25,26,27,28],
				"balls":[1,8,35],"items":{33:"dash",29:"diagonal"}}
		var minimum := 5 if level<=260 else (6 if level<=520 else 7)
		if level in [30,71,81,82,91]:
			minimum = 4
		if level == 201:
			minimum = 3
		elif level%10==0:
			minimum += 2
		for attempt in 500:
			if not lay_out():
				continue
			var design := {"size":side, "extra":2, "boards":[board]}
			var run := Rules.new(design,60)
			if run.targets().size()<2:
				continue
			if Items.traffic(board,field,side).size() < field.values().filter(Items.truck).size():
				continue
			var answer := Solver.solve(design)
			if answer.minimum < minimum or answer.minimum > 21:
				continue
			if featured(run,answer.route):
				if field.is_empty():
					board.erase("items")
				return board
		printerr("No course for ", level, " ",side,code)
		return {}

var plans := []
var designs := []
var answers := []
var started := Time.get_ticks_msec()

func build(index: int) -> void:
	var plan: Dictionary = plans[index]
	var level: int = plan.source
	var specs: PackedStringArray = plan.boards
	var extra := 4 if level%10 in [1,2] or level in [30,53,54,55,65,75,85] else 2
	var entry := {"title":plan.title,"place":plan.place,"size":specs[0].left(1).to_int(),"extra":extra,"boards":[]}
	var carry := "f" in specs[0] or "x" in specs[0]
	var courses := []
	for f in specs.size():
		courses.append(Course.new(specs[f],level,f))
	for attempt in 24:
		entry.boards = []
		for f in specs.size():
			var board: Dictionary = courses[f].build()
			if board.is_empty():
				return
			if courses[f].side!=entry["size"]:
				board["size"] = courses[f].side
			entry.boards.append(board)
		var answer := Solver.solve(entry)
		if answer.minimum < 0 or answer.lengths.size()<2 or not uses_features(entry,answer,carry):
			continue
		if level in EXTRA_ROOM or (answer.minimum >= 26 and entry.extra < 4):
			entry.extra=4
			answer=Solver.solve(entry)
			if answer.minimum<0:
				printerr("Cannot verify expanded allowance at seed ",level)
				return
		answer.limit = answer.lengths.back()
		entry.extra = answer.limit-answer.minimum
		designs[index] = entry
		answers[index] = answer
		if index%20==0:
			print(level,"  ",Time.get_ticks_msec()-started," ms")
		return
	printerr("No detour for ",level)

# The best two-board route can spend a power differently from either
# isolated solve. Check the final route again before accepting the pair.
func uses_features(entry: Dictionary, answer: Dictionary, carry: bool) -> bool:
	var powers := []
	var visits := {}
	for f in entry.boards.size():
		var field: Dictionary = entry.boards[f].get("items",{})
		for tile: int in field:
			var kind: String = field[tile]
			if kind in Items.POWERS:
				powers.append(kind)
			elif kind in Items.TUNNELS or kind=="gate":
				visits[[f,kind]] = true
			elif kind.begins_with("ice"):
				visits[[f,"ice"]] = true
			elif kind.begins_with("mud_"):
				visits[[f,tile]] = true
			elif Items.truck(kind):
				visits[[f,kind.get_slice("_",0)]] = true
	var run := Rules.new(entry,answer.limit)
	for action: int in answer.route:
		var f := run.state.x
		var side := Rules.side(entry,f)
		if action >= Rules.USE:
			powers.erase(Rules.action_power(action))
		var plans := Items.traffic(entry.boards[f],run.items,side,{},run.state.z)
		for tile: int in plans:
			if Items.distance_squared(run.state.y,tile,side)==5 or Items.distance_squared(run.state.y,plans[tile][0],side)==5:
				visits.erase([f,run.items[tile].get_slice("_",0)])
		var target := action%Rules.USE
		while run.items.get(target,"").begins_with("mud_"):
			visits.erase([f,target])
			target = Items.step(target,Items.DIRECTIONS.find(run.items[target].right(1)),side)
		var item: String = run.items.get(target,"")
		visits.erase([f,"ice" if item.begins_with("ice") else item])
		if not run.play_action(action):
			return false
		if f != run.state.x and carry and run.powers().is_empty():
			return false
	return powers.is_empty() and visits.is_empty()

func _initialize() -> void:
	var place := ""
	for line: String in FileAccess.get_file_as_string("res://tools/tour.txt").split("\n",false):
		if line.begins_with("#"):
			continue
		if line.begins_with("["):
			place = line.trim_prefix("[").trim_suffix("]")
			continue
		var course := line.get_slice(" ",0)
		# When a puzzle changes position in the chapter, retain its original
		# seed and generation settings so the authored layout stays intact.
		var source := course.get_slice("@",1).to_int() if "@" in course else plans.size()+30
		plans.append({"title":line.substr(course.length()+1),"place":place,
			"source":source,"boards":course.get_slice("@",0).split("/")})
	if plans.size()!=811:
		printerr("Expected levels 30–840 in tools/tour.txt")
		quit(1)
		return
	for plan: Dictionary in plans:
		if plan.place not in Catalog.PLACES:
			printerr("Unknown chapter ",plan.place)
			quit(1)
			return
	designs.resize(plans.size())
	answers.resize(plans.size())
	var group := WorkerThreadPool.add_group_task(build,plans.size(),4)
	WorkerThreadPool.wait_for_group_task_completion(group)
	if null in designs:
		quit(1)
		return
	var rows: PackedStringArray = []
	for entry in designs:
		rows.append(JSON.stringify(entry,"",false))
	var file := FileAccess.open(JOURNEY,FileAccess.WRITE)
	file.store_string("[\n  "+",\n  ".join(rows)+"\n]\n")
	file.close()
	Worksheet.write(designs,answers)
	Worksheet.cache(answers)
	print("Generated ", plans.size()," levels in ",Time.get_ticks_msec()-started," ms")
	quit()
