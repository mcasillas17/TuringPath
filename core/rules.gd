@tool
extends RefCounted

## State is (floor, square, remaining objectives). The low six bits track balls.
## The count above them tracks rings still on the board, in fixed size order.
## Every edge costs one move. Reaching the lift is the edge to the next floor.
const Items := preload("res://core/items.gd")
# Each block of 64 actions names one move type. Block zero is the normal L.
const USE := 64
const STEPS := [Vector2i(1, -2), Vector2i(2, -1), Vector2i(2, 1), Vector2i(1, 2),
	Vector2i(-1, 2), Vector2i(-2, 1), Vector2i(-2, -1), Vector2i(-1, -2)]
const MAX_BALLS := 6
const BALL_MASK := (1 << MAX_BALLS) - 1
const RINGS := ["large", "medium", "small"]
const TOWER_PARTS := ["peg", "large", "medium", "small"]

var level: Dictionary
var limit: int
var state: Vector3i
var turns := 0
var items: Dictionary
var _motion := {}
var last_motion := {}
var _options: Dictionary
var _ready_moves := false

func _init(design: Dictionary, budget: int) -> void:
	level = design
	limit = budget
	state = enter(level, 0)
	items = starting_items(level,0)

## Existing designs inherit their common size. Longer walks can override it
## on the second board without remapping the cells on either side.
static func side(design: Dictionary, floor_id: int) -> int:
	return design.boards[floor_id].get("size",design["size"])

static func problem(design: Dictionary, draft := false) -> String:
	if not design.get("size") is int or design["size"] < 4 or design["size"] > 8:
		return "Choose a board size from 4 to 8."
	if not design.get("extra") is int or design.extra < 1 or design.extra > 20:
		return "Choose 1–20 extra moves."
	if not design.get("boards") is Array or design.boards.size() not in [1, 2]:
		return "Use one or two boards."
	for board: Variant in design.boards:
		if not board is Dictionary or not board.has_all(["start", "goal", "blocked", "balls"]):
			return "Incomplete board."
		var width: Variant = board.get("size",design["size"])
		if not width is int or width < 4 or width > 8:
			return "Choose a board size from 4 to 8."
		var count: int = width * width
		if not board.balls is Array or not board.blocked is Array:
			return "Check balls and obstacles."
		if not draft and board.balls.size() > MAX_BALLS:
			return "Use at most six balls per board."
		var occupied := {}
		var occupied_tiles: Array = board.balls + board.blocked
		if board.has("items"):
			if not board.items is Dictionary:
				return "Check terrain and characters."
			for tile: Variant in board.items:
				if not board.items[tile] is String or not Items.valid(board.items[tile]):
					return "Unknown tile type."
				occupied_tiles.append(tile)
			var kinds: Array = board.items.values()
			if not draft:
				var flock := kinds.filter(Items.sheep).size()
				if kinds.count("pen") > flock:
					return "Place at least one sheep per pen."
				if "gate" in kinds or "plate" in kinds:
					if "gate" not in kinds or kinds.count("plate") != 1:
						return "Place a shepherd gate and one pressure plate."
					if flock == 0:
						return "Add a sheep to hold the pressure plate down."
				for tunnel: String in Items.TUNNELS:
					if kinds.count(tunnel) not in [0,2]:
						return "Place two ends of Tunnel %s on this board." % tunnel.right(1).to_upper()
		if board.has("tower"):
			if not board.tower is Dictionary:
				return "Check the ring tower."
			for part: String in TOWER_PARTS:
				if board.tower.has(part):
					occupied_tiles.append(board.tower[part])
				elif not draft:
					return "Place the peg and all three rings, or erase the tower pieces."
			for key: Variant in board.tower:
				if key not in TOWER_PARTS:
					return "Unknown tower piece."
		for marker in [board.start, board.goal]:
			if not draft or marker != -1:
				occupied_tiles.append(marker)
		for tile: Variant in occupied_tiles:
			if not tile is int or tile < 0 or tile >= count:
				return "Place Turing and a finish on each board."
			if occupied.has(tile):
				return "Only one item can occupy a square."
			occupied[tile] = true
	return ""

static func enter(design: Dictionary, floor_id: int) -> Vector3i:
	var board: Dictionary = design.boards[floor_id]
	var objectives: int = (1 << board.balls.size()) - 1
	if board.has("tower"):
		objectives |= RINGS.size() << MAX_BALLS
	return Vector3i(floor_id, board.start, objectives)

static func starting_items(design: Dictionary, floor_id: int) -> Dictionary:
	var result: Dictionary = design.boards[floor_id].get("items",{}).duplicate()
	result.sort()
	return result

static func finished(design: Dictionary, at: Vector3i, field: Dictionary) -> bool:
	if at.y != design.boards[at.x].goal or at.z != 0:
		return false
	for kind: String in field.values():
		if kind in ["dig","hoop","pen"]:
			return false
	return true

static func complete(design: Dictionary, at: Vector3i, field: Dictionary) -> bool:
	return at.x == design.boards.size()-1 and finished(design,at,field)

static func collect(board: Dictionary, at: Vector3i, cell: int) -> Vector3i:
	var bit: int = board.balls.find(cell)
	if bit >= 0:
		at.z &= ~(1 << bit)
	var left := at.z >> MAX_BALLS
	if left > 0 and cell == board.tower[RINGS[RINGS.size()-left]]:
		at.z -= 1 << MAX_BALLS
	at.y = cell
	return at

static func action_power(action: int) -> String:
	var slot := floori(float(action)/USE)-1
	return Items.POWERS[slot] if slot>=0 and slot<Items.POWERS.size() else ""

static func action_code(tile: int, kind: String) -> int:
	if kind.is_empty():
		return tile
	var slot := Items.POWERS.find(kind)
	return tile + (slot+1)*USE if slot>=0 else -1

## Enumerate every usable power independently so the solver sees the same
## alternatives as the player. Multiple charges of one kind share targets.
static func options(design: Dictionary, at: Vector3i, field: Dictionary, motion: Dictionary = {}) -> Dictionary:
	var choices := {}
	if complete(design,at,field):
		return choices
	var side: int = side(design,at.x)
	var here := Vector2i(at.y%side,floori(float(at.y)/side))
	var board: Dictionary = design.boards[at.x]
	var held := Items.inventory(field)
	var plans := Items.traffic(board,field,side)
	var actions: Array[int] = []
	for offset: Vector2i in STEPS:
		var p := here + offset
		if p.x>=0 and p.y>=0 and p.x<side and p.y<side:
			actions.append(p.x + p.y*side)
	if "bark" in held:
		# A truck can prevent a stationary bark without blocking other powers.
		var safe := true
		for plan: Array in plans.values():
			if plan[0]==at.y:
				safe=false
		if safe:
			for pos: int in field:
				if field[pos]=="rock":
					actions.append(action_code(pos,"bark"))
			if field.values().any(Items.sheep):
				actions.append(action_code(at.y,"bark"))
	if "dash" in held or "diagonal" in held:
		for pos in side*side:
			if pos==at.y:
				continue
			var dx := absi(pos%side-here.x)
			var dy := absi(floori(float(pos)/side)-here.y)
			if (dx==0 or dy==0) and "dash" in held:
				actions.append(action_code(pos,"dash"))
			elif dx==dy and "diagonal" in held:
				actions.append(action_code(pos,"diagonal"))
	for action in actions:
		var tile := action%USE
		var spent := action_power(action) if action>=USE else ""
		var bark := spent=="bark"
		var dest := at.y if bark else Items.slide(board,field,plans,tile,side)
		if dest < 0:
			continue
		var next_items := field
		if not field.is_empty():
			var moves := {}
			next_items = Items.after(board,field,plans,side,at.y,dest,spent,tile if bark else -1,moves)
			if not moves.is_empty():
				motion[action] = moves
			if next_items.has("invalid"):
				continue
		var next := at if bark else collect(board,at,dest)
		if at.x+1 < design.boards.size() and finished(design,next,next_items):
			next = enter(design,at.x+1)
			var carry := Items.inventory(next_items)
			next_items = starting_items(design,next.x)
			if not carry.is_empty():
				Items.carry(next_items,carry)
				next_items.sort()
		choices[action] = [next,next_items]
	return choices

func powers() -> Array[String]:
	return Items.inventory(items)

func won() -> bool:
	return complete(level,state,items)

func _available() -> Dictionary:
	if not _ready_moves:
		_motion.clear()
		_options = options(level,state,items,_motion)
		_ready_moves = true
	return _options

func lost() -> bool:
	return not won() and (turns >= limit or _available().is_empty())

func targets(kind := "") -> Array[int]:
	var out: Array[int] = []
	if turns < limit:
		for action: int in _available():
			if action_power(action)==kind:
				out.append(action%USE)
	return out

func move_to(cell: int, kind := "") -> bool:
	var width := side(level,state.x)
	if cell < 0 or cell >= width*width:
		return false
	return play_action(action_code(cell,kind))

func play_action(action: int) -> bool:
	if turns >= limit or not _available().has(action):
		return false
	var result: Array = _options[action]
	last_motion = _motion.get(action,{})
	state = result[0]
	items = result[1]
	turns += 1
	_ready_moves = false
	return true

func remaining() -> int:
	var mask := state.z & BALL_MASK
	var result := 0
	while mask:
		mask &= mask - 1
		result += 1
	return result

func rings_left() -> int:
	return state.z >> MAX_BALLS

func stacked() -> int:
	return RINGS.size() - rings_left() if level.boards[state.x].has("tower") else 0
