extends RefCounted

const Catalog := preload("res://core/catalog.gd")
const Solver := preload("res://core/solver.gd")
const Items := preload("res://core/items.gd")
const WALKS := [
	"Three for the Basket", "Agility Hour", "High Stack", "Buried Treasure",
	"Icy Footprints", "Tunnel Run", "Crossing Paths", "Trail Mix", "Power Walk"
]

## A calendar date in UTC is the entire seed. Use a private generator so
## starting a daily walk never depends on prior games or cosmetic animation.
static func generate(day: String) -> Dictionary:
	return generate_with_limit(day).level

static func generate_with_limit(day: String) -> Dictionary:
	var ordinal := floori(Time.get_unix_time_from_datetime_string(day+"T00:00:00")/86400.0)
	var variant := posmod(ordinal,WALKS.size())
	var rng := RandomNumberGenerator.new()
	rng.seed = ordinal*2654435761
	var n := rng.randi_range(5,6)
	var cells := range(n*n)
	for i in range(cells.size()-1,0,-1):
		var j := rng.randi_range(0,i)
		var temp: int = cells[i]
		cells[i] = cells[j]
		cells[j] = temp

	# Protect a simple route before placing obstacles. The three objectives
	# occupy alternate landings, so a plain knight cannot skip a whole leg.
	var route := [cells.pop_back()]
	var length := rng.randi_range(8,10)
	_extend(route,cells,n,length)
	for tile: int in route:
		cells.erase(tile)
	var board := {
		"start":route.front(), "goal":route.back(), "balls":[],
		"blocked":cells.slice(3,3+rng.randi_range(n+1,2*n-1))
	}
	var level := {
		"title":WALKS[variant], "place":Catalog.PLACES.keys()[posmod(ordinal,Catalog.PLACES.size())],
		"size":n, "extra":2, "boards":[board]
	}
	var a: int = route[2]
	var b: int = route[4]
	var c: int = route[6]
	match variant:
		0:
			board.balls = [a,b,c]
		1:
			board.items = {a:"hoop",b:"hoop",c:"hoop"}
		2:
			board.tower = {"peg":cells[0],"large":a,"medium":b,"small":c}
		3:
			board.items = {a:"dig",c:"dig"}
			board.balls = [b]
		4:
			board.balls = [a,b,c]
			board.items = {route[1]:"ice1",route[3]:"ice2",route[5]:"ice1"}
			level.place = "snow"
		5:
			board.balls = [a,b,c]
			board.items = {cells[0]:"tunnel_a",cells[1]:"tunnel_a"}
		6:
			board.balls = [a,b,c]
			var actor: String = ["scooter","bike","dog"][rng.randi_range(0,2)]
			board.items = {cells[0]:actor+"_"+Items.DIRECTIONS[rng.randi_range(0,3)]}
		7:
			board.items = {a:"hoop",c:"dig"}
			board.balls = [b]
		8:
			board.balls = [a,b,c]
			board.items = {route[1]:"dash" if rng.randi_range(0,1)==0 else "diagonal"}

	# A moving actor can cut the route off. A power or tunnel can make it
	# too short. In either case keep the day's terrain and protected route.
	var answer := Solver.solve(level)
	if answer.minimum < 6 or answer.minimum > 12:
		board.erase("items")
		board.erase("tower")
		board.balls = [a,b,c]
		level.title = WALKS[0]
		answer = Solver.solve(level)
		assert(answer.minimum >= 6 and answer.minimum <= 10)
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
