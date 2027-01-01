@tool
class_name RingArtGenerator
extends RefCounted

## Pixel art for the wooden peg and its three sizes of stacking ring.
## Each palette runs from the underside to the highlight.
const PixelArt := preload("res://game/pixel_art.gd")
const PALETTES := [
	["9e2e3a","df4242","ff7051","ffb181"],
	["b56521","efa22b","ffda47","fff397"],
	["254792","386acd","5daafe","a9edff"]
]
const INK := Color("#30233b")
const SHINE := Color("#fffce4")
const WOOD := Color("#e5994a")
const LIGHT := Color("#ffdb89")
const DARK := Color("#9b4f32")
static var _rings: Array[Texture2D] = []
static var _pegs: Array[Texture2D] = []

static func ring(rank: int) -> Texture2D:
	if _rings.is_empty():
		for i in 3:
			var img := Image.create_empty(33,33,false,Image.FORMAT_RGBA8)
			paint_ring(img,i,14,false)
			_rings.append(PixelArt.pack(img))
	return _rings[rank]

static func tower(count: int) -> Texture2D:
	if _pegs.is_empty():
		for n in 4:
			var img := Image.create_empty(33,33,false,Image.FORMAT_RGBA8)
			oval(img,27,15,4,INK)
			oval(img,27,14,3,DARK)
			oval(img,26,14,3,WOOD)
			oval(img,25,14,3,LIGHT)
			oval(img,25,12,2,WOOD)
			for i in n:
				paint_ring(img,i,21-i*6,true)
			var bottom := 25 if n == 0 else 21-(n-1)*6
			img.fill_rect(Rect2i(13,4,7,bottom-3),INK)
			img.fill_rect(Rect2i(14,3,5,1),INK)
			img.fill_rect(Rect2i(14,5,5,bottom-5),DARK)
			img.fill_rect(Rect2i(14,5,4,bottom-6),WOOD)
			img.fill_rect(Rect2i(15,5,1,bottom-6),LIGHT)
			img.fill_rect(Rect2i(15,4,3,2),LIGHT)
			img.set_pixel(15,4,SHINE)
			_pegs.append(PixelArt.pack(img))
	return _pegs[count]

static func oval(img: Image, cy: int, rx: int, ry: int, color: Color) -> void:
	for y in range(-ry,ry+1):
		var half := floori((rx+0.45)*sqrt(1.0-pow(float(y)/(ry+0.35),2)))
		img.fill_rect(Rect2i(16-half,cy+y,2*half+1,1),color)

static func paint_ring(img: Image, rank: int, y: int, on_peg: bool) -> void:
	var colors: Array = PALETTES[rank]
	var rx := 14 - 3*rank
	var ry := 4 if on_peg else 9-rank
	var depth := 3 if on_peg else 4
	# Round side wall, bright lip, then the recessed opening.
	for offset in range(depth+1):
		oval(img,y+offset,rx,ry,INK)
	for offset in range(depth-1,-1,-1):
		oval(img,y+offset,rx-1,ry-1,Color(colors[0 if offset > 1 else 1]))
	oval(img,y,rx-1,ry-1,Color(colors[2]))
	oval(img,y-1,rx-2,ry-2,Color(colors[3]))
	oval(img,y,rx-2,ry-2,Color(colors[2]))
	var hole := 3 if on_peg else 6-rank
	var inner_height := 1 if on_peg else 4-rank
	oval(img,y,hole,inner_height,INK)
	if not on_peg:
		oval(img,y,hole-1,inner_height-1,Color(colors[0]))
		oval(img,y+1,hole-1,inner_height-1,INK)
		oval(img,y+1,hole-2,maxi(0,inner_height-2),Color.TRANSPARENT)
	img.fill_rect(Rect2i(16-rx+3,y-1,2,1),SHINE)
	img.set_pixel(16-rx+2,y,SHINE)
	img.set_pixel(16+rx-3,y+1,Color(colors[3]))
	img.fill_rect(Rect2i(16-rx+3,y+ry-1,2,1),Color(colors[1]))
