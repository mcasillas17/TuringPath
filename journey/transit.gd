class_name TransitScene
extends "res://game/pixel_art.gd"
## Inter-city vignettes. The boat and Turing use the same pixel drawings
## as the puzzle crossings. The little bus has separate front/back layers
## so his original face, collar and bandana can be seen through the window.
const Boats := preload("res://game/journey_art.gd")
const Flight := preload("res://journey/flight.gd")
const RED := "c52d3e"
const LIGHT := "ff6651"
const RUBY := "822641"
const GOLD := "ffbf44"
const JADE := "126259"
const ISLANDS := ["bainbridge","orcas"]
static var _layers := {}

static func mode(origin: String, destination: String, over_border: bool) -> String:
	if origin==destination:
		return ""
	if over_border:
		return "plane"
	if destination in ISLANDS or origin in ISLANDS:
		return "ferry"
	if origin=="xochimilco" or destination=="xochimilco":
		return "trajinera"
	if destination in ["redmond","seattle","san_angel","museo"]:
		return "bus"
	return ""

static func background(origin: String, destination: String, vehicle: String) -> String:
	match vehicle:
		"plane": return "sky"
		"trajinera": return "xochimilco"
		# Use the open Puget Sound island panorama for ferry rides so no static
		# background ferry collides with Turing's moving boat.
		"ferry": return "orcas"
	return destination

static func length(vehicle: String) -> float:
	match vehicle:
		"plane": return 3.5
		"bus": return 2.15
	return 2.6

static func travel(scene: Control, kind: String, t: float, forward: bool) -> void:
	var pane: Rect2=scene.extra_pane if scene.spread() else Rect2(Vector2.ZERO,scene.size)
	var center := pane.get_center()
	var k := minf(pane.size.x/221.0,pane.size.y/285.0)
	if kind=="plane":
		Flight.draw(scene,t,forward,center-scene.size*0.5)
		return
	var dir := 1 if forward else -1
	var outer: Rect2=pane if scene.spread() else scene.view_rect()
	var reach := (pane.size.x*0.53+76*k)
	var y := center.y+pane.size.y*0.12
	# Accelerate past the edges and slow down through the middle so a
	# passenger is legible for most of a short, skippable trip.
	var time := t*2-1.0
	var x := center.x+dir*reach*(0.31*time+0.69*pow(time,5))
	if kind=="bus":
		road_trip(scene,outer,Vector2(x,y),k,t,dir)
	else:
		by_water(scene,outer,Vector2(x,y),k,t,dir,kind=="trajinera")

static func by_water(scene: Control, bounds: Rect2, dock: Vector2, k: float, t: float, dir: int, canal: bool) -> void:
	var surface := dock.y+11*k
	var lower := bounds.end.y
	var turquoise := Color("18867c" if canal else "1d7ca3")
	var deep := Color("0f5768" if canal else "123d62")
	# Bring shimmering water up smoothly over the lower half of the horizon.
	var solid_y := bounds.position.y + bounds.size.y * (0.46 if canal else 0.48)
	var fade_top := solid_y - k * 34.0
	var mist := PackedVector2Array([Vector2(bounds.position.x,fade_top),Vector2(bounds.end.x,fade_top),Vector2(bounds.end.x,solid_y),Vector2(bounds.position.x,solid_y)])
	scene.draw_polygon(mist,PackedColorArray([Color(turquoise,0.0),Color(turquoise,0.0),Color(turquoise,0.94 if not canal else 0.72),Color(turquoise,0.94 if not canal else 0.72)]))
	var quad := PackedVector2Array([Vector2(bounds.position.x,solid_y),Vector2(bounds.end.x,solid_y),bounds.end,Vector2(bounds.position.x,lower)])
	scene.draw_polygon(quad,PackedColorArray([Color(turquoise,0.94 if not canal else 0.72),Color(turquoise,0.94 if not canal else 0.72),deep,deep]))
	scene.box(Rect2(bounds.position.x, solid_y - 1*k, bounds.size.x, 3*k), Color(1.0, 0.96, 0.78, 0.30))
	for i in 75:
		var x := bounds.position.x+fposmod(i*67*k-dir*t*64*k,bounds.size.x)
		var y := solid_y+6*k+fposmod(i*39*k,maxf(8.0,lower-solid_y-6*k))
		var color := Color("b6f5e9") if i%3 else Color("05254c")
		scene.box(Rect2(Vector2(x,y).round(),Vector2(3+i%15,1+i%2)*k),Color(color,0.32+0.19*sin(i+19*t)))
	if canal:
		# Drifting Xochimilco lily pads & marigolds on the reflective canal water.
		for i in 12:
			var lx := bounds.position.x + fposmod(i*97*k - dir*t*48*k, bounds.size.x)
			var ly := surface + (26 + (i%5)*19)*k
			if ly < lower - 8*k:
				scene.draw_circle(Vector2(lx, ly), 6*k, Color("196e52"))
				scene.draw_circle(Vector2(lx-k, ly-k), 4*k, Color("48aa62"))
				if i%3==0:
					scene.draw_circle(Vector2(lx, ly-k), 2.5*k, Color("ffb830"))
	var deck := (dock+Vector2(0,2*k*sin(t*TAU*3))).round()
	var hull := Boats.boat("xochimilco" if canal else "bainbridge")
	for i in 18:
		var shift := roundf(1.5+i*0.38)*sin(31*t+i*1.6)
		var p := deck+Vector2(shift-56,20+i*3)*k
		var src := Rect2(0,96-5*i,113,5)
		scene.draw_texture_rect_region(hull,Rect2(p.round(),Vector2(113,-2-i%2)*k),src,Color(0.78,0.91,1,0.58-i*0.028))
	scene.draw_texture_rect(hull,Rect2((deck-Vector2(56,83)*k).round(),hull.get_size()*k),false)
	var d := 51*k if canal else 54*k
	scene.sitting(deck-Vector2(0,d*0.442),d,pose(t))
	for i in 29:
		var u := fposmod(t*2.1+i*0.137,1.0)
		var p := deck+Vector2(-dir*(41+u*58),12+sin(i*7+u*6.3)*4+u*(i%4)*5)*k
		scene.box(Rect2(p.round(),Vector2(4+i%7,2)*k),Color(scene.WHITE,0.92*(1.0-u)))
	for i in 12:
		var p := deck+Vector2(dir*(43+i),14-11*absf(sin(t*32+i))*i/12)*k
		scene.box(Rect2(p.round(),Vector2(3,2)*k),Color("d8ffff"))

static func pose(t: float) -> int:
	if t>0.38 and t<0.45:
		return 2 if t>0.395 and t<0.435 else 1
	return 3 if t>=0.53 and t<=0.78 else 0

static func road_trip(scene: Control, bounds: Rect2, at: Vector2, k: float, t: float, dir: int) -> void:
	var top := at.y-13*k
	var height := minf(bounds.end.y-top,64*k)
	var width := bounds.size.x
	var left := bounds.position.x
	scene.box(Rect2(left,top,width,height),Color("453654"))
	scene.box(Rect2(left,top+3*k,width,height-3*k),Color("686076"))
	scene.box(Rect2(left,top+height-8*k,width,8*k),Color("3c323e"))
	scene.box(Rect2(left,top+height-6*k,width,4*k),Color("f6bf7e"))
	for i in range(-1,ceili(width/(33*k))+1):
		var x := left+(i*33-fposmod(t*dir*590,33))*k
		scene.box(Rect2(x,top+2*k,32*k,4*k),Color("ffcb89"))
		scene.box(Rect2(x,top+2*k,32*k,k),Color("fff5c2"))
		scene.box(Rect2(x,top+28*k,17*k,2*k),Color("efce94"))
		scene.box(Rect2(x,top+height-5*k,31*k,3*k),Color("ffdc98"))
		scene.box(Rect2(x+11*k,top+18*k,6*k,k),Color("81768c"))
		scene.box(Rect2(x-2*k,top+44*k,11*k,k),Color("4e5060"))
	scene.shadow(at+Vector2(0,2*k),64*k,0.40)
	for side in [-1,1]:
		var axle := at+Vector2(37*side,-9)*k
		scene.draw_texture_rect(bus_part("wheel",false),scene.centered(axle,Vector2.ONE*23*k),false)
		for i in 4:
			var p := axle+Vector2.RIGHT.rotated(i*PI/2+t*dir*53)*4*k
			scene.box(scene.centered(p.round(),Vector2.ONE*2*k),scene.NIGHT)
	var p := (at+Vector2(0,roundf(sin(37*t)*k))).round()
	var r := Rect2(p-Vector2(63,96)*k,Vector2(126,96)*k)
	scene.draw_texture_rect(bus_part("back",dir<0),r,false)
	var d := 54*k
	scene.sitting(p+Vector2(-8*dir,-49)*k,d,pose(t))
	scene.draw_texture_rect(bus_part("front",dir<0),r,false)

static func bus_part(part: String, mirror: bool) -> Texture2D:
	var key := [part,mirror]
	if not _layers.has(key):
		var art := new()
		art.image=Image.create_empty(126,96,false,Image.FORMAT_RGBA8)
		match part:
			"wheel":
				art.image=Image.create_empty(23,23,false,Image.FORMAT_RGBA8)
				art.oval(11,11,11,11,INK)
				art.oval(11,11,8,8,"494759")
				art.oval(11,11,6,6,"bfbdc0")
				art.oval(11,11,2,2,CREAM)
			"back": art.bus_interior()
			"front": art.bus_paint()
		if mirror:
			art.image.flip_x()
		_layers[key]=ImageTexture.create_from_image(art.image)
	return _layers[key]

func bus_interior() -> void:
	# Rounded vintage roof, stowed luggage, three open panoramic windows.
	box(15,11,83,7,INK)
	for pair in [[18,26,JADE],[48,22,"cd8045"],[73,19,"d74644"]]:
		var x: int=pair[0]
		var w: int=pair[1]
		box(x+7,1,10,5,INK)
		box(x+9,2,6,3,GOLD)
		box(x,4,w,12,INK)
		box(x+1,5,w-2,9,pair[2])
		box(x+4,5,2,9,GOLD)
		box(x+w-6,5,2,9,GOLD)
		box(x+1,5,w-2,1,CREAM)
	box(11,14,99,66,INK)
	box(7,17,108,64,INK)
	box(4,22,113,54,INK)
	box(6,22,109,52,CREAM)
	box(9,19,102,5,"ffd478")
	box(12,16,97,4,RED)
	box(8,20,105,3,LIGHT)
	box(15,17,92,1,"ffa557")
	box(8,25,103,34,"793c49")
	for p in [[10,20],[33,47],[83,25]]:
		var x: int=p[0]
		var w: int=p[1]
		box(x,26,w,30,INK)
		box(x+1,27,w-2,28,"37748a")
		box(x+1,28,w-2,20,"63bbc4")
		for j in 14:
			box(x+3+j,43-j,3,1,"adf0d8")
			box(x+9+j/2,52-j,1,1,"70d7cd")
		box(x+2,49,w-4,6,JADE)
		box(x,57,w+1,2,GOLD)

func bus_paint() -> void:
	box(3,56,116,23,INK)
	box(6,58,111,20,CREAM)
	box(5,63,112,16,RED)
	box(6,63,111,4,LIGHT)
	box(6,68,111,2,GOLD)
	box(5,77,111,2,RUBY)
	box(4,79,116,6,INK)
	box(7,79,109,3,RUBY)
	box(11,81,101,1,LIGHT)
	for x in [26,100]:
		for j in 12:
			var dx := roundi(sqrt(152.0-j*j))
			box(x-dx,87-j,2*dx+1,1,INK)
			box(x-dx,85-j,2*dx+1,1,CREAM)
			box(x-dx,84-j,2*dx+1,1,RUBY)
		# Leave the wheel itself open.
		for y in range(76,89):
			for xx in range(x-11,x+12):
				if Vector2(xx-x,y-87).length()<11.1:
					image.set_pixel(xx,y,Color.TRANSPARENT)
	oval(55,69,11,10,INK)
	oval(55,69,10,9,GOLD)
	oval(55,68,8,7,CREAM)
	stamp(50,64,PAW,RED)
	for x in [2,111]:
		box(x,78,13,6,INK)
		box(x+1,79,11,3,"b5ccd1")
		box(x+2,79,9,1,CREAM)
	box(114,65,7,10,INK)
	box(115,66,5,7,GOLD)
	box(117,66,3,5,CREAM)
	box(114,34,7,3,INK)
	box(119,31,5,11,INK)
	box(120,32,3,8,"67bfcc")
	box(2,66,5,8,INK)
	box(3,67,3,4,LIGHT)
