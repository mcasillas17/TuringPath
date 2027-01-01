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
const STRIDE := 560.0

static func build(chapter: int, count: int) -> Dictionary:
	var points := PackedVector2Array()
	for i in count:
		var group := floori(i/10.0)
		var p: Vector2=BENDS[(chapter+group)%BENDS.size()][i%10]
		if (group+floori(chapter/3.0))%2==1:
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
	return {"points":points,"depth":depth,"segments":segments}

static func road(canvas: Control, path: Dictionary, scene: Rect2, field: Rect2, start: int, frontier: int) -> void:
	var unit := clampf(scene.size.x/432.0,.86,1.3)
	for i in path.segments.size():
		var source: PackedVector2Array=path.segments[i]
		var line := PackedVector2Array()
		for p in source:
			line.append((scene.position+p*scene.size).round())
		if not field.grow(24).intersects(Rect2(line[0],Vector2.ZERO).expand(line[-1]).grow(22)):
			continue
		var open: bool=start+i<frontier
		canvas.draw_polyline(line,Color("402235bd"),20*unit)
		canvas.draw_polyline(line,Color("b56435") if open else Color("92705c"),16*unit)
		canvas.draw_polyline(line,Color("ffce68") if open else Color("e6c797"),12*unit)
		for j in [4,6,8]:
			canvas.cut(Rect2(line[j]-Vector2.ONE*2.5,Vector2.ONE*5),Color("fff4af" if open else "b79774"),2)
