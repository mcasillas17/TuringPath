@tool
class_name PuzzleSolver
extends RefCounted

const Rules := preload("res://core/rules.gd")
# Keep interactive edits bounded when independent moving pieces multiply states.
const MAX_STATES := 120000
const PRUNED := -2

# Only reuse the build-time solution on the exact version we certified.
# Custom levels, edits, and older saves continue through live search.
static var _routes: Array = []
static func campaign_answer(index: int, level: Dictionary) -> Dictionary:
	if _routes.is_empty() and FileAccess.file_exists("res://levels/routes.json"):
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://levels/routes.json"))
		if data is Array:
			_routes = data
	if index>=0 and index<_routes.size() and _routes[index] is Dictionary:
		var entry: Dictionary = _routes[index]
		if entry.get("layout","")==JSON.stringify(level).sha256_text() and entry.has_all(["minimum","limit","route","lengths"]):
			var route: Array[int] = []
			var lengths: Array[int] = []
			for action: float in entry.route:
				route.append(int(action))
			for turns: float in entry.lengths:
				lengths.append(int(turns))
			return {"minimum":int(entry.minimum),"limit":int(entry.limit),"route":route,"lengths":lengths,"reason":""}
	return solve(level)

static func _floor_min(board: Dictionary) -> int:
	var count: int = board.balls.size() + (Rules.RINGS.size() if board.has("tower") else 0)
	for kind: String in board.get("items",{}).values():
		if kind == "hoop" or kind == "dig":
			count += 1
	return count + 1

static func _lower_bound(level: Dictionary, st: Vector3i, field: Dictionary, floor1_min: int) -> int:
	var balls := st.z & Rules.BALL_MASK
	var count := 0
	while balls:
		balls &= balls - 1
		count += 1
	count += st.z >> Rules.MAX_BALLS
	var has_pen := false
	for kind: String in field.values():
		if kind == "hoop" or kind == "dig":
			count += 1
		elif kind == "pen":
			has_pen = true
	var rem := count + 1 if count > 0 else (1 if has_pen or st.y != level.boards[st.x].goal else 0)
	if st.x == 0 and level.boards.size() > 1:
		rem += floor1_min
	return rem

static func _has_power_pickup(board: Dictionary) -> bool:
	for kind: String in board.get("items",{}).values():
		if kind in Rules.Items.POWERS:
			return true
	return false

static func _treat_count(level: Dictionary) -> int:
	var total := 0
	for board: Dictionary in level.boards:
		for kind: String in board.get("items",{}).values():
			total+=int(kind in Rules.Items.TREATS)
	return total

## Explore each position once. Keep a frontier per depth for the exact winning
## lengths, including repeat visits, but never continue from a finished puzzle.
static func solve(level: Dictionary, inspect := Callable()) -> Dictionary:
	var reason := Rules.problem(level)
	if not reason.is_empty():
		return failure(reason)
	# When Board 1 has no powers to carry, both boards are strictly independent
	# and share only the total move budget. Decomposing them is 100% exact.
	var treats := _treat_count(level)
	if treats==0 and not inspect.is_valid() and level.boards.size() == 2 and not _has_power_pickup(level.boards[0]):
		var d0 := {"size":Rules.side(level,0),"extra":level.extra,"boards":[level.boards[0]]}
		var a0 := solve(d0)
		if a0.minimum < 0:
			return a0
		var d1 := {"size":Rules.side(level,1),"extra":level.extra,"boards":[level.boards[1]]}
		var a1 := solve(d1)
		if a1.minimum < 0:
			return a1
		var minimum: int = a0.minimum + a1.minimum
		var limit: int = minimum + level.extra
		var seen_lengths := {}
		for l0: int in a0.lengths:
			for l1: int in a1.lengths:
				if l0 + l1 <= limit:
					seen_lengths[l0 + l1] = true
		var combined_lengths: Array[int] = []
		for total: int in seen_lengths.keys():
			combined_lengths.append(total)
		combined_lengths.sort()
		var combined_route: Array[int] = []
		combined_route.append_array(a0.route)
		combined_route.append_array(a1.route)
		return {"minimum":minimum,"limit":limit,"route":combined_route,"lengths":combined_lengths,"reason":""}
	var floor1_min := _floor_min(level.boards[1]) if level.boards.size() > 1 else 0
	var start := [Rules.enter(level,0),Rules.starting_items(level,0)]
	# On two-board walks the first board disappears. Keep its earned moves
	# with the node so routes with different budgets stay distinct.
	if treats>0:
		start.append(0)
	var nodes := [start]
	var ids := {start:0}
	var prev := [Vector2i(-1,-1)]
	var edges := {}
	var layer := {0:true}
	var path: Array[int] = []
	var lengths: Array[int] = []
	var depth := 0
	var budget := 0
	var finishes := {}
	var last_action := {}
	while not layer.is_empty() and (budget==0 or depth<budget):
		depth += 1
		var next := {}
		var best_bonus := -1
		var discovered := false
		for id: int in layer:
			if not edges.has(id):
				var here: Array = nodes[id]
				var turns := Rules.options(level,here[0],here[1],Rules._EMPTY_MOTION,false)
				var neighbors := PackedInt32Array()
				for action: int in turns:
					var dest: Array = turns[action]
					if Rules.complete(level,dest[0],dest[1]):
						neighbors.append(-1)
						if not last_action.has(id):
							last_action[id]=action
					else:
						if treats>0:
							dest.append(here[2]+int(Rules.ate_treat(here[0],here[1],dest[0])))
						if budget > 0 and (depth >= budget or depth + _lower_bound(level,dest[0],dest[1],floor1_min) > budget):
							neighbors.append(PRUNED)
							continue
						var dest_id: int = ids.get(dest,-1)
						if dest_id < 0:
							if nodes.size() >= MAX_STATES:
								return failure("Too many states to check. Try fewer moving pieces or pickups.")
							dest_id = nodes.size()
							ids[dest] = dest_id
							nodes.append(dest)
							prev.append(Vector2i(id,action))
							discovered = true
						neighbors.append(dest_id)
				edges[id] = neighbors
			for dest_id: int in edges[id]:
				if dest_id == -1:
					# Optimize the starting allowance by net cost. The shortest
					# playable route may differ from the most economical one.
					var bonus: int = nodes[id][2] if treats>0 else 0
					if bonus>best_bonus:
						best_bonus=bonus
						finishes[depth]=Vector2i(id,bonus)
						var cap: int=depth-bonus+level.extra+treats
						budget=cap if budget==0 else mini(budget,cap)
				elif dest_id >= 0:
					next[dest_id] = true
		if budget==0 and not discovered:
			return failure("No route. Check the objectives, obstacles and exit.")
		layer = next
	budget-=treats
	for steps: int in finishes:
		var finish: Vector2i=finishes[steps]
		if steps-finish.y>budget:
			continue
		lengths.append(steps)
		if path.is_empty():
			var back := finish.x
			path.append(last_action[back])
			while back != 0:
				path.push_front(prev[back].y)
				back = prev[back].x
	if path.is_empty():
		return failure("No route. Check the objectives, obstacles and exit.")
	# Optional design-time analysis reuses this graph without retaining it
	# in the running game, saved solutions or player progress.
	if inspect.is_valid():
		inspect.call(level,nodes,edges,path,budget)
	return {"minimum":path.size(),"limit":budget,"route":path,"lengths":lengths,"reason":""}

## Bounded shortest-distance check from a live mid-walk state (used for dead-budget warnings).
static func min_moves_from(level: Dictionary, st: Vector3i, field: Dictionary, max_depth: int, state_cap := 12000) -> int:
	if Rules.complete(level,st,field):
		return 0
	if max_depth <= 0:
		return -1
	var floor1_min := _floor_min(level.boards[1]) if level.boards.size() > 1 else 0
	var treats := _treat_count(level)
	if _lower_bound(level,st,field,floor1_min) > max_depth+treats:
		return -1
	var start := [st,field.duplicate()]
	if treats>0:
		start.append(0)
	var seen := {start:true}
	var layer: Array = [start]
	for depth in range(1, max_depth + treats + 1):
		var next: Array = []
		for here: Array in layer:
			var turns := Rules.options(level,here[0],here[1],Rules._EMPTY_MOTION,false)
			for action: int in turns:
				var dest: Array = turns[action]
				if Rules.complete(level,dest[0],dest[1]):
					return depth
				if treats>0:
					var bonus: int=here[2]+int(Rules.ate_treat(here[0],here[1],dest[0]))
					if depth>=max_depth+bonus:
						continue
					dest.append(bonus)
				if depth==max_depth+treats or depth + _lower_bound(level,dest[0],dest[1],floor1_min) > max_depth+treats:
					continue
				if not seen.has(dest):
					if seen.size() >= state_cap:
						return -2
					seen[dest] = true
					next.append(dest)
		if next.is_empty():
			return -1
		layer = next
	return -1

static func failure(reason: String) -> Dictionary:
	return {"minimum":-1,"limit":0,"route":[],"lengths":[],"reason":reason}
