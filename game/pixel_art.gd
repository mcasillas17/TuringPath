@tool
class_name PixelArtCanvas
extends RefCounted

## Fixed resolution for board props. Draw once, then scale with nearest filtering.
const SpriteAtlas := preload("res://game/sprite_atlas.gd")
const INK := "2b2237"
const CREAM := "fff9dc"
const PAW := ["  xx  xx  ","  xx  xx  ","xx      xx","xx  xx  xx","   xxxx   ","  xxxxxx  ","  xxxxxx  ","  xx  xx  "]
static var _atlas: SpriteAtlas
static var _shadow_tex: AtlasTexture
var image := Image.create_empty(41,41,false,Image.FORMAT_RGBA8)

static func pack(img: Image) -> AtlasTexture:
	if _atlas == null:
		_atlas = SpriteAtlas.new(512)
	return _atlas.pack(img)

static func shadow_sprite() -> AtlasTexture:
	if _shadow_tex == null:
		var img := Image.create_empty(64,16,false,Image.FORMAT_RGBA8)
		for y in 16:
			for x in 64:
				var dx := (x+0.5-32.0)/31.5
				var dy := (y+0.5-8.0)/7.5
				if dx*dx+dy*dy <= 1.0:
					img.set_pixel(x,y,Color.WHITE)
		_shadow_tex = pack(img)
	return _shadow_tex

func box(x: int, y: int, w: int, h: int, color: String) -> void:
	image.fill_rect(Rect2i(x,y,w,h),Color(color))

func oval(x: int, y: int, rx: int, ry: int, color: String) -> void:
	for dy in range(-ry,ry+1):
		var half := floori((rx+0.45)*sqrt(1.0-pow(float(dy)/(ry+0.35),2)))
		box(x-half,y+dy,2*half+1,1,color)

func stamp(x: int, y: int, pixels: Array, color: String) -> void:
	for row in pixels.size():
		for col in pixels[row].length():
			if pixels[row][col] != " ":
				box(x+col,y+row,1,1,color)

func glint(x: int, y: int, phase: int) -> void:
	if phase > 0:
		box(x-phase,y,phase*2+1,1,CREAM)
		box(x,y-phase,1,phase*2+1,CREAM)
		box(x,y,1,1,"ffffff")
