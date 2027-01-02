extends RefCounted

## Standalone album. Never append these to the indexed campaign or its cloud wins.
## Each pickup name corresponds to one immutable entry in the board's balls array.
const PAGES := [
	["Hello, familia", "I introduced Turing. He introduced his ball.",
		4, 3, 12, 3, [6], [5], {}, [], "welcome"],
	["Papá’s glasses", "“¿Y mis lentes?” Papá’s lost his glasses. And the list.",
		4, 3, 15, 0, [2, 8, 13], [7, 9], {}, ["glasses", "list"], "grill"],
	["To the mercado", "Steak and chicken tonight! We’re on tomato and lime duty.",
		5, 3, 20, 4, [1, 6, 8, 16, 18], [3, 22], {12:"bike_e"}, ["tomato", "lime"], "market"],
	["One little taco", "The cook made Turing a tiny plain chicken taco.",
		5, 2, 0, 24, [2, 7, 9, 15, 17, 22], [21], {10:"tunnel_a", 14:"tunnel_a", 11:"hoop"}, ["taco"], "market"],
	["Gran Premio", "My brother set up a race by El Ángel.",
		5, 3, 23, 1, [5, 7, 9, 15, 17, 19], [], {0:"hoop", 12:"hoop", 24:"hoop", 16:"dash"}, [], "race"],
	["Trading cards", "Two racing cards blew down Reforma!",
		6, 3, 30, 5, [1, 3, 8, 12, 17, 21, 25, 28, 32], [0, 35], {15:"bike_e", 26:"diagonal"}, ["axolotl", "bird"], "race"],
	["The long way", "Mamá framed Bellas Artes. Click!",
		6, 3, 31, 4, [0, 5, 8, 10, 13, 22, 25, 27, 30, 35], [2, 33], {7:"mud_e", 9:"tunnel_a", 26:"tunnel_a", 16:"hoop", 19:"hoop"}, [], "palace_photo"],
	["Radio ranchera", "Papá’s at the grill. Turing can hear his rancheras.",
		6, 3, 0, 35, [3, 7, 12, 18, 22, 25, 28], [5, 30], {8:"bark", 16:"rock", 26:"dog_e"}, ["radio", "list"], "grill"],
	["Where’s Mamá?", "Where’s Mamá? Turing heard her camera click.",
		6, 3, 24, 11, [4, 6, 14, 21, 26, 28, 33], [], {3:"hoop", 23:"hoop", 30:"hoop", 16:"bike_s", 2:"tunnel_a", 32:"tunnel_a", 8:"dash"}, [], "palace_photo"],
	["La foto familiar", "Mamá just had her phone. Find it and a ball for our photo!",
		6, 4, 35, 0, [2, 7, 9, 11, 13, 16, 19, 22, 25, 28, 32], [4, 30], {20:"bike_e", 27:"diagonal", 3:"hoop", 24:"hoop"}, ["phone", "ball"], "camera"]
]

const BACKDROPS := {"race":"reforma","palace_photo":"bellas_artes"}

static func level(index: int) -> Dictionary:
	var p: Array = PAGES[index]
	var field := {"start":p[4], "goal":p[5], "blocked":p[6], "balls":p[7], "items":p[8]}
	if not p[9].is_empty():
		field.errands = p[9]
	return {"title":p[0], "size":p[2], "extra":p[3], "place":"coyoacan",
		"scenery":BACKDROPS.get(p[10],"coyoacan"), "boards":[field.duplicate(true)]}

const AFTER := [
	"Everyone got a turn. Especially Turing.",
	"Papá read the list. First stop, the mercado.",
	"Turing smelled the taco stand before I saw it.",
	"One crunch. Then he checked for crumbs.",
	"He won by a nose. My brother wants a rematch.",
	"My brother traded both cards for a high five.",
	"In Mamá’s photo I’m smiling. Turing’s a blur.",
	"Papá turned it up. Turing stayed for the chicken.",
	"We found Mamá. Now, where’s her phone?"
]
