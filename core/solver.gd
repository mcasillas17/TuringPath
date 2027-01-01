@tool
extends RefCounted

const Rules := preload("res://core/rules.gd")
# Keep interactive edits bounded when independent moving pieces multiply states.
const MAX_STATES := 24000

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

## Explore each position once. Keep a frontier per depth for the exact winning
## lengths, including repeat visits, but never continue from a finished puzzle.
static func solve(level: Dictionary, inspect := Callable()) -> Dictionary:
	var reason := Rules.problem(level)
	if not reason.is_empty():
		return failure(reason)
	var start := [Rules.enter(level,0),Rules.starting_items(level,0)]
	var nodes := [start]
	var ids := {start:0}
	var prev := [Vector2i(-1,-1)]
	var edges := {}
	var layer := {0:true}
	var path: Array[int] = []
	var lengths: Array[int] = []
	var depth := 0
	var budget := 0
	while not layer.is_empty() and (budget==0 or depth<budget):
		depth += 1
		var next := {}
		var hit := false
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
						if path.is_empty():
							path.append(action)
							var back := id
							while back != 0:
								path.push_front(prev[back].y)
								back = prev[back].x
							budget = depth + level.extra
					else:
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
				if dest_id < 0:
					hit = true
				else:
					next[dest_id] = true
		if hit:
			lengths.append(depth)
		if budget==0 and not discovered:
			return failure("No route. Check the objectives, obstacles and exit.")
		layer = next
	if path.is_empty():
		return failure("No route. Check the objectives, obstacles and exit.")
	# Optional design-time analysis reuses this graph without retaining it
	# in the running game, saved solutions or player progress.
	if inspect.is_valid():
		inspect.call(level,nodes,edges,path,budget)
	return {"minimum":path.size(),"limit":budget,"route":path,"lengths":lengths,"reason":""}

static func failure(reason: String) -> Dictionary:
	return {"minimum":-1,"limit":0,"route":[],"lengths":[],"reason":reason}
