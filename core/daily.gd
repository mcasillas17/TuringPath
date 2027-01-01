class_name DailyPuzzle
extends RefCounted

const Catalog := preload("res://core/catalog.gd")
const Rules := preload("res://core/rules.gd")
const Solver := preload("res://core/solver.gd")
const Items := preload("res://core/items.gd")
# 11 distinct activities (coprime with 16 locations so every activity visits every place).
const WALKS := [
	"Three for the Basket", "High Stack", "Buried Treasure", "Icy Footprints",
	"Tunnel Run", "Crossing Paths", "Muddy Paws", "Bring Them Home",
	"Hold the Gate", "Speak, Turing!", "Power Walk"
]
const TRAFFIC_KINDS := ["blue", "green", "scooter", "bike", "dog"]

## A calendar date in UTC is the entire seed. Use a private generator so
## starting a daily walk never depends on prior games or cosmetic animation.
static func generate(day: String) -> Dictionary:
	return generate_with_limit(day).level

static func generate_with_limit(day: String) -> Dictionary:
	var ordinal := floori(Time.get_unix_time_from_datetime_string(day+"T00:00:00")/86400.0)
	var variant := posmod(ordinal,WALKS.size())
	var rng := RandomNumberGenerator.new()
	rng.seed = ordinal*2654435761
	var place: String = Catalog.PLACES.keys()[posmod(ordinal,Catalog.PLACES.size())]
	if variant == 3:
		place = "snow"
	for attempt in 64:
		var n := 6 if variant in [4,5,6,8,9,10] else rng.randi_range(5,6)
		var board := _candidate(rng, variant, n)
		if board.is_empty():
			continue
		var level := {
			"title":WALKS[variant], "place":place,
			"size":n, "extra":2, "boards":[board]
		}
		var run := Rules.new(level, 30)
		if run.targets().size() < 2:
			continue
		var field: Dictionary = board.get("items", {})
		if Items.traffic(board, field, n, {}, run.state.z).size() < field.values().filter(Items.truck).size():
			continue
		var answer := Solver.solve(level)
		if answer.minimum < 6 or answer.minimum > 12 or answer.lengths.size() < 2:
			continue
		if _featured(level, answer, variant):
			return {"level":level,"limit":answer.limit,"minimum":answer.minimum}
	# Guaranteed deterministic fallback if a rare seed exhausts attempts.
	return _fallback(rng, place)

static func _take(free: Array[int], rng: RandomNumberGenerator) -> int:
	return free.pop_at(rng.randi_range(0, free.size() - 1))

static func _nearby(origin: int, free: Array[int], side: int) -> Array[int]:
	var cells: Array[int] = []
	for d in 4:
		var tile := Items.step(origin, d, side)
		if tile in free:
			cells.append(tile)
	return cells

static func _lock_corner(board: Dictionary, field: Dictionary, free: Array[int], side: int, kind: String, rng: RandomNumberGenerator) -> bool:
	var corners := [0, side - 1, side * (side - 1), side * side - 1]
	var goal: int = corners[rng.randi_range(0, 3)]
	board.goal = goal
	free.erase(goal)
	var approaches: Array[int] = []
	for tile: int in free:
		if Items.distance_squared(tile, goal, side) == 5:
			approaches.append(tile)
	if approaches.size() < 2:
		return false
	var door: int = approaches[rng.randi_range(0, approaches.size() - 1)]
	for tile: int in approaches:
		free.erase(tile)
		if tile == door:
			field[tile] = kind
		else:
			board.blocked.append(tile)
	return true

static func _candidate(rng: RandomNumberGenerator, variant: int, side: int) -> Dictionary:
	var free: Array[int] = []
	for i in side * side:
		free.append(i)
	var field := {}
	var board := {"start":0, "goal":0, "blocked":[], "balls":[], "items":field}
	if variant in [8, 9]:
		if not _lock_corner(board, field, free, side, "gate" if variant == 8 else "rock", rng):
			return {}
	else:
		board.goal = _take(free, rng)
	board.start = _take(free, rng)
	match variant:
		0: # Three for the Basket
			for i in 3:
				board.balls.append(_take(free, rng))
		1: # High Stack
			board.tower = {"peg":_take(free, rng), "large":_take(free, rng), "medium":_take(free, rng), "small":_take(free, rng)}
		2: # Buried Treasure (dig + hoop + ball)
			field[_take(free, rng)] = "dig"
			field[_take(free, rng)] = "dig"
			if rng.randi_range(0, 1) == 0:
				field[_take(free, rng)] = "hoop"
			else:
				board.balls.append(_take(free, rng))
		3: # Icy Footprints (ice placed onto route after solving)
			for i in 2:
				board.balls.append(_take(free, rng))
			field[_take(free, rng)] = "hoop"
		4: # Tunnel Run
			var a := _take(free, rng)
			var b := _take(free, rng)
			if Items.distance(a, b, side) < 3:
				return {}
			field[a] = "tunnel_a"
			field[b] = "tunnel_a"
			for i in 2:
				board.balls.append(_take(free, rng))
		5: # Crossing Paths (all 5 traffic types)
			var actor: String = TRAFFIC_KINDS[rng.randi_range(0, TRAFFIC_KINDS.size() - 1)]
			field[_take(free, rng)] = actor + "_" + Items.DIRECTIONS[rng.randi_range(0, 3)]
			for i in 2:
				board.balls.append(_take(free, rng))
		6: # Muddy Paws
			for i in 2:
				board.balls.append(_take(free, rng))
			var tip := -1
			var count := rng.randi_range(1, 2)
			for i in count:
				if tip < 0:
					var pool: Array = free + board.balls + [board.goal]
					tip = pool[rng.randi_range(0, pool.size() - 1)]
				var opts := _nearby(tip, free, side)
				if opts.is_empty():
					return {}
				var arrow: int = opts[rng.randi_range(0, opts.size() - 1)]
				free.erase(arrow)
				for d in 4:
					if Items.step(arrow, d, side) == tip:
						field[arrow] = "mud_" + Items.DIRECTIONS[d]
						break
				tip = arrow
		7: # Bring Them Home (sheep or roaming sheep)
			var pen := _take(free, rng)
			field[pen] = "pen"
			var near := _nearby(pen, free, side)
			if near.is_empty():
				return {}
			var sh: int = near[rng.randi_range(0, near.size() - 1)]
			if rng.randf() < 0.6 and not _nearby(sh, free, side).is_empty():
				var step2 := _nearby(sh, free, side)
				sh = step2[rng.randi_range(0, step2.size() - 1)]
			free.erase(sh)
			field[sh] = "roam_" + Items.DIRECTIONS[rng.randi_range(0, 3)] if rng.randi_range(0, 1) == 0 else "sheep"
			board.balls.append(_take(free, rng))
		8: # Hold the Gate
			var plate := _take(free, rng)
			field[plate] = "plate"
			var near := _nearby(plate, free, side)
			if near.is_empty():
				return {}
			var sh: int = near[rng.randi_range(0, near.size() - 1)]
			free.erase(sh)
			field[sh] = "sheep"
			board.balls.append(_take(free, rng))
		9: # Speak, Turing!
			field[_take(free, rng)] = "bark"
			board.balls.append(_take(free, rng))
		10: # Power Walk
			field[_take(free, rng)] = "dash" if rng.randi_range(0, 1) == 0 else "diagonal"
			for i in 2:
				board.balls.append(_take(free, rng))
	var blocks := mini(free.size() - 4, roundi(side * side * rng.randf_range(0.14, 0.25)))
	while board.blocked.size() < blocks:
		board.blocked.append(_take(free, rng))
	board.blocked.sort()
	board.balls.sort()
	if variant == 3:
		# Place ice directly on visited free squares along the solved route.
		var probe := {"title":"ice","place":"snow","size":side,"extra":2,"boards":[board]}
		var ans := Solver.solve(probe)
		if ans.minimum < 6 or ans.minimum > 12:
			return {}
		var visits := {}
		var run := Rules.new(probe, ans.limit)
		for action: int in ans.route:
			var tile := action % Rules.USE
			if tile in free:
				visits[tile] = visits.get(tile, 0) + 1
			if not run.play_action(action):
				return {}
		if visits.size() < 2:
			return {}
		var candidates := visits.keys()
		var placed := 0
		for tile: int in candidates:
			if visits[tile] >= 2 and visits[tile] <= 3:
				field[tile] = "ice%d" % visits[tile]
				placed += 1
				if placed >= 3:
					break
		for tile: int in candidates:
			if placed >= 3:
				break
			if not field.has(tile) and visits[tile] <= 3:
				field[tile] = "ice%d" % visits[tile]
				placed += 1
		if placed < 2:
			return {}
	if field.is_empty():
		board.erase("items")
	return board

static func _featured(level: Dictionary, answer: Dictionary, variant: int) -> bool:
	var board: Dictionary = level.boards[0]
	var side: int = level["size"]
	var field: Dictionary = board.get("items", {})
	var required := {}
	var crossings := {}
	var ice_hits := 0
	for pos: int in field:
		var item: String = field[pos]
		if item in Items.POWERS or item in Items.TUNNELS or item == "gate":
			required[item] = true
		elif item.begins_with("mud_"):
			required[pos] = true
		elif Items.truck(item):
			crossings[item.get_slice("_", 0)] = true
	var run := Rules.new(level, answer.limit)
	for action: int in answer.route:
		var landing := action % Rules.USE
		if action >= Rules.USE:
			required.erase(Rules.action_power(action))
		var plans := Items.traffic(board, run.items, side, {}, run.state.z)
		for pos: int in plans:
			if Items.distance_squared(run.state.y, pos, side) == 5 or Items.distance_squared(run.state.y, plans[pos][0], side) == 5:
				crossings.erase(run.items[pos].get_slice("_", 0))
		while field.get(landing, "").begins_with("mud_"):
			required.erase(landing)
			landing = Items.step(landing, Items.DIRECTIONS.find(field[landing].right(1)), side)
		var kind: String = run.items.get(landing, "")
		if kind.begins_with("ice"):
			ice_hits += 1
		required.erase(kind)
		if not run.play_action(action):
			return false
	if variant == 3 and ice_hits < 2:
		return false
	return required.is_empty() and crossings.is_empty()

static func _fallback(rng: RandomNumberGenerator, place: String) -> Dictionary:
	var n := rng.randi_range(5, 6)
	var cells := range(n * n)
	for i in range(cells.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var temp: int = cells[i]
		cells[i] = cells[j]
		cells[j] = temp
	var route := [cells.pop_back()]
	var length := rng.randi_range(8, 10)
	_extend(route, cells, n, length)
	for tile: int in route:
		cells.erase(tile)
	var board := {
		"start":route.front(), "goal":route.back(),
		"balls":[route[2], route[4], route[6]],
		"blocked":cells.slice(3, 3 + rng.randi_range(n + 1, 2 * n - 1))
	}
	board.balls.sort()
	board.blocked.sort()
	var level := {"title":WALKS[0], "place":place, "size":n, "extra":2, "boards":[board]}
	var answer := Solver.solve(level)
	return {"level":level,"limit":answer.limit,"minimum":answer.minimum}

## Search the shuffled grid for a short self-avoiding knight walk. Only
## five- and six-wide boards are used and the depth is at most ten jumps.
static func _extend(route: Array, cells: Array, n: int, length: int) -> bool:
	if route.size() == length+1:
		return true
	for cell: int in cells:
		if cell in route or Items.distance_squared(route.back(),cell,n)!=5:
			continue
		route.append(cell)
		if _extend(route,cells,n,length):
			return true
		route.pop_back()
	return false
