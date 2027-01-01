@tool
class_name TrailArtGenerator
extends "res://game/pixel_art.gd"

## Additional field props. All moving objects leave space above for their
## heading. Build only a handful of distinct frames, even during long replays.
const RUBY := "c72e4e"
const CORAL := "ff694d"
const GOLD := "ffbb35"
const TEAL := "097887"
const SKY := "5fe5e7"
const BARK := "693938"
const SOIL := "a45b36"
const CLAY := "e59047"
static var _frames := {}

static func icon(kind: String, phase := 0) -> Texture2D:
	var key := [kind,phase]
	if not _frames.has(key):
		var art := new()
		match kind:
			"dig": art.mound(phase)
			"pit": art.pit()
			"bone": art.bone()
			"hoop": art.hoop(phase)
			"scooter": art.scooter(phase)
			"bike": art.bike(phase)
			"sign": art.signpost(phase)
		_frames[key] = pack(art.image)
	return _frames[key]

func bone() -> void:
	# A slanting chew bone with a double lobe on each end.
	for rim in [1,0]:
		var shade := INK if rim else "c5aaa0"
		for i in 15:
			box(10+i,16-floori(i*0.7)-rim,5+rim,6+2*rim,shade)
		for p in [Vector2i(9,17),Vector2i(13,22),Vector2i(24,6),Vector2i(29,11)]:
			oval(p.x,p.y,4+rim,4+rim,shade)
	for i in 15:
		box(10+i,16-floori(i*0.7),5,4,CREAM)
	for p in [Vector2i(9,16),Vector2i(13,21),Vector2i(24,5),Vector2i(29,10)]:
		oval(p.x,p.y,4,3,CREAM)
		box(p.x-2,p.y-2,3,1,"ffffff")

func mound(phase: int) -> void:
	bone()
	for p in [[8,30,6],[15,24,7],[23,21,6],[30,25,6],[35,30,4]]:
		oval(p[0],p[1],p[2]+1,p[2],INK)
	oval(20,32,17,6,INK)
	oval(20,32,15,5,BARK)
	for p in [[8,30,6],[15,24,7],[23,21,6],[30,25,6],[35,30,4],[23,29,7],[15,31,5]]:
		var x: int = p[0]
		var y: int = p[1]
		var r: int = p[2]-1
		oval(x,y,r+1,r,BARK)
		oval(x,y-1,r,r-1,SOIL)
		oval(x-1,y-r+2,r-2,1,CLAY)
		box(x-2,y-r+1,2,1,"ffcd74")
		box(x+1,y,2,2,BARK)
	for p in [Vector2i(2,36),Vector2i(36,35),Vector2i(11,37),Vector2i(27,36)]:
		oval(p.x,p.y,2,2,INK)
		oval(p.x,p.y,1,1,SOIL)
		box(p.x-1,p.y-1,2,1,CLAY)
	glint(36,6,phase+1)

func pit() -> void:
	oval(20,24,19,13,INK)
	oval(20,24,17,12,SOIL)
	oval(20,22,17,10,CLAY)
	oval(20,22,15,9,BARK)
	oval(20,23,14,8,"512d34")
	oval(20,25,13,7,INK)
	oval(20,27,11,5,"190f22")
	for x in [6,14,19,26,31]:
		var y := 13+roundi(absf(20-x)*0.27)
		box(x,y,2,3+x%4,BARK)
		box(x,y-1,3,1,"fac375")
	for p in [Vector2i(4,29),Vector2i(30,34),Vector2i(14,34),Vector2i(9,32),Vector2i(21,36)]:
		oval(p.x,p.y,3,2,INK)
		oval(p.x,p.y,2,1,SOIL)
		box(p.x-1,p.y-1,2,1,CLAY)

func hoop(phase: int) -> void:
	# Two weighted feet and an enamel hoop striped in eight sections.
	for x in [1,30]:
		box(x+3,15,5,24,INK)
		box(x+4,16,3,22,TEAL)
		box(x+4,17,1,20,SKY)
		box(x,35,10,5,INK)
		box(x+1,36,8,2,TEAL)
		box(x+2,36,6,1,SKY)
	for y in 36:
		for x in range(3,38):
			var delta := Vector2(x-20,y-17)
			var radius := delta.length()
			if radius>17.45 or radius<9.6:
				continue
			var tone := INK
			if radius>10.9 and radius<16.25:
				var red := floori((delta.angle()+PI)*12.0/TAU+0.5)%2==0
				var shine := radius-delta.normalized().dot(Vector2(-1,-1))*0.85
				tone = RUBY if red else "c4c2d9"
				if shine<14.0:
					tone = CORAL if red else CREAM
				if shine<12:
					tone = "ffb05d" if red else "ffffff"
			image.set_pixel(x,y,Color(tone))
	glint(9,7,phase+1)

func wheel(x: int, y: int, r: int) -> void:
	oval(x,y,r,r,INK)
	oval(x,y,r-2,r-2,"65738a")
	oval(x,y,r-3,r-3,"d8e0dd")
	if r>5:
		box(x-4,y,9,1,"8493a5")
		box(x,y-4,1,9,"8493a5")
		oval(x,y,2,2,INK)
	oval(x,y,1,1,GOLD)
	box(x-2,y-r+1,3,1,"98a4ba")

func scooter(phase: int) -> void:
	# Step-through lime deck, black grips, kickstand and battery.
	wheel(6,32,5)
	wheel(34,32,5)
	box(4,26,9,4,INK)
	box(3,27,8,2,"b6ef34")
	box(9,29,19,6,INK)
	box(11,30,17,2,"c0fc37")
	box(12,32,15,1,"45ab36")
	box(15,35,3,3,INK)
	for i in 7:
		box(24+i,30-i,6,4,INK)
		box(25+i,30-i,3,2,"60c33e")
	for i in 22:
		var x := 25+floori(i*0.24)
		box(x,i+9,6,1,INK)
		box(x+1,i+9,4,1,"50a92f")
		box(x+1,i+9,2,1,"c3ff40")
	box(20,8,13,5,INK)
	box(21,9,6,2,"60637b")
	box(25,7,6,3,INK)
	box(26,8,4,1,SKY)
	box(30,12,6,6,INK)
	box(32,13,3,4,GOLD)
	box(33,13,2,3,CREAM)
	stamp(10,13,["    xxxxxx","   xxxxxx ","  xxxxxx  "," xxxxxxxxx","xxxxxxxxx ","   xxxxx  ","  xxxxx   ","  xxx     "," xx       "],INK)
	stamp(11,14,["    xxx","   xxx ","  xxx  "," xxxxx ","   xx  ","  xx   "],"ecff36")
	glint(37,14,phase)

func bike(phase: int) -> void:
	# A vendor tricycle with a lidded tamal steamer and striped awning.
	for i in 10:
		box(4+i,28-i,5,4,INK)
		box(5+i,29-i,3,2,CORAL)
		box(10+floori(i*0.6),18+i,4,4,INK)
		box(11+floori(i*0.6),18+i,2,3,RUBY)
	box(6,15,10,5,INK)
	box(7,16,8,1,"996050")
	box(6,28,27,5,INK)
	box(8,29,22,2,CORAL)
	box(16,14,7,3,INK)
	box(18,16,3,7,INK)
	box(19,16,1,6,CREAM)
	box(22,9,3,17,INK)
	box(36,9,3,17,INK)
	box(27,13,6,3,INK)
	box(24,15,12,8,INK)
	box(25,16,10,6,"7a8b9b")
	box(25,16,8,5,"cdd8d5")
	box(26,17,2,4,"ffffff")
	box(23,16,14,2,INK)
	box(21,20,19,11,INK)
	box(22,21,17,8,TEAL)
	box(23,22,5,5,"52d668")
	box(28,22,5,5,CREAM)
	box(33,22,5,5,CORAL)
	box(30,24,1,2,"885531")
	for i in 5:
		var x := 20+4*i
		box(x,6,4,6,INK)
		oval(x+1,11,2,2,INK)
		box(x,7,3,4,CORAL if i%2==0 else CREAM)
		box(x,10,3,2,RUBY if i%2==0 else GOLD)
	wheel(7,31,7)
	wheel(31,32,6)
	oval(17,30,3,3,INK)
	oval(17,30,2,2,GOLD)
	box(17,29,1,3,CREAM)
	var smoke := 3-phase
	stamp(14,smoke,[" x "," xx","  x"," xx","xx ","x  ","xx "," x "],CREAM)

func signpost(phase: int) -> void:
	oval(18,36,12,3,INK)
	oval(18,35,10,2,SOIL)
	box(14,2,9,35,INK)
	box(16,3,5,33,BARK)
	box(16,4,3,31,CLAY)
	box(16,5,1,26,GOLD)
	for y in 25:
		var edge := 40-absi(12-y)
		box(1,y+5,edge,1,INK)
		if y>1 and y<23:
			box(3,y+5,edge-5,1,"a94c2f" if y>17 else GOLD)
		if y>3 and y<20:
			box(4,y+5,edge-8,1,TEAL)
	for i in 2:
		for y in 13:
			var x := 8+9*i+mini(y,12-y)
			box(x,y+12,6,1,INK)
			box(x,y+11,5,1,CREAM if i==phase else GOLD)
	for y in [12,22]:
		box(5,y,2,2,INK)
		box(5,y,1,1,CREAM)

## Static blockers share the same gently swaying crowns and fixed roots
## as the original garden. The shoreline gets a pennant in the breeze.
static func landmark(place: String, style: int, wind: int) -> Texture2D:
	var species := "sandcastle" if place=="alki" else ("apple_tree" if place=="orchard" else "pine")
	var key := [species,style,wind]
	if not _frames.has(key):
		var art := new()
		if species=="sandcastle":
			art.sandcastle(style,wind)
		elif species=="apple_tree":
			art.apple_tree(style,wind)
		else:
			art.pine(style,wind)
		_frames[key] = pack(art.image)
	return _frames[key]

func trunk() -> void:
	box(15,20,11,19,INK)
	box(17,21,7,17,BARK)
	box(18,24,3,13,SOIL)
	box(13,37,15,3,INK)
	box(15,37,11,1,BARK)
	box(17,36,3,2,CLAY)

func apple_tree(style: int, wind: int) -> void:
	trunk()
	var crown := 20+wind
	var fruit: String = ["ff403c","ffbe17","ed3854"][style]
	var shade: String = ["941732","b44c13","7a1237"][style]
	var leaves := [[10,20,9],[30,20,9],[20,21,11],[12,12,8],[28,12,8],[crown,9,8]]
	for p in leaves:
		oval(p[0],p[1],p[2]+1,p[2]+1,INK)
	for p in leaves:
		var x: int = p[0]
		var y: int = p[1]
		var r: int = p[2]
		oval(x,y,r,r,"236242")
		oval(x,y-2,r-1,r-2,"579627")
		oval(x-1,y-4,r-3,r-4,"94c936")
		stamp(x-5,y-5,["    xx"," x xx ","  x   "],"d4ec58")
	for p in [[9,19-style],[30,17+style],[19+style,26],[crown,10]]:
		var x: int = p[0]
		var y: int = p[1]
		box(x-1,y-6,2,5,BARK)
		stamp(x+1,y-6,[" xx","xxx","xx "],"d3ee70")
		oval(x,y,5,4,INK)
		oval(x,y,4,3,shade)
		oval(x-1,y-1,3,2,fruit)
		box(x-2,y-2,2,1,CREAM)

func pine(style: int, wind: int) -> void:
	trunk()
	var green: String = ["29885f","518e3c","2f887e"][style]
	var tip: String = ["6dc558","a5c555","70cf93"][style]
	for layer in range(2,-1,-1):
		var x := 20+roundi((2-layer)*wind*0.5)
		var y := 1+layer*8
		var r := 9+layer*4
		for i in 18:
			var extent := 1+roundi(minf(1.0,i/14.0)*r)
			if i>15:
				extent -= (i-15)*4
			box(x-extent,y+i,extent*2+1,1,INK)
			if i>0 and i<16:
				box(x-extent+2,y+i,extent*2-3,1,"184649")
			if i>1 and i<13:
				box(x-extent+2,y+i,extent*2-5,1,green)
			if i>3 and i<12:
				box(x-extent+2,y+i,3,1,tip)
		stamp(x-5,y+9,["  x   xx"," xx  xx ","xx      "],tip)

func sandcastle(style: int, wind: int) -> void:
	box(19,3,3,16,INK)
	for i in 13:
		var y := 3+roundi(sin(i*0.35+wind)*minf(2.0,i*0.25))
		box(21+i,y,1,9,INK)
		if i<12:
			box(21+i,y+1,1,6,[CORAL,SKY,"d889f2"][style])
	for p in [[20,13],[8,21],[32,21]]:
		var x: int = p[0]
		var y: int = p[1]
		box(x-7,y+4,15,34-y,INK)
		box(x-5,y+5,11,31-y,"ad5836")
		box(x-5,y+5,9,29-y,"eba84c")
		box(x-5,y+5,2,29-y,"ffe58c")
		for i in [-6,0,6]:
			box(x+i-2,y,5,6,INK)
			box(x+i-1,y+1,3,4,"ffcb61")
		box(x-1,y+7,3,4,BARK)
		box(x+1,y+10,2,1,"ffdb72")
	oval(20,32,6,6,INK)
	box(14,32,13,5,INK)
	oval(20,33,4,5,BARK)
	box(16,33,9,4,BARK)
	box(3,37,35,3,INK)
	box(5,37,31,2,"ffd07b")
