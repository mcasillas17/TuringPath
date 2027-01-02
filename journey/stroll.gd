class_name TrailStroll
extends RefCounted

## Distances are measured on the original painting using Godot's native C++
## Curve2D arc-length sampler so feet stay on the road through any resize.
var _curve := Curve2D.new()
var curve: Curve2D:
	get: return _curve
var points := PackedVector2Array()
var crossings: Array[Vector2] = []
var length := 0.0
var distance := 0.0
var duration := 0.0
var time := 0.0
var position := Vector2.ZERO
var direction := Vector2.ZERO
var focus := Vector2.ZERO
var stride := 0.0
var size: Vector2
var lead: float
var settle: float

func _init(extent: Vector2) -> void:
	size=extent

func append(point: Vector2) -> void:
	if not points.is_empty():
		var gap := points[-1].distance_to(point)
		if gap<.001:
			return
		length+=gap
	points.append(point)
	_curve.add_point(point)

func start(reverse: bool, local: bool) -> void:
	if reverse:
		points.reverse()
		_curve.clear_points()
		for p: Vector2 in points:
			_curve.add_point(p)
		for i in crossings.size():
			crossings[i]=Vector2(length-crossings[i].y,length-crossings[i].x)
	length=_curve.get_baked_length()
	lead=.14 if local else .42
	settle=.16 if local else .25
	duration=clampf(length/260,.44,3.6) if local else clampf(length/395,1.4,5.8)
	# Keep the gait legible when shortening a long replay trip.
	stride=maxf(92 if local else 148,length/duration*.33)
	advance(0)

func sample(at: float) -> Vector2:
	if points.is_empty():
		return Vector2.ZERO
	if at<=0:
		return points[0]
	if at>=length:
		return points[-1]
	return _curve.sample_baked(at, false)

func progress() -> float:
	return minf(1.0,time/(lead+duration+settle))

func departure() -> float:
	return smoothstep(0,lead,time)

func arrival() -> float:
	return smoothstep(lead+duration,lead+duration+settle,time)

func afloat() -> bool:
	for span in crossings:
		if distance>=span.x and distance<=span.y:
			return true
	return false

func advance(delta: float) -> void:
	time+=delta
	# Short acceleration ramps, then a constant pace regardless of how
	# densely the artist marked the bends on this stretch.
	var t := clampf((time-lead)/duration,0,1)
	var ramp := minf(.2,.17/duration)
	var u := minf(t,1-t)
	var portion := u*u/(2*ramp) if u<ramp else u-ramp*.5
	distance=length*(portion/(1-ramp) if t<.5 else 1-portion/(1-ramp))
	var foot := sample(distance)
	position=foot/size
	# Look through sharp corners without cutting them with the paws.
	var look := minf(stride*.33,52)
	var tangent := sample(distance+look)-sample(distance-look)
	if not tangent.is_zero_approx():
		direction=tangent.normalized()
	focus=(sample(distance-look*1.8)+foot*2+sample(distance+look*2.5))*.25/size

func draw(canvas: Control, foot: Vector2, height: float, theme: String) -> void:
	if afloat():
		var hull := Boats.boat("bainbridge")
		var k := height/86.0
		var deck := foot-Vector2(0,(14+2*sin(time*6))*k)
		for i in 4:
			var wake := foot-direction*(15+fposmod(time*60+i*10,40))*k
			canvas.draw_line(wake-Vector2(4,0),wake+Vector2(4,0),Color("d8ffff"),2)
		canvas.draw_texture_rect(hull,Rect2((deck-Vector2(56,83)*k).round(),hull.get_size()*k),false)
		canvas.sitting(deck-Vector2(0,24*k),54*k,0)
	elif time<lead or time>=lead+duration:
		canvas.sitting(foot-Vector2(0,height*.5),height/.89,0)
	else:
		var row := 0
		if absf(direction.y)>absf(direction.x)*1.22:
			row=1 if direction.y>0 else 2
		var frame := floori(distance*4/stride)%4
		var cel: Rect2=CELS[row*4+frame]
		var factor := height/cel.size.y
		var anchor := Vector2(cel.size.x*.5,cel.size.y-5)
		if row==0:
			# Register the shoulder and hips, ignoring the moving tail.
			anchor.x=EYES[frame]-cel.position.x-88
		var target := Rect2((-anchor*factor).round(),cel.size*factor)
		# Soft sunlit ground halo lifts Turing cleanly off busy painted bridges and foliage.
		canvas.draw_set_transform(foot.round(),0,Vector2(1,0.34))
		canvas.draw_circle(Vector2.ZERO,height*(.58 if row==0 else .44),Color(1.0,0.96,0.78,0.45))
		canvas.draw_circle(Vector2.ZERO,height*(.46 if row==0 else .34),Color(1.0,0.98,0.88,0.40))
		canvas.draw_set_transform(Vector2.ZERO)
		canvas.shadow(foot,height*(.48 if row==0 else .34))
		var left := row==0 and direction.x<0
		var tex := sheet()
		canvas.draw_set_transform(foot.round(),0,Vector2(-1 if left else 1,1))
		var source_tex: Texture2D = _brown_eye_sheet() if left else tex
		canvas.draw_texture_rect_region(source_tex,target,cel)
		Bandana.draw(canvas,tex,cel,target,theme)
		if theme==Bandana.RACING:
			var fit: Vector3=[Vector3(26,91,49),Vector3(1,89,49),Vector3(0,94,50)][row]
			canvas.Helmet.draw(canvas,Vector2.ZERO,height/115.0,fit,["side","front","rear"][row],-7 if row==0 else 0)
		canvas.draw_set_transform(Vector2.ZERO)

static var _sheet: Texture2D
static func sheet() -> Texture2D:
	if _sheet == null:
		_sheet = load("res://art/turing-map-walk.png")
	return _sheet
const Bandana := preload("res://game/bandana.gd")
const Boats := preload("res://game/journey_art.gd")
const EYES := [305,651,1011,1360]
static var _left_sheet: Texture2D = null

## Iris-only blue->amber remap for left-facing profile frames so sclera highlights
## and crisp dark eyelashes stay completely unmuddied. Built lazily from sheet().
static func _brown_eye_sheet() -> Texture2D:
	if _left_sheet == null:
		var img := sheet().get_image().duplicate() as Image
		if img.is_compressed():
			img.decompress()
		for f in EYES.size():
			var ex: int = EYES[f]
			for y in range(78, 114):
				for x in range(ex - 14, ex + 14):
					var c := img.get_pixel(x, y)
					if c.a > 0.5 and c.b > c.r + 0.08 and c.g > c.r + 0.02:
						var lum := clampf(c.get_luminance(), 0.15, 0.92)
						img.set_pixel(x, y, Color(lum * 1.05, lum * 0.62, lum * 0.28, c.a))
		_left_sheet = ImageTexture.create_from_image(img)
	return _left_sheet
# Full drawings with a common ground line for each orientation.
const CELS := [
	Rect2(40,25,332,282),Rect2(403,25,310,282),Rect2(748,25,327,282),Rect2(1111,25,313,282),
	Rect2(87,358,216,301),Rect2(439,358,216,301),Rect2(791,358,216,301),Rect2(1143,358,216,301),
	Rect2(93,711,216,322),Rect2(439,711,216,322),Rect2(790,711,216,322),Rect2(1139,711,216,322)
]
