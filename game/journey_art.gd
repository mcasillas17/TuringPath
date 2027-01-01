@tool
class_name JourneyArtGenerator
extends "res://game/pixel_art.gd"

## Short crossings between boards. All movement uses the same intact,
## paw-registered cels as a normal hop, including the look on landing.
const Places := preload("res://game/places.gd")
const TrailArt := preload("res://game/trail_art.gd")
const FieldArt := preload("res://game/field_art.gd")
const GardenArt := preload("res://game/garden_art.gd")
const MARIGOLD := "ffb82b"
const HIBISCUS := "dd2759"
const WATER := "18698a"
const JADE := "087266"
const MINT := "67d894"
const TIMBER := "854439"
const SUN := "ffd569"
const LANDINGS := [-108,-36,36,108]
const ROOFS := ["redmond","seattle","san_angel","coyoacan"]
static var _boats := {}
static var _crossings: Texture2D

static func draw(scene: Control, place: String, t: float) -> void:
	var k := minf(scene.size.x/288.0,scene.size.y/204.0)
	var water := place in ["xochimilco","alki","kirkland","bainbridge","orcas"]
	if water:
		water_backdrop(scene, Rect2(Vector2.ZERO, scene.size), place == "xochimilco")
		cross_water(scene,place,t,k)
	else:
		Places.backdrop(scene,Rect2(Vector2.ZERO,scene.size),place,0.18)
		cross_land(scene,place,t,k)

static func water_backdrop(canvas: CanvasItem, bounds: Rect2, canal: bool) -> void:
	# Hold a reference until the deferred canvas command has rendered.
	if _crossings == null:
		_crossings = load("res://art/crossings.png")
	var panel := _crossings.get_size() / Vector2(2, 1)
	var available := panel - Vector2(8, 4)
	var crop := bounds.size / maxf(bounds.size.x / available.x, bounds.size.y / available.y)
	var origin := Vector2(panel.x if canal else 0.0, 0) + Vector2(4, 2)
	origin += (available - crop) * Vector2(0.5, 0.13)
	canvas.draw_texture_rect_region(_crossings, bounds, Rect2(origin, crop))

static func boat(place: String) -> Texture2D:
	var kind := "trajinera" if place=="xochimilco" else ("sailboat" if place=="kirkland" else "ferry")
	if not _boats.has(kind):
		var art := new()
		art.image = Image.create_empty(113,106,false,Image.FORMAT_RGBA8)
		match kind:
			"trajinera": art.trajinera()
			"ferry": art.ferry()
			"sailboat": art.sailboat()
		_boats[kind] = ImageTexture.create_from_image(art.image)
	return _boats[kind]

func hull(paint: String, lip: String, rail: String) -> void:
	# The front of the gunwale is registered to the passenger's paws at y=83.
	for i in 20:
		var inset := roundi(pow(float(i)/19,2.0)*15)
		box(inset,81+i,113-inset*2,1,INK)
		if i<18:
			box(inset+3,81+i,107-inset*2,1,paint if i<13 else lip)
	box(1,78,111,10,INK)
	box(3,80,107,6,rail)
	box(3,80,107,2,CREAM)
	box(4,84,105,1,lip)
	for x in [7,99]:
		box(x,83,7,13,INK)
		box(x+2,84,3,10,rail)

func bloom(x: int, y: int, color: String) -> void:
	oval(x,y,6,6,INK)
	for i in 5:
		var p := Vector2i((Vector2.UP.rotated(i*TAU/5)*3).round())
		oval(x+p.x,y+p.y,3,3,color)
		box(x+p.x-1,y+p.y-1,2,1,"ffd490")
	oval(x,y,2,2,TIMBER)
	box(x-1,y-1,3,2,CREAM)

func trajinera() -> void:
	# A flower arch, central paw medallion and cut-paper bunting.
	for i in range(-45,46):
		var top := 4+roundi(pow(i/45.0,2)*20)
		box(56+i,top,1,21,INK)
		box(56+i,top+2,1,17,HIBISCUS)
		box(56+i,top+4,1,12,MARIGOLD)
		box(56+i,top+6,1,8,JADE)
	for x in [9,92]:
		box(x,26,12,55,INK)
		box(x+2,27,8,51,HIBISCUS)
		box(x+3,29,3,48,MARIGOLD)
		for y in [28,41,54,67]:
			bloom(x+6,y,MARIGOLD if y%2==0 else HIBISCUS)
	# The pennant ribbon bows gently beneath the central rosette.
	for i in 7:
		var x := 22+i*10
		var y := 22+roundi(3*sin(i*PI/6))
		box(x,y,10,2,INK)
		var color: String = [HIBISCUS,"08b297",MARIGOLD][i%3]
		for j in 7:
			box(x+j+1,y+2,1,7-absi(3-j),color)
		box(x+3,y+4,3,2,CREAM)
	for i in [-3,-2,-1,1,2,3]:
		bloom(56+i*13,12+i*i*2,MARIGOLD if i%2==0 else HIBISCUS)
	oval(56,14,14,14,INK)
	oval(56,14,12,12,MARIGOLD)
	oval(56,14,10,10,HIBISCUS)
	stamp(51,10,PAW,CREAM)
	hull(HIBISCUS,JADE,MARIGOLD)
	for x in range(19,98,10):
		stamp(x,89,["   xx   ","  xxxx  "," xxxxxx ","  xxxx  ","   xx   "],SUN)
		box(x+3,91,2,2,JADE)

func ferry() -> void:
	# The upper deck and striped stack sit behind the passenger.
	box(70,11,15,20,INK)
	box(72,13,11,17,"e45240")
	box(72,15,11,5,INK)
	box(25,3,3,29,INK)
	box(19,10,15,3,INK)
	box(27,4,17,8,"e74344")
	box(28,6,6,3,CREAM)
	box(15,26,81,52,INK)
	box(17,28,77,49,CREAM)
	box(12,23,87,6,INK)
	box(13,24,85,3,JADE)
	box(17,47,77,6,JADE)
	for y in [32,55]:
		for i in 6:
			var x := 19+i*13
			box(x,y,10,12,INK)
			box(x+1,y+2,8,8,WATER)
			box(x+2,y+2,5,3,"8be2ef")
	box(6,66,101,16,INK)
	box(8,68,97,13,CREAM)
	for x in [16,94]:
		oval(x,73,8,8,INK)
		oval(x,73,7,7,"ed4934")
		box(x-1,66,3,15,CREAM)
		box(x-7,72,15,3,CREAM)
		oval(x,73,4,4,INK)
		oval(x,73,3,3,JADE)
	hull(CREAM,JADE,"49ad8e")
	for i in 9:
		oval(24+8*i,90,2,2,INK)

func sailboat() -> void:
	box(36,1,5,80,INK)
	box(37,3,2,74,TIMBER)
	for i in 18:
		box(40+i,2+floori(i*0.22),1,10-floori(i*0.48),HIBISCUS)
	for y in range(16,74):
		var left := 35-roundi(0.52*(y-16))
		var right := 42+roundi(1.05*(y-16))
		box(left,y,36-left,1,INK)
		box(41,y,right-40,1,INK)
		if y<72 and y>21:
			box(left+2,y,maxi(1,32-left),1,CREAM)
			var stripe := (y>=34 and y<41) or (y>=59 and y<66)
			box(43,y,right-44,1,"ed4c36" if stripe else CREAM)
	hull(WATER,HIBISCUS,SUN)
	box(18,89,77,2,CREAM)

static func cross_water(scene: Control, place: String, t: float, k: float) -> void:
	var canal := place=="xochimilco"
	var origin := scene.size*0.5
	var waterline := origin.y+48*k
	var width := scene.size.x
	# Smoothly blend shimmering water over the lower canal/sound.
	var horizon := waterline - 16.0*k
	var depth := scene.size.y-horizon
	var tint := Color("147b75" if canal else WATER)
	for strip in 36:
		var y := horizon+depth*strip/36.0
		var amount := smoothstep(0,0.40,strip/36.0)
		tint.a = lerpf(0.0,0.18 if canal else 0.28,amount)
		scene.draw_rect(Rect2(0,floorf(y),width,ceilf(y+depth/36.0)-floorf(y)),tint)
	if canal:
		for i in 10:
			var lx := fposmod(i*63.0*k-26*k*t,width)
			var ly := waterline+(18+(i%4)*17)*k
			if ly < scene.size.y - 6*k:
				scene.draw_circle(Vector2(lx,ly),5*k,Color("1a6c50"))
				scene.draw_circle(Vector2(lx-k,ly-k),3.2*k,Color("4aa963"))
				if i%3==0:
					scene.draw_circle(Vector2(lx,ly-k),2*k,Color("ffbe38"))
	# Small moving flecks in the current and a pale wake behind the hull.
	for i in 72:
		var x := fposmod(i*71.0*k-55*k*t,width)
		var y := waterline+fposmod(i*43.0*k,scene.size.y-waterline)
		scene.draw_rect(Rect2(Vector2(x,y).round(),Vector2(3+i%10,1+i%2)*k),Color("a2f6e47e"))
	for sign_x: int in [-1,1]:
		var end := origin.x+sign_x*89*k
		var x := 0.0 if sign_x<0 else end
		var length := origin.x-89*k
		var y := origin.y+36*k
		for i in 3:
			var post := end+sign_x*(7+i*30)*k
			scene.draw_rect(Rect2(post-5*k,y-6*k,10*k,38*k),Color(INK))
			scene.draw_rect(Rect2(post-3*k,y-4*k,6*k,33*k),Color(TIMBER))
			scene.draw_rect(Rect2(post-3*k,y-4*k,2*k,33*k),Color("e89554"))
			scene.draw_rect(Rect2(post-4*k,y+16*k,8*k,4*k),Color(SUN))
		scene.draw_rect(Rect2(x,y,length,12*k),Color(INK))
		scene.draw_rect(Rect2(x,y+k,length,8*k),Color(TIMBER))
		scene.draw_rect(Rect2(x,y+k,length,4*k),Color(SUN))
	var progress := smoothstep(0.26,0.72,t)
	var bob := 2.0*sin(t*TAU*3.0)*sin(PI*progress)
	var deck := origin+Vector2(lerpf(-33,33,progress),36+bob)*k
	var texture := boat(place)
	# The reflection breaks into short bands on the moving water.
	for i in 18:
		var dx := roundf((i*0.35+1)*sin(i*1.7+t*TAU*2.0))
		var ripple := deck+Vector2(-56+dx,20+i*3)*k
		var src := Rect2(0,96-5*i,113,5)
		var dst := Rect2(ripple.round(),Vector2(113,-2-i%2)*k)
		scene.draw_texture_rect_region(texture,dst,src,Color(0.82,0.98,0.95,0.58-0.027*i))
	for i in 8:
		var foam := deck+Vector2(-49-i*2,16+(i%3)*3+sin(t*TAU*6+i)*2)*k
		scene.draw_rect(Rect2(foam.round(),Vector2(8,2)*k),Color("d8fffc"))
	scene.draw_texture_rect(texture,Rect2((deck-Vector2(56,83)*k).round(),texture.get_size()*k),false)
	var d := 53*k
	var seat := deck-Vector2.DOWN*d*0.445
	var jump := Vector2.RIGHT*78*k
	if t<0.20:
		scene.board_hop(seat-jump,seat,d,t/0.20,false)
	elif t<0.30:
		scene.on_ground(seat,d,Vector2i.RIGHT,(t-0.20)*scene.RIDE_SECONDS)
	elif t<0.74:
		var frames: Array = [0,1,2,1,0]+scene.WAG_SWEEP+[0]
		scene.sitting(seat,d,frames[floori((t-0.30)*frames.size()/0.44)])
	elif t<0.94:
		scene.board_hop(seat,seat+jump,d,(t-0.74)/0.20,false)
	else:
		scene.on_ground(seat+jump,d,Vector2i.RIGHT,(t-0.94)*scene.RIDE_SECONDS)

static func cross_land(scene: Control, place: String, t: float, k: float) -> void:
	var roofs := place in ROOFS
	var stone := place=="museo"
	var snow := place=="snow"
	var center := scene.size*0.5
	var heights := [57,38,19,0]
	if roofs:
		heights = [45,6,28,-7]
	elif place=="marquesa" or place=="park":
		heights = [42,21,32,10]
	var d := 52*k
	var seats: Array[Vector2] = []
	for i in 4:
		var x: float = center.x+LANDINGS[i]*k
		var y: float = center.y+heights[i]*k
		seats.append(Vector2(x,y-d*0.445))
		if not roofs and not stone:
			var tree: Texture2D
			if snow:
				tree = FieldArt.icon("fir")
			elif place=="park":
				tree = GardenArt.sprite("bush",i,roundi(2*sin(t*TAU+i)))
			else:
				tree = TrailArt.landmark(place,i%3,roundi(2*sin(t*TAU+i)))
			var span := (28+i%3*6)*k
			scene.draw_texture_rect(tree,Rect2(Vector2(x-42*k,y-span*0.91).round(),Vector2.ONE*span),false)
	# Fill the whole foreground on wide screens as well as portrait.
	var pad := ceili(scene.size.x/(144*k))+1
	for i in range(-pad,4+pad):
		var index := clampi(i,0,3)
		var x := center.x+(i*72-108)*k
		var y: float = center.y+heights[index]*k
		var top := Vector2(x,y)
		if roofs:
			rooftop(scene,top,k,place,index)
		else:
			terrace(scene,top,k,place,index)
	# Each landing has its own pause, independent of the travel distance.
	var leg := minf(2.999,t*3.0)
	var index := floori(leg)
	var phase := leg-index
	var start := seats[index]
	var end := seats[index+1]
	if phase<0.66:
		scene.board_hop(start,end,d,phase/0.66,false)
	else:
		scene.on_ground(end,d,Vector2i((end-start).sign()),(phase-0.66)*scene.RIDE_SECONDS/3.0)
	if snow:
		for i in 55:
			var x := fposmod((i*47+sin(i+t*TAU)*5+24*t)*k,scene.size.x)
			var y := fposmod((i*97+88*t)*k,scene.size.y)
			scene.draw_rect(Rect2(Vector2(x,y).round(),Vector2.ONE*k*(1+i%3)),Color("ffffffbd"))

static func rooftop(scene: Control, top: Vector2, k: float, place: String, index: int) -> void:
	var mexico := place in ["san_angel","coyoacan"]
	var wall: String = ["d65a40","f6b43f","287f9c","d64868"][index] if mexico else ["526983","874f4d","3e5973","775675"][index]
	var height := scene.size.y-top.y
	var x := top.x-31*k
	scene.draw_rect(Rect2(x,top.y,62*k,height),Color(INK))
	scene.draw_rect(Rect2(x+2*k,top.y,58*k,height),Color(wall))
	scene.draw_rect(Rect2(x+2*k,top.y,4*k,height),Color("ffffff30"))
	for row in range(0,ceili(height/(33*k))):
		for col in 3:
			var p := top+Vector2(-24+17*col,17+row*33)*k
			var glow := (row*7+col+index)%3==0
			scene.draw_rect(Rect2(p,Vector2(14,21)*k),Color(INK))
			scene.draw_rect(Rect2(p+Vector2(2,2)*k,Vector2(10,16)*k),Color(SUN if glow else "407492"))
			scene.draw_rect(Rect2(p+Vector2(2,2)*k,Vector2(10,4)*k),Color(CREAM if glow else "64b7ca"))
			scene.draw_rect(Rect2(p+Vector2(6,1)*k,Vector2(2,19)*k),Color(INK))
			scene.draw_rect(Rect2(p+Vector2(2,8)*k,Vector2(10,1)*k),Color(INK))
			scene.draw_rect(Rect2(p+Vector2(-1,20)*k,Vector2(16,2)*k),Color(SUN if mexico else "b4b1a7"))
	scene.draw_rect(Rect2(top+Vector2(-35,0)*k,Vector2(70,10)*k),Color(INK))
	scene.draw_rect(Rect2(top+Vector2(-34,1)*k,Vector2(68,5)*k),Color("d77839" if mexico else "a59499"))
	scene.draw_rect(Rect2(top+Vector2(-34,1)*k,Vector2(68,2)*k),Color(SUN if mexico else CREAM))
	if mexico:
		for i in 10:
			scene.draw_rect(Rect2(top+Vector2(-33+i*7,2)*k,Vector2(2,5)*k),Color("994437"))
		var pot := GardenArt.sprite("block",2 if index%2==0 else 3,0)
		scene.draw_texture_rect(pot,Rect2(top+Vector2(-34,-21)*k,Vector2.ONE*22*k),false)
	elif index%2==1:
		var antenna := top+Vector2(-25,-31)*k
		scene.draw_rect(Rect2(antenna,Vector2(2,31)*k),Color(INK))
		for i in 3:
			scene.draw_rect(Rect2(antenna+Vector2(-5+i,5+i*5)*k,Vector2(12-i*2,2)*k),Color(INK))
		scene.draw_rect(Rect2(antenna-Vector2.ONE*k,Vector2.ONE*4*k),Color("ff5948"))

static func terrace(scene: Control, top: Vector2, k: float, place: String, index: int) -> void:
	var snow := place=="snow"
	var stone := place=="museo"
	var depth := scene.size.y-top.y
	var x := top.x-36*k
	var face := "9ac2d4" if snow else ("b19071" if stone else "794038")
	var trim := "d8f6f8" if snow else ("eace99" if stone else "48943e")
	var lip := "ffffff" if snow else ("fff2cd" if stone else "bfe957")
	scene.draw_rect(Rect2(x,top.y,73*k,depth),Color(face))
	scene.draw_rect(Rect2(x,top.y,73*k,15*k),Color(INK))
	scene.draw_rect(Rect2(x,top.y+2*k,73*k,10*k),Color(trim))
	scene.draw_rect(Rect2(x,top.y+2*k,73*k,4*k),Color(lip))
	if stone:
		for row in ceili(depth/(18*k)):
			var p := Vector2(x,top.y+(17+row*18)*k)
			scene.draw_rect(Rect2(p,Vector2(73,16)*k),Color(trim))
			scene.draw_rect(Rect2(p+Vector2(8+34*(row%2),0)*k,Vector2(2,16)*k),Color(face))
		for i in 6:
			var p := top+Vector2(-36+i*12,4)*k
			scene.draw_rect(Rect2(p,Vector2(8,7)*k),Color(JADE))
			scene.draw_rect(Rect2(p+Vector2(2,2)*k,Vector2(6,3)*k),Color(lip))
	else:
		for i in 11:
			var p := top+Vector2(-36+7*i,10)*k
			var length := (4+(i*5+index*7)%8)*k
			scene.draw_rect(Rect2(p,Vector2(5*k,length+2*k)),Color(INK))
			scene.draw_rect(Rect2(p,Vector2(4*k,length)),Color(trim))
			scene.draw_rect(Rect2(p+Vector2(1,0)*k,Vector2(2*k,length-2*k)),Color(lip))
		for i in ceili(depth/(5*k)):
			var p := top+Vector2((i*17+index*7)%64-32,26+(i*11)%maxi(1,floori(depth/k-27)))*k
			var w := Vector2(3+i%5,2+i%3)*k
			scene.draw_rect(Rect2(p,w),Color("13224622"))
			scene.draw_rect(Rect2(p+Vector2(-2,-2)*k,w),Color("ffffff26"))
