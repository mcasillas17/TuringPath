class_name TrailFootpath
extends RefCounted

# The bends are authored in ten-walk stretches, measured up from the
# starting clearing. Reflect the next stretch so its entrance meets the exit.
const BENDS := [
	[Vector2(93,0),Vector2(200,39),Vector2(333,22),Vector2(353,132),Vector2(239,176),
	 Vector2(111,159),Vector2(69,274),Vector2(171,341),Vector2(302,321),Vector2(354,435)],
	[Vector2(78,0),Vector2(146,88),Vector2(264,45),Vector2(358,112),Vector2(284,206),
	 Vector2(156,192),Vector2(73,260),Vector2(134,359),Vector2(252,328),Vector2(331,421)],
	[Vector2(80,0),Vector2(206,20),Vector2(323,64),Vector2(269,168),Vector2(145,144),
	 Vector2(60,226),Vector2(147,310),Vector2(255,278),Vector2(354,336),Vector2(305,446)]
]
# Painting-aware bends for water/bridge-heavy destinations keep paths on banks,
# boardwalks, and bridges instead of cutting arbitrarily across canals and rivers.
const PLACE_BENDS := {
	"park":[
		Vector2(188,0),Vector2(298,38),Vector2(346,118),Vector2(246,168),Vector2(114,196),
		Vector2(86,282),Vector2(198,318),Vector2(314,344),Vector2(336,432),Vector2(226,442)
	],
	"xochimilco":[
		Vector2(110,0),Vector2(96,86),Vector2(138,164),Vector2(236,192),Vector2(330,224),
		Vector2(344,312),Vector2(262,368),Vector2(154,346),Vector2(88,424),Vector2(196,438)
	],
	"kirkland":[
		Vector2(92,0),Vector2(142,84),Vector2(248,66),Vector2(336,138),Vector2(276,222),
		Vector2(164,208),Vector2(88,284),Vector2(158,364),Vector2(268,342),Vector2(328,434)
	],
	"bainbridge":[
		Vector2(128,0),Vector2(228,46),Vector2(334,94),Vector2(310,188),Vector2(204,174),
		Vector2(106,232),Vector2(118,326),Vector2(226,356),Vector2(330,396),Vector2(256,438)
	]
}
const WATER_PLACES := ["park","xochimilco","kirkland","bainbridge","alki","orcas"]
const STRIDE := 560.0

static func build(chapter: int, count: int, place := "") -> Dictionary:
	var points := PackedVector2Array()
	for i in count:
		var group := floori(i/10.0)
		var base: Array = PLACE_BENDS[place] if PLACE_BENDS.has(place) else BENDS[(chapter+group)%BENDS.size()]
		var p: Vector2=base[i%10]
		if (group+floori(chapter/3.0))%2==1 and not PLACE_BENDS.has(place):
			p.x=432-p.x
		elif group%2==1 and PLACE_BENDS.has(place):
			p.x=432-p.x
		points.append(p+Vector2(0,group*STRIDE))
	var depth := points[-1].y+186
	for i in count:
		var p := points[i]
		points[i]=Vector2(p.x/432,1.0-(p.y+61)/depth)
	# Store the curved route in map coordinates. Zooming or panning never
	# changes the relationship between numbers, taps and the painted road.
	var segments: Array[PackedVector2Array]=[]
	for i in range(count-1):
		var line := PackedVector2Array()
		for step in 13:
			line.append(points[i].cubic_interpolate(points[i+1],points[maxi(0,i-1)],points[mini(count-1,i+2)],step/12.0))
		segments.append(line)
	return {"points":points,"depth":depth,"segments":segments,"place":place}

static func road(canvas: Control, path: Dictionary, scene: Rect2, field: Rect2, start: int, frontier: int) -> void:
	var unit := clampf(scene.size.x/432.0,.86,1.3)
	var cull := field.grow(24)
	var boardwalk: bool = path.get("place","") in WATER_PLACES
	# Merge consecutive visible segments with matching open/locked state into
	# contiguous polylines instead of issuing 3 draw_polyline calls per segment.
	var open_runs: Array[PackedVector2Array] = []
	var locked_runs: Array[PackedVector2Array] = []
	var pebbles_open: Array[Vector2] = []
	var pebbles_locked: Array[Vector2] = []
	var planks_open: Array[PackedVector2Array] = []
	var planks_locked: Array[PackedVector2Array] = []
	var cur_line := PackedVector2Array()
	var cur_open := false
	for i in path.segments.size():
		var source: PackedVector2Array=path.segments[i]
		var first_pt := (scene.position+source[0]*scene.size).round()
		var last_pt := (scene.position+source[source.size()-1]*scene.size).round()
		if not cull.intersects(Rect2(first_pt,Vector2.ZERO).expand(last_pt).grow(22)):
			if not cur_line.is_empty():
				(open_runs if cur_open else locked_runs).append(cur_line)
				cur_line = PackedVector2Array()
			continue
		var open: bool=start+i<frontier
		if not cur_line.is_empty() and open!=cur_open:
			(open_runs if cur_open else locked_runs).append(cur_line)
			cur_line = PackedVector2Array()
		var from_step := 0 if cur_line.is_empty() else 1
		cur_open = open
		var seg_pts: Array[Vector2] = []
		if boardwalk:
			for s in source.size():
				seg_pts.append((scene.position+source[s]*scene.size).round())
		for step in range(from_step,source.size()):
			var pt: Vector2 = seg_pts[step] if boardwalk else (scene.position+source[step]*scene.size).round()
			cur_line.append(pt)
			if not boardwalk and (step==4 or step==6 or step==8):
				(pebbles_open if open else pebbles_locked).append(pt)
		if boardwalk:
			for j in [2,5,8,11]:
				var dir := (seg_pts[mini(j+1,seg_pts.size()-1)]-seg_pts[maxi(j-1,0)]).normalized()
				var cross := dir.orthogonal()*6.5*unit
				var pair := PackedVector2Array([(seg_pts[j]-cross).round(),(seg_pts[j]+cross).round()])
				(planks_open if open else planks_locked).append(pair)
	if not cur_line.is_empty():
		(open_runs if cur_open else locked_runs).append(cur_line)
	if boardwalk:
		for run: PackedVector2Array in locked_runs:
			canvas.draw_polyline(run,Color("301e2ad4"),20*unit)
			canvas.draw_polyline(run,Color("6e5449"),16*unit)
			canvas.draw_polyline(run,Color("cfb38b"),11*unit)
		for run: PackedVector2Array in open_runs:
			canvas.draw_polyline(run,Color("301e2ad4"),20*unit)
			canvas.draw_polyline(run,Color("8d4d2c"),16*unit)
			canvas.draw_polyline(run,Color("f0b96a"),11*unit)
		var plank_w := maxf(1.5,2.0*unit)
		for pair: PackedVector2Array in planks_locked:
			canvas.draw_line(pair[0],pair[1],Color("6b564a"),plank_w)
		for pair: PackedVector2Array in planks_open:
			canvas.draw_line(pair[0],pair[1],Color("6b3824"),plank_w)
	else:
		for run: PackedVector2Array in locked_runs:
			canvas.draw_polyline(run,Color("402235bd"),20*unit)
			canvas.draw_polyline(run,Color("92705c"),16*unit)
			canvas.draw_polyline(run,Color("e6c797"),12*unit)
		for run: PackedVector2Array in open_runs:
			canvas.draw_polyline(run,Color("402235bd"),20*unit)
			canvas.draw_polyline(run,Color("b56435"),16*unit)
			canvas.draw_polyline(run,Color("ffce68"),12*unit)
		for pt: Vector2 in pebbles_locked:
			canvas.box(Rect2(pt-Vector2.ONE*2.5,Vector2.ONE*5),Color("b79774"))
		for pt: Vector2 in pebbles_open:
			canvas.box(Rect2(pt-Vector2.ONE*2.5,Vector2.ONE*5),Color("fff4af"))
