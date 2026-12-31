@tool
extends RefCounted

## Row-major cell -> item. A turn gets its own copy so the solver can branch
## without moving an actor or consuming a pickup on another branch.
const POCKET := -1
const POWERS := ["dash","diagonal","bark"]
const TUNNELS := ["tunnel_a","tunnel_b"]
const TERRAIN := ["gate","plate","ice1","ice2","ice3","rock","sheep","pen","dig","hoop"]
const DIRECTIONS := ["e","s","w","n"]
const STEPS := [Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT,Vector2i.UP]

const TRAFFIC := ["blue","green","scooter","bike","dog"]
const DIAGONALS := [Vector2i(1,1),Vector2i(-1,1),Vector2i(-1,-1),Vector2i(1,-1)]

static func valid(kind: String) -> bool:
	if kind in POWERS or kind in TERRAIN or kind in TUNNELS:
		return true
	var family := kind.get_slice("_",0)
	return (family in TRAFFIC or family in ["mud","roam"]) and kind.get_slice_count("_")==2 and kind.get_slice("_",1) in DIRECTIONS

static func step(tile: int, direction: int, side: int) -> int:
	var p: Vector2i = Vector2i(tile%side,floori(float(tile)/side)) + STEPS[direction]
	if p.x < 0 or p.y < 0 or p.x >= side or p.y >= side:
		return -1
	return p.y*side+p.x

static func truck(kind: String) -> bool:
	return kind.get_slice("_",0) in TRAFFIC

static func heading(kind: String) -> Vector2i:
	var direction := DIRECTIONS.find(kind.right(1))
	return DIAGONALS[direction] if kind.begins_with("scooter_") else STEPS[direction]

static func sheep(kind: String) -> bool:
	return kind == "sheep" or kind.begins_with("roam_")

static func fixed(board: Dictionary, tile: int) -> bool:
	return tile < 0 or tile in board.blocked or (board.has("tower") and tile in board.tower.values()) or tile in board.balls or tile == board.goal

## Reserve destinations before Turing chooses. A green truck passes through
## its intermediate square. Only the destination is reserved.
static func traffic(board: Dictionary, items: Dictionary, side: int) -> Dictionary:
	var plans := {}
	var reserved := {}
	var trucks: Array[int] = []
	for tile: int in items:
		if truck(items[tile]):
			trucks.append(tile)
	trucks.sort()
	for tile: int in trucks:
		var kind: String = items[tile]
		var forward := DIRECTIONS.find(kind.right(1))
		var family := kind.get_slice("_",0)
		var stride := 2 if family in ["green","scooter"] else 1
		# Trucks and scooters reverse. Cyclists follow the street, turning
		# right at a barrier. Pups prefer a clockwise loop around the block.
		var turns := [0,1,2,3] if family in ["dog","bike"] else [0,2]
		for turn: int in turns:
			var direction := (forward+turn)%4
			var delta: Vector2i = DIAGONALS[direction] if family=="scooter" else STEPS[direction]
			var point := Vector2i(tile%side,floori(float(tile)/side))
			var pos := -1
			for i in stride:
				point += delta
				if point.x<0 or point.x>=side or point.y<0 or point.y>=side:
					pos = -1
					break
				pos = point.x + point.y*side
				if fixed(board,pos) or items.has(pos) or reserved.has(pos):
					pos = -1
					break
			if pos >= 0:
				var next_heading := (direction+1)%4 if family=="dog" else direction
				plans[tile] = [pos,kind.left(-1)+DIRECTIONS[next_heading]]
				reserved[pos] = true
				break
	return plans

## Plates are fixed floor markings beneath the moving sheep. Never latch an
## open bit in the search state. Occupancy alone determines the gate.
static func gate_open(board: Dictionary, items: Dictionary) -> bool:
	var plate: Variant = board.get("items",{}).find_key("plate")
	return plate != null and sheep(items.get(plate,""))

static func partner(items: Dictionary, tile: int) -> int:
	var kind: String = items.get(tile,"")
	if kind in TUNNELS:
		for other: int in items:
			if other != tile and items[other] == kind:
				return other
	return -1

## Path lists the mud slide only. A tunnel resolves once at the end.
static func slide(board: Dictionary, items: Dictionary, plans: Dictionary, tile: int, side: int, path: Array = []) -> int:
	var visited := []
	while true:
		if tile < 0 or tile in board.blocked or (board.has("tower") and tile==board.tower.peg):
			return -1
		for plan: Array in plans.values():
			if tile == plan[0]:
				return -1
		var kind: String = items.get(tile,"")
		if kind in ["hole","pit","rock","penned"] or truck(kind):
			return -1
		if kind=="gate" and not gate_open(board,items):
			return -1
		if kind in TUNNELS:
			return partner(items,tile)
		if not kind.begins_with("mud_"):
			return tile
		if tile in visited:
			return -1
		visited.append(tile)
		tile = step(tile,DIRECTIONS.find(kind.right(1)),side)
		path.append(tile)
	return -1

static func distance(a: int, b: int, side: int) -> int:
	return absi(a%side-b%side)+absi(floori(float(a)/side)-floori(float(b)/side))

static func distance_squared(a: int, b: int, side: int) -> int:
	var v := Vector2i(a%side-b%side,floori(float(a)/side)-floori(float(b)/side))
	return v.length_squared()

## Sheep move one tile away from an adjacent landing. Landing on a sheep
## pushes it along the incoming direction. Ties favor east, south, west, north.
static func herd(board: Dictionary, items: Dictionary, dog: int, origin: int, side: int, bark: bool, motion: Dictionary) -> bool:
	var flock := []
	for tile: int in items:
		if sheep(items[tile]):
			flock.append(tile)
	for tile: int in flock:
		var kind: String = items[tile]
		var wandering := not bark and distance(tile,dog,side)>1
		if wandering and kind=="sheep":
			continue
		var source := origin if tile == dog else dog
		var best := -1
		var score := distance_squared(tile,source,side)
		var directions := [0,1,2,3]
		if wandering:
			var forward := DIRECTIONS.find(kind.right(1))
			directions = [forward,(forward+2)%4]
		for direction: int in directions:
			var dest := step(tile,direction,side)
			if fixed(board,dest) or dest == dog or items.get(dest,"") not in ["","pen","plate"]:
				continue
			if wandering:
				best = dest
				kind = "roam_"+DIRECTIONS[direction]
				break
			var value := distance_squared(dest,source,side)
			if value > score or (tile == dog and best < 0):
				best = dest
				score = value
		if best >= 0:
			motion[best] = tile
			if board.get("items",{}).get(tile)=="plate":
				items[tile] = "plate"
			else:
				items.erase(tile)
			items[best] = "penned" if items.get(best) == "pen" else kind
		elif tile == dog:
			return false
	return true

# Negative keys are inventory slots, separate from the board. A canonical
# order lets the solver merge paths that picked up the same set in any order.
static func inventory(field: Dictionary) -> Array[String]:
	var held: Array[String] = []
	while field.has(POCKET-held.size()):
		held.append(field[POCKET-held.size()])
	return held

static func carry(field: Dictionary, held: Array[String]) -> void:
	for i in held.size():
		field[POCKET-i] = held[i]

static func after(board: Dictionary, before: Dictionary, plans: Dictionary, side: int, origin: int, dest: int, spent: String, bark_target: int, motion: Dictionary) -> Dictionary:
	var items := before.duplicate()
	var pickup: String = before.get(dest,"") if bark_target<0 else ""
	if not spent.is_empty() or pickup in POWERS:
		var held := inventory(before)
		if not spent.is_empty():
			held.erase(spent)
			items.erase(POCKET-held.size())
		if pickup in POWERS:
			items.erase(dest)
			held.append(pickup)
			held.sort()
		carry(items,held)
	var bark := bark_target >= 0
	if bark:
		if items.get(bark_target) == "rock":
			items.erase(bark_target)
	else:
		var kind := pickup
		if kind=="dig":
			items[dest] = "pit"
		elif kind=="hoop":
			items.erase(dest)
		elif kind.begins_with("ice"):
			var uses := kind.right(1).to_int()
			items[dest] = "hole" if uses == 1 else "ice%d" % (uses-1)
	for tile: int in plans:
		motion[plans[tile][0]] = tile
		items.erase(tile)
		items[plans[tile][0]] = plans[tile][1]
	if not herd(board,items,dest,origin,side,bark,motion):
		return {"invalid":true}
	items.sort()
	return items
