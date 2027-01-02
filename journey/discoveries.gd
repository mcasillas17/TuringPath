extends RefCounted

## Derive discoveries from the playable board, including edits and Daily Walks.
## One action per card. Full rules stay in the Field Guide.
const Rules := preload("res://core/rules.gd")
const Items := Rules.Items
const DETAILS := {
	"jump":["jump","Meet Turing","Tap Turing, then a blue square."],
	"blocked":["jump","Clear landing","Jump over obstacles, never onto them."],
	"ball":["ball","Fetch!","Land on each ball."],
	"basket":["basket","Bring it home","Finish your tasks, then reach the basket."],
	"several":["ball","More balls!","Fetch them in any order."],
	"errands":["list","Family errands","Find each item, then reach the basket."],
	"treat":["steak","Papá’s treats","Land on steak or chicken for +1 move."],
	"pit":["car1","Pit stop","Take one car at a time to its matching garage."],
	"lap":["arch1","Final lap","Land on gates 1, 2, 3, then the flag."],
	"ring":["ring","Stack the rings","Land on red, yellow, then blue."],
	"mixed":["ring","Fetch and stack","Fetch anytime between rings."],
	"hoop":["hoop","Hoops","Land in every hoop, in any order."],
	"dig":["dig","Dig for bones","Dig at each mound. Avoid the holes."],
	"tunnel_a":["tunnel_a","Tunnel","Land on a letter to exit at its twin."],
	"pairs":["tunnel_b","Two tunnels","A leads to A. B leads to B."],
	"mud":["mud","Muddy paws","Slide one square along each arrow."],
	"blue":["blue","Blue truck","Moves one square. Avoid the stripes."],
	"green":["green","Green truck","Moves two squares. The middle is safe."],
	"scooter":["scooter","Scooters","Watch for two-square diagonal moves."],
	"bike":["bike","Tamales!","Bikes move one space and turn right at barriers."],
	"dog":["dog","A new friend","Dogs step forward, then turn right."],
	"ice1":["ice1","Thin ice","More cracks mean fewer visits."],
	"sheep":["sheep","A little nudge","Land on or beside a sheep to move it."],
	"pen":["pen","Round them up","Land beside sheep to push them into pens."],
	"roam":["roam","Wandering sheep","They walk each turn and reverse at barriers."],
	"gate":["gate","Hold the gate","Keep a sheep on the plate to hold it open."],
	"dash":["dash","Dash","Collect the arrow for one straight jump."],
	"diagonal":["diagonal","Diagonal","Collect the arrow for one diagonal jump."],
	"inventory":["inventory","Carry powers","Tap a power to use it. Each costs one move."],
	"bark":["bark","Bark","Pick up Bark, then use it on a rock."],
	"scatter":["sheep","Make room","Bark to scatter the sheep."],
	"pause":["bark","Stop traffic","Bark at Turing’s spot to pause traffic."],
	"crossing":["sign","Two boards, one walk","Peek ahead. Both boards share moves."],
	"lift":["lift","Going up","Take the elevator to board two."],
	"sign":["sign","Onward","Follow the sign to board two."],
	"carry":["inventory","Pack for board two","Unused powers come along."],
	"resize":["sign","A new size","Peek before crossing."],
	"flag":["flag","Look for the flag","Finish your tasks, then jump to the flag."],
	"exit":["exit","Find the door","Reach it before you run out of moves."]
}

static func keys(level: Dictionary, floor_id: int, held: Array = []) -> Array[String]:
	var field: Dictionary = level.boards[floor_id]
	var kinds: Array = field.get("items",{}).values()
	var present := {}
	var powers := held.size()
	for kind: String in kinds:
		present[kind.get_slice("_",0)] = true
		if kind in Items.POWERS:
			powers += 1
	var result: Array[String] = ["jump"]
	if not field.blocked.is_empty():
		result.append("blocked")
	if "chicken" in present or "steak" in present:
		result.append("treat")
	if field.has("race"):
		result.append(field.race)
	elif field.has("errands"):
		result.append("errands")
	elif not field.balls.is_empty():
		result.append("ball")
		if field.balls.size()>1:
			result.append("several")
	if field.has("tower"):
		result.append("ring")
		if not field.balls.is_empty():
			result.append("mixed")
	for kind: String in ["hoop","dig"]:
		if kind in present:
			result.append(kind)
	if floor_id+1 < level.boards.size():
		result.append("crossing")
		result.append("lift" if level.place=="home" else "sign")
		if powers>0:
			result.append("carry")
		if Rules.side(level,floor_id)!=Rules.side(level,floor_id+1):
			result.append("resize")
	elif not field.balls.is_empty() and not field.has("race"):
		result.append("basket")
	else:
		result.append("exit" if level.place=="home" else "flag")
	if "tunnel" in present:
		result.append("tunnel_a")
		if "tunnel_b" in kinds:
			result.append("pairs")
	if "mud" in present:
		result.append("mud")
	if present.has("ice1") or present.has("ice2") or present.has("ice3"):
		result.append("ice1")
	for kind: String in Items.TRAFFIC:
		if kind in present:
			result.append(kind)
	for kind: String in ["sheep","pen","roam","gate"]:
		if kind in present:
			result.append(kind)
	for kind: String in Items.POWERS:
		if kind in present or kind in held:
			result.append(kind)
	if powers>1:
		result.append("inventory")
	if "bark" in result:
		if "sheep" in present or "roam" in present:
			result.append("scatter")
		for kind: String in Items.TRAFFIC:
			if kind in present:
				result.append("pause")
				break
	return result

const LINES := {
	"home":"My little shepherd and I are looking for the best place to play fetch.",
	"park":"I said one throw. We both know how this ends.",
	"redmond":"I heard the truck. Turing knew three blocks ago.",
	"kirkland":"We watched the boats. Then someone bounced a ball.",
	"bainbridge":"At the ferry rail, I looked back. He looked ahead.",
	"seattle":"I looked up at the Space Needle. He looked up at me.",
	"alki":"I dug a little hole in the sand. Turing had some suggestions.",
	"orcas":"For once we sat still and looked at the same view.",
	"orchard":"I thought we were here for apples. Then he saw the sheep.",
	"snow":"His white paws disappeared. The tracks gave him away.",
	"departure":"“My turn, Turing. Let’s visit my favorite places in México.”",
	"xochimilco":"I pointed out the flowers. Turing pointed out a duck.",
	"coyoacan":"Meet my family in Coyoacán! Our walks are in Journal → Stories.",
	"san_angel":"Turing wore a purple petal for two whole blocks.",
	"museo":"I showed him El Paraguas. He followed the water.",
	"ajusco":"We came for a hike. Turing found sheep to count.",
	"marquesa":"I rested. Turing checked on every last sheep.",
	"homecoming":"Back home, I took off my shoes. Turing brought me his ball."
}
