@tool
class_name GardenArtGenerator
extends "res://game/pixel_art.gd"

## The editor and game share the same small set of complete pixel cels.
const LEAVES := [
	["163934","155639","218443","61ad39","a4d94a","e1ee75"],
	["183740","135552","177860","28a66c","6dcc76","c4f38a"],
	["262a48","214054","24656a","389374","81c763","c1ec78"],
	["273039","37502c","548030","82b332","b2d248","fff483"]
]
const FLOWERS := [
	["9b2842","ef4b58","ff9280"],
	["bd7027","ffcc33","ffef86"],
	["583480","9874eb","e0b5ff"],
	["775981","ffdddd","fffbe4"]
]
const POTS := [
	["713534","af452a","ee7542","ffb263"],
	["1d4160","106778","23a7a0","8be5cc"],
	["733b3a","cc6729","efa42b","ffdf77"],
	["533663","804085","bf72bb","fab0c7"],
	["172f52","24528a","518bc1","a1dcff"],
	["733b3a","cc6729","efa42b","ffdf77"]
]
static var _cache := {}

# Keep flowering pots for homes and gardens. Downtown streets and the
# waterfront use evergreen foliage, including in the guide and postcards.
const POTTED := ["home","redmond","seattle","san_angel","museo","coyoacan"]
const GREEN_POTS := [0,1,4,5]

static func style_for(place: String, style: int) -> int:
	if place in ["seattle","redmond","museo","reforma","bellas_artes"]:
		return GREEN_POTS[style]
	if place not in ["park","home","xochimilco","san_angel","coyoacan"]:
		return [1,3][style%2]
	return style

static func sprite(kind: String, style: int, phase: int) -> Texture2D:
	var key := [kind,style,phase]
	if not _cache.has(key):
		var art := new()
		if kind=="bush":
			art.shrub(style,phase)
		else:
			art.houseplant(style,phase)
		_cache[key] = pack(art.image)
	return _cache[key]

func flower(x: int, y: int, style: int, small := false) -> void:
	var colors: Array = FLOWERS[style]
	if small:
		oval(x,y+1,2,2,colors[0])
		stamp(x-2,y-2,["  x  "," xxx ","xxxxx"," xxx ","  x  "],colors[2])
		box(x,y,1,1,"d6701e")
		return
	stamp(x-4,y-3,["   xxx   ","  xxxxx  ","xxxxxxxxx","xxxxxxxxx"," xxxxxxx "," xxxxxxx "," xxx xxx "],colors[0])
	stamp(x-3,y-3,["  xxx  ","xxxxxxx","xxxxxxx"," xxxxx "," xxxxx "," xx xx "],colors[1])
	stamp(x-3,y-3,["  xx   ","x x  xx","xx    x","       "," x  x  "],colors[2])
	box(x-1,y-1,3,2,"ffbc2c" if style!=1 else "9a4628")
	box(x-1,y-1,2,1,CREAM)

func shrub(style: int, phase: int) -> void:
	var green: Array = LEAVES[style]
	var drift := phase
	var mid := roundi(phase*0.5)
	var crown: int = [10,13,9,11][style]
	# Staggered lobes give the silhouettes a high or low crown.
	var clumps := [[8,26,7],[15,30,7],[25,30,8],[33,26,6],
		[10,18+style%2,6],[29,18,8],[20,crown,8],[13,24,7],[25,23,7],[19,17,6]]
	if style==1:
		clumps[4] = [10,16,7]
		clumps[5] = [29,14,7]
	elif style==2:
		clumps[4] = [12,20,6]
		clumps[5] = [28,20,6]
	elif style==3:
		clumps[4] = [10,16,8]
		clumps[5] = [29,13,8]
	# The crown leans into the breeze. Shorter stems bend less and the
	# lower foliage keeps its footprint on the grass.
	for i in [4,5,6,9]:
		var p: Array = clumps[i]
		var dx := drift if i==6 else mid
		p[0] = clampi(p[0]+dx,p[2]+1,39-p[2])
		if absi(drift)==3:
			p[1] += 1
	for p: Array in clumps:
		oval(p[0],p[1],p[2]+1,p[2]+1,INK)
	for p: Array in clumps:
		var x: int = p[0]
		var y: int = p[1]
		var r: int = p[2]
		oval(x,y,r,r,green[1])
		oval(x,y-1,r-1,r-1,green[2])
		oval(x-1,y-3,r-2,r-3,green[3])
		stamp(x-4,y-r+1,["  xxx "," xx  x"," x    "],green[4])
		stamp(x-3,y,["xx   x"," xx xx","    x "],green[1])
		box(x-3,y-3,2,1,green[4])
	for point: Vector2i in [Vector2i(6,25),Vector2i(14,29),Vector2i(24,28),Vector2i(30,21),Vector2i(12,15),Vector2i(19,crown-4)]:
		var dx := drift if point.y<12 else (mid if point.y<22 else 0)
		stamp(point.x+dx,point.y,["   xx","x xx "," xx  "],green[4])
		box(point.x+3+dx,point.y,1,1,green[5])
	match style:
		0:
			flower(10+mid,21,0)
			flower(22+drift,10+int(absi(drift)==3),0)
			flower(27+mid,24,0)
			flower(17,28,3,true)
		1:
			for p in [Vector2i(8,21),Vector2i(18,12),Vector2i(31,17),Vector2i(22,27),Vector2i(15,30)]:
				flower(p.x+(drift if p.y==12 else (mid if p.y<22 else 0)),p.y,1,true)
			flower(20+mid,21,1)
		2:
			for p in [Vector2i(13,22),Vector2i(21,10),Vector2i(29,21)]:
				var dx := drift if p.y==10 else mid
				flower(p.x+dx,p.y,2)
				flower(p.x+dx-2,p.y-2,2,true)
				flower(p.x+dx+3,p.y+2,2,true)
		3:
			flower(10+mid,19,3)
			flower(24+drift,14,3)
			flower(28,27,3)
			flower(15,30,3,true)

func leaf(base: Vector2, tip: Vector2, width: float, style: int) -> void:
	var colors: Array = LEAVES[style]
	var axis := tip-base
	var normal := axis.orthogonal().normalized()
	for y in range(1,28):
		for x in range(1,40):
			var p := Vector2(x,y)-base
			var t := p.dot(axis)/axis.length_squared()
			if t<0 or t>1:
				continue
			var vein := p.dot(normal)
			var span := width*pow(sin(t*PI),0.72)
			if absf(vein)>span+1.0:
				continue
			var tone := 2 if vein<0 else 3
			if absf(vein)<0.85 or t>0.8:
				tone = 4
			if style==3 and absf(vein)>span-0.9:
				tone = 5
			if absf(vein)>span-0.15 or t>0.96:
				tone = 0
			image.set_pixel(x,y,Color(colors[tone]))

func houseplant(style: int, phase: int) -> void:
	var drift := phase
	var tip := roundi(phase*0.6)
	var base := Vector2(20,25)
	match style:
		0: # Broad glossy leaves.
			leaf(base,Vector2(11+drift,4),5,0)
			leaf(base,Vector2(28+tip,2),5,0)
			leaf(base,Vector2(3+maxi(0,tip),12-tip),5,1)
			leaf(base,Vector2(37+mini(0,tip),11+tip),5,0)
			leaf(base,Vector2(18+drift,9),4,0)
		1: # Variegated upright leaves.
			for p in [Vector2(9+tip,8),Vector2(20+drift,1),Vector2(31+tip,6),Vector2(15+drift,5),Vector2(27+tip,12)]:
				leaf(base,p,3.2,3)
		2: # Flowering prickly pear.
			for pad in [[12+tip,15,5,6],[28+tip,11,5,7],[20,17,6,9]]:
				var x: int = pad[0]
				var y: int = pad[1]
				oval(x,y,pad[2]+1,pad[3]+1,INK)
				oval(x,y,pad[2],pad[3],"13755b")
				oval(x-1,y-1,pad[2]-1,pad[3]-1,"41b668")
				stamp(x-3,y-4,["  x  ","x    ","    x","  x  ","x    ","   x "],"def08c")
			flower(13+tip,9,0,true)
			flower(27+drift,5,0,true)
		3:
			for p in [Vector2(5+tip,14),Vector2(35+tip,14),Vector2(11+tip,9),Vector2(30+tip,9),Vector2(21+drift,5)]:
				leaf(base,p,3,1)
			flower(11+tip,13,3)
			flower(20+drift,7,2)
			flower(29+tip,13,2)
			leaf(base,Vector2(12,15),3,0)
		4: # A fan of cool blue-green agave leaves.
			for p in [Vector2(4+tip,15),Vector2(36+tip,15),Vector2(8+tip,7),Vector2(32+tip,7),Vector2(20+drift,2)]:
				leaf(base,p,3.8,2)
			leaf(base,Vector2(15+tip,12),3,1)
			leaf(base,Vector2(25+tip,12),3,1)
		5: # A small evergreen. Keep the lower boughs close to the pot.
			for row in 3:
				var x: int = 20+[tip,tip,drift][row]
				var y := 20-row*6
				var radius := 14-row*3
				for dy in 10:
					var half := roundi(radius*(1.0-dy/10.0))
					box(x-half-1,y-dy,half*2+3,1,INK)
					box(x-half,y-dy,half*2+1,1,"185745" if dy<2 else "22845c")
					box(x-half,y-dy,half+1,1,"359d63")
					box(x-half,y-dy,2,1,"87cf61")
				stamp(x-5,y-4,[" x  xx  ","xx  x   ","       x"],"aada65")
	var pot: Array = POTS[style]
	for y in range(25,39):
		var side := 9+floori((y-25)*0.24)
		box(side,y,41-2*side,1,INK)
		if y<37:
			box(side+2,y,37-2*side,1,pot[0])
			box(side+2,y,34-2*side,1,pot[2] if y<36 else pot[1])
			box(side+3,y,2,1,pot[3])
	box(7,22,27,7,INK)
	box(9,23,23,4,pot[1])
	box(9,23,19,3,pot[2])
	box(10,23,19,1,pot[3])
	box(11,24,3,1,CREAM)
	if style==1 or style==3:
		stamp(13,30,["xx  xx  xx  xx"," x xx x xx xx ","  xx   xx  x  "],CREAM)
	elif style==2:
		box(12,31,17,2,CREAM)
