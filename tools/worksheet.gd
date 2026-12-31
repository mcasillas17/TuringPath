extends RefCounted

## A route begins with the starting cell. Parentheses mean Use, an arrow shows
## a slide or tunnel, and a slash separates boards. The transfer costs no turn.
const Catalog := preload("res://core/catalog.gd")
const Rules := preload("res://core/rules.gd")
const Items := preload("res://core/items.gd")
const SHEET := "res://CAMPAIGN.csv"
const ROUTES := "res://levels/routes.json"
const Solver := preload("res://core/solver.gd")

const DEBUTS := {
	30:"hoop", 33:"tunnel_a", 36:"mud", 40:"tunnel_b", 41:"blue", 43:"green",
	45:"dash", 51:"diagonal", 53:"dog", 55:"scooter", 71:"dig", 75:"rock", 81:"pen", 85:"roam",
	91:"plate", 101:"ice", 141:"bike", 201:"find"
}
const LESSONS := {
	"plate":["Gate timing","Which landing puts a sheep on the plate without moving it off again?"],
	"roam":["Wandering sheep","Where will the sheep turn around if left alone?"],
	"pen":["Herding","Which side of the sheep must Turing approach?"],
	"rock":["Bark","Can players find the rock that blocks the approach to the finish?"],
	"ice":["Thin ice","Which ice tiles can Turing safely revisit?"],
	"scooter":["Scooter crossing","Is the scooter’s two-square diagonal route easy to anticipate?"],
	"bike":["Tamalero","Where will the bike turn at the next obstacle?"],
	"green":["Fast truck","Can players tell which square the truck passes over?"],
	"blue":["Collection route","Where can Turing safely cross the truck route?"],
	"dog":["Playmate","Can players predict the other dog’s next turn?"],
	"tunnel_b":["Double tunnel","Can players match each entrance to its exit?"],
	"mud":["Mud slide","Can players predict the final landing before committing to a slide?"],
	"tunnel_a":["Tunnel","Which tunnel end gives the better approach to the finish?"],
	"dig":["Digging","Which mound can wait until the return trip?"],
	"hoop":["Agility","Which hoop is easiest to fit into the route?"],
	"diagonal":["Diagonal","Where does a diagonal jump save the most moves?"],
	"dash":["Dash","Which row or column offers the best shortcut?"],
	"tower":["Ring order","Which ring should players pass over and return to later?"],
	"fetch":["Fetch","Which pickup is best saved for the trip back?"],
	"find":["Transfer","Is the shared move limit clear on reaching the second board?"]
}

static func cell(tile: int, side: int) -> String:
	return String.chr(65+tile%side)+str(1+floori(float(tile)/side))

static func cells(values: Array, side: int) -> String:
	var result := PackedStringArray()
	for tile: int in values:
		result.append(cell(tile,side))
	return " ".join(result)

static func route(level: Dictionary, solution: Dictionary) -> String:
	var run := Rules.new(level,solution.limit)
	var side := Rules.side(level,0)
	var steps := PackedStringArray([cell(run.state.y,side)])
	for action: int in solution.route:
		var floor_id := run.state.x
		var target := action%Rules.USE
		var step := cell(target,side)
		var held := run.power()
		var powered := action>=Rules.USE
		if powered:
			step = held.capitalize()+"("+step+")"
		if not run.play_action(action):
			return ""
		var transfer := run.state.x!=floor_id
		var landing: int = level.boards[floor_id].goal if transfer else run.state.y
		if target!=landing and not (powered and held=="bark"):
			step += "→"+cell(landing,side)
		steps.append(step)
		if transfer:
			steps.append("/")
			side = Rules.side(level,run.state.x)
			steps.append(cell(run.state.y,side))
	return " ".join(steps)

static func describe(board: Dictionary, side: int, lessons: Dictionary) -> Array:
	var goals := []
	var names := []
	var notes := []
	var field: Dictionary = board.get("items",{})
	var kinds := field.values()
	if not board.balls.is_empty():
		lessons.fetch = true
		names.append("Fetch")
		goals.append("fetch "+cells(board.balls,side))
	if board.has("tower"):
		lessons.tower = true
		names.append("Tower")
		var tower: Dictionary = board.tower
		goals.append("stack "+cells([tower.large,tower.medium,tower.small],side)+" in order")
		notes.append("Peg "+cell(tower.peg,side))
	for item: String in ["hoop","dig","pen","gate"]:
		if item not in kinds:
			continue
		var squares := []
		for tile: int in field:
			if field[tile]==item:
				squares.append(tile)
		names.append({"hoop":"Agility","dig":"Dig","pen":"Herd","gate":"Gate"}[item])
		goals.append({"hoop":"jump through ","dig":"dig at ","pen":"herd to ","gate":"open "}[item]+cells(squares,side))
	if names.is_empty():
		names.append("Find")
		lessons.find = true
	goals.append("reach "+cell(board.goal,side))
	var locations := field.keys()
	locations.sort()
	for tile: int in locations:
		var item: String = field[tile]
		var family := item.get_slice("_",0)
		lessons["ice" if family.begins_with("ice") else (item if item in Items.TUNNELS else family)] = true
		if item not in ["dig","hoop","pen","gate"]:
			notes.append(item.replace("_"," ")+" "+cell(tile,side))
	return [" + ".join(names),", ".join(goals),", ".join(notes)]

static func row(level: Dictionary, number: int, solution: Dictionary) -> PackedStringArray:
	var sizes := []
	var objectives := []
	var goals := []
	var blocked := []
	var balls := []
	var notes := []
	var lessons := {}
	for f in level.boards.size():
		var board: Dictionary = level.boards[f]
		var side := Rules.side(level,f)
		sizes.append("%d×%d" % [side,side])
		var labels := describe(board,side,lessons)
		objectives.append(labels[0])
		goals.append(labels[1].left(1).to_upper()+labels[1].substr(1)+".")
		notes.append(labels[2] if labels[2] else "–")
		blocked.append(cells(board.blocked,side) if board.blocked else "–")
		balls.append(cells(board.balls,side) if board.balls else "–")
	var prompts := []
	for kind: String in LESSONS:
		if kind in lessons:
			prompts.append(LESSONS[kind])
	var prompt: Array = prompts[0] if number<=200 else prompts[number%prompts.size()]
	if number in DEBUTS:
		prompt = LESSONS[DEBUTS[number]]
	elif number==47 or number==77:
		prompt = ["First "+sizes[0],"Are the far edges and corners still comfortable to tap?"]
	elif number==56:
		prompt = ["Two powers","Which shortcut should Turing spend before picking up the second power?"]
	elif number in [211,212]:
		prompt = ["Carry a power","Will players save the pickup for the next board?"]
	elif "bark" in lessons and "rock" not in lessons:
		prompt = ["Bark at sheep","Can Turing send a sheep home without landing beside it?"]
	elif number==69:
		prompt = ["Power swap","Can players trade Diagonal for Dash and return for the dropped power?"]
	elif number==538:
		prompt = ["Swap and return","Do players remember where Dash landed after the trade?"]
	elif number==261:
		prompt = ["Changing board size","Is the move count easy to follow when the board grows?"]
	var example := route(level,solution)
	if level.boards.size()==2:
		var first := example.get_slice(" / ",0).count(" ")
		notes.append("Transfer after move %d." % first)
	return PackedStringArray([str(number),Catalog.PLACES[level.place],level.title," / ".join(sizes),
		str(level.boards.size())," / ".join(objectives),prompt[0]," ".join(goals),prompt[1],
		"Playable",str(solution.minimum),str(level.extra),str(solution.limit),example,
		" / ".join(blocked)," / ".join(balls)," / ".join(notes)])

static func write(designs: Array, answers: Array) -> void:
	# Preserve every original playtest note in the opening worksheet.
	var opening := FileAccess.get_file_as_string(SHEET).split("\n").slice(0,30)
	var file := FileAccess.open(SHEET,FileAccess.WRITE)
	file.store_line("\n".join(opening))
	for i in designs.size():
		file.store_csv_line(row(designs[i],i+30,answers[i]))
	file.close()

## Hash the decoded designs so the in-game comparison uses the same numeric
## types and keys, especially for item maps parsed from JSON.
static func cache(answers: Array) -> void:
	var book := Catalog.campaign()
	var records := PackedStringArray()
	for i in book.size():
		var design: Dictionary = book[i]
		var record: Dictionary = Solver.solve(design) if i<29 else answers[i-29].duplicate()
		record.layout = JSON.stringify(design).sha256_text()
		records.append(JSON.stringify(record,"",false))
	var file := FileAccess.open(ROUTES,FileAccess.WRITE)
	file.store_string("[\n  "+",\n  ".join(records)+"\n]\n")
	file.close()
