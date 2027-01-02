@tool
class_name FetchArtGenerator
extends "res://game/pixel_art.gd"

const PALETTES := [
	["626b16","99ae15","c7dd1f","e6f646","fbff91"],
	["17447c","1466ae","218edd","4abff4","96e8ff"],
	["992739","cc3e2a","f66232","ff8749","ffce7c"],
	["543094","7440be","9852d3","bb79ff","ecc4ff"],
	["94235b","c32e68","ec5184","ff83a5","ffbad2"],
	["136362","128482","1ab493","49dbac","9df7c6"]
]
const BADGE_SWING := [1,1,2,2,1,1,0,-1,-1,-2,-2,-1,-1,0,1,1]
const STAR := ["    x    ","   xxx   ","xxxxxxxxx"," xxxxxxx ","  xxxxx  ","  xxxxx  "," xx   xx "]
static var _balls := {}
static var _baskets := {}
static var _basket_back: Texture2D
static var _basket_fronts := {}
static var _basket_toys := {}
static var _basket_glints := {}

static func ball(style: int, phase: int) -> Texture2D:
	var key := Vector2i(style,phase)
	if not _balls.has(key):
		var sprite := new()
		sprite.paint_ball(style,phase)
		_balls[key] = pack(sprite.image)
	return _balls[key]

func paint_ball(style: int, phase: int) -> void:
	var colors: Array = PALETTES[style]
	oval(20,20,19,19,INK)
	for y in range(-17,18):
		for x in range(-17,18):
			if x*x+y*y > 306:
				continue
			# Round the form with stepped shade bands and a curved stitched seam.
			var light := Vector2(x+6,y+7).length()
			var tone := 0 if light>24 else (1 if light>21 else (2 if light>15 else (3 if light>7 else 4)))
			var shade: String = colors[tone]
			var seam := x+y-4.0*sin((x-y)*0.17)
			var stripe := y-x*0.47-3.0+0.013*x*x
			if (style in [0,4] and absf(seam)<2.6) or (style in [1,5] and absf(stripe)<4.1):
				shade = [ "91868a","cfccc0","f1eedc",CREAM,"ffffff"][tone]
			if style == 2 and absf(stripe+1.0)<3.4:
				shade = ["af3423","d25a26","f8aa21","ffdd48","ffef7c"][tone]
			image.set_pixel(20+x,20+y,Color(shade))
	if style == 3:
		stamp(15,16,PAW,CREAM)
	elif style == 2:
		stamp(16,17,STAR,CREAM)
	box(10,10,3,2,CREAM)
	box(12,9,3,2,CREAM)
	box(9,12,2,2,CREAM)
	glint(14+phase,9,phase)

const BASKET_SCALE := 0.91

static func toys_in(collected: int) -> Array[int]:
	var toys: Array[int] = []
	for i in PALETTES.size():
		if collected & (1<<i):
			toys.append(i)
	return toys

## Both the incoming ball and its final sprite use the same seat.
static func seat(index: int, count: int) -> Vector2i:
	var top := index >= 3
	var row_count := count-3 if top else mini(3,count)
	return Vector2i(20+10*(index%3)-5*(row_count-1),9 if top else 17)

## Composite basket layers on the shared board atlas (fixed 12 sprites total)
## instead of allocating an unbounded texture per (bitmask, total, swing).
static func draw_basket(canvas: CanvasItem, rect: Rect2, collected: int, total: int, tick: int, errands: Array = []) -> void:
	var frame := tick%45-15
	var phase: int = BADGE_SWING[frame] if frame>=0 and frame<BADGE_SWING.size() else 0
	if _basket_back == null:
		var back := new()
		back.paint_basket_back()
		_basket_back = pack(back.image)
	canvas.draw_texture_rect(_basket_back,rect,false)
	var toys := toys_in(collected)
	var count := toys.size()
	var unit := rect.size/41.0
	for i in count:
		var style := toys[i]
		if not errands.is_empty():
			var at := Vector2(seat(i,count))
			var icon := preload("res://game/errand_art.gd").icon(errands[style])
			canvas.draw_texture_rect(icon, Rect2(rect.position+(at-Vector2(7,9))*unit,Vector2(15,15)*unit), false)
			continue
		if not _basket_toys.has(style):
			var toy := new()
			toy.image = Image.create_empty(11,11,false,Image.FORMAT_RGBA8)
			var colors: Array = PALETTES[style]
			toy.oval(5,5,5,5,INK)
			toy.oval(5,5,4,4,colors[1])
			toy.oval(4,4,3,3,colors[3])
			toy.box(3,2,2,2,CREAM)
			toy.box(6,4,2,1,CREAM)
			toy.box(4,5,2,1,CREAM)
			_basket_toys[style] = pack(toy.image)
		var spot := seat(i,count)
		canvas.draw_texture_rect(_basket_toys[style],Rect2(rect.position+Vector2(spot.x-5,spot.y-5)*unit,Vector2(11,11)*unit),false)
	if not _basket_fronts.has(phase):
		var front := new()
		front.paint_basket_front(phase)
		_basket_fronts[phase] = pack(front.image)
	canvas.draw_texture_rect(_basket_fronts[phase],rect,false)
	if count==total and absi(phase)>0:
		var g := absi(phase)
		if not _basket_glints.has(g):
			var shine := new()
			shine.image = Image.create_empty(7,7,false,Image.FORMAT_RGBA8)
			shine.glint(3,3,g)
			_basket_glints[g] = pack(shine.image)
		canvas.draw_texture_rect(_basket_glints[g],Rect2(rect.position+Vector2(32,4)*unit,Vector2(7,7)*unit),false)

## The mask identifies the actual colors fetched, regardless of pickup order.
static func basket(collected: int, total: int, tick: int) -> Texture2D:
	var frame := tick%45-15
	var phase: int = BADGE_SWING[frame] if frame>=0 and frame<BADGE_SWING.size() else 0
	var key := Vector3i(collected,total,phase)
	if not _baskets.has(key):
		if _baskets.size() >= 32:
			_baskets.clear()
		var sprite := new()
		sprite.paint_basket(collected,total,phase)
		_baskets[key] = ImageTexture.create_from_image(sprite.image)
	return _baskets[key]

func paint_basket_back() -> void:
	# Bent willow handle and dark, open lining.
	for y in range(1,20):
		for x in range(5,36):
			var radius := Vector2(x-20,y-16).length()
			if radius>10 and radius<15.5:
				box(x,y,1,1,INK if radius<11.2 or radius>14.3 else ("ffcf72" if radius>12.8 else "b9602d"))
	oval(20,18,19,7,INK)
	oval(20,18,18,6,"ffdb83")
	oval(20,18,17,5,"ab522c")
	oval(20,18,16,4,"522639")

func paint_basket_front(phase: int) -> void:
	# Tapering body with alternating over-and-under weave.
	for y in range(20,38):
		var side := 3+floori((y-20)*0.22)+maxi(0,y-35)
		box(side,y,41-2*side,1,INK)
		if y >= 36:
			continue
		var row := floori((y-20)/3.0)
		for x in range(side+2,39-side):
			var col := (x+3*(row%2))%6
			var color := "bd602c" if col==0 or y%3==1 else ("ffe18b" if y%3==2 else "f4a542")
			if x>30 or y>=34:
				color = "8d4228" if col==0 or y%3==1 else "d27730"
			box(x,y,1,1,color)
	# Folded gingham trim with a paw medallion on the front.
	for x in range(1,40):
		var y := 17+roundi(3.0*(1.0-pow(float(x-20)/19,2)))
		box(x,y,1,7,INK)
		if x>1 and x<39:
			var red := floori(x/3.0)%2==0
			box(x,y+1,1,2,"ff7250" if red else CREAM)
			box(x,y+3,1,2,"bd3440" if red else "ff7250")
			box(x,y+5,1,1,"8a3140")
	var badge := Vector2i(20+phase,28-int(absi(phase)==2))
	oval(badge.x,badge.y,8,8,INK)
	oval(badge.x,badge.y,7,7,"ffda72")
	oval(badge.x,badge.y,6,6,"12605f")
	stamp(badge.x-4,badge.y-4,PAW,CREAM)

func paint_basket(collected: int, total: int, phase: int) -> void:
	paint_basket_back()
	var toys := toys_in(collected)
	var count := toys.size()
	for i in count:
		var spot := seat(i,count)
		var x := spot.x
		var y := spot.y
		var colors: Array = PALETTES[toys[i]]
		oval(x,y,5,5,INK)
		oval(x,y,4,4,colors[1])
		oval(x-1,y-1,3,3,colors[3])
		box(x-2,y-3,2,2,CREAM)
		box(x+1,y-1,2,1,CREAM)
		box(x-1,y,2,1,CREAM)
	paint_basket_front(phase)
	if count==total:
		glint(35,7,absi(phase))
