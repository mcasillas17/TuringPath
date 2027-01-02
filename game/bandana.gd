@tool
class_name BandanaRenderer
extends RefCounted

## Wardrobe layer. These small windows locate the cloth on each complete
## drawing. The winter print and all underlying sprite sheets stay intact.
# One outfit key keeps the helmet and full-width checks inseparable.
const RACING := "grand_prix"
const BLACK_CHECK := [Color("242132"),Color("16162a"),Color("393449")]
const WHITE_CHECK := [Color("fff9df"),Color("d2c7bb"),Color("fffdf0")]
const NECK := {
	# Map walk, side, front and rear
	Vector2i(40,25):Rect2i(250,164,56,49),
	Vector2i(403,25):Rect2i(597,165,45,48),
	Vector2i(748,25):Rect2i(955,167,55,47),
	Vector2i(1111,25):Rect2i(1304,165,56,50),
	Vector2i(87,358):Rect2i(166,522,75,51),
	Vector2i(439,358):Rect2i(518,521,73,48),
	Vector2i(791,358):Rect2i(870,521,72,51),
	Vector2i(1143,358):Rect2i(1222,523,71,52),
	Vector2i(93,711):Rect2i(161,830,85,19),
	Vector2i(439,711):Rect2i(504,830,86,21),
	Vector2i(790,711):Rect2i(855,830,86,19),
	Vector2i(1139,711):Rect2i(1207,830,84,19),
	# Seated and board moves
	Vector2i.ZERO:Rect2i(132,213,100,70),
	Vector2i(33,66):Rect2i(204,195,29,45),
	Vector2i(344,28):Rect2i(517,154,34,39),
	Vector2i(667,7):Rect2i(832,130,31,33),
	Vector2i(949,29):Rect2i(1133,151,49,40),
	Vector2i(31,379):Rect2i(191,502,55,43),
	Vector2i(330,339):Rect2i(507,450,52,39),
	Vector2i(647,323):Rect2i(820,434,46,39),
	Vector2i(947,342):Rect2i(1138,460,51,41),
	Vector2i(32,686):Rect2i(176,813,63,49),
	Vector2i(330,649):Rect2i(491,763,64,41),
	Vector2i(647,636):Rect2i(800,744,66,44),
	Vector2i(949,658):Rect2i(1122,783,61,48),
	Vector2i(35,993):Rect2i(164,1131,74,51),
	Vector2i(43,31):Rect2i(85,157,45,37),
	Vector2i(362,5):Rect2i(398,131,44,37),
	Vector2i(660,4):Rect2i(700,127,45,36),
	Vector2i(969,45):Rect2i(1008,167,49,37),
	Vector2i(44,351):Rect2i(83,468,56,48),
	Vector2i(366,325):Rect2i(401,435,54,40),
	Vector2i(667,325):Rect2i(706,431,53,36),
	Vector2i(973,352):Rect2i(1014,471,51,39),
	Vector2i(43,975):Rect2i(80,1111,80,54),
	Vector2i(13,68):Rect2i(161,221,61,52),
	Vector2i(328,18):Rect2i(470,172,57,48),
	Vector2i(634,8):Rect2i(773,155,66,50),
	Vector2i(937,31):Rect2i(1097,189,69,52),
	Vector2i(15,378):Rect2i(145,536,60,52),
	Vector2i(331,330):Rect2i(458,489,57,49),
	Vector2i(643,317):Rect2i(758,470,53,45),
	Vector2i(954,341):Rect2i(1082,514,56,43),
	Vector2i(34,691):Rect2i(98,859,58,47),
	Vector2i(344,642):Rect2i(412,810,54,41),
	Vector2i(658,633):Rect2i(726,796,46,38),
	Vector2i(956,660):Rect2i(1042,839,40,34),
	Vector2i(14,1009):Rect2i(118,1177,43,45),
	Vector2i(326,963):Rect2i(428,1129,38,30),
	Vector2i(633,952):Rect2i(748,1144,4,2),
	Vector2i(939,979):Rect2i(1047,1156,29,28),
}
# Seven-stitch motifs follow the fabric across every pose. Snowman is the
# original print in the atlas and needs no overlay.
const PRINTS := {
	"home":    [" WW WW ","WWWWWWW","WWWWWWW"," WWWWW ","  WWW  ","   W   "],
	"park":    ["  yyy  "," yyyWW ","yyyWyyg","yyWyyyg","yWyyyyg"," Wyygg ","  ggg  "],
	"redmond": ["   W   ","  Wmg  ","   m   ","  mmg  "," Wmmmg ","mmmmmgg","   Y   "],
	"kirkland":["   W   ","  WW C "," WWW CC","WWWW CC","   W   "," YYYYY ","  BBB  "],
	"seattle": ["  WWW  "," WWWWW ","WWWWWWW","BBWWWBB","       "," B B B ","B B B  "],
	"alki":    ["   W   ","   Y   ","YYYYYYY"," CYYYC ","  CYC  "," CC CC "," C   C "],
	"orchard": ["   Y gg","   Yg  "," RR RR ","RWRRRRC","RRRRRRC"," RRRRC ","  R C  "],
	"xochimilco":["   W   "," P W P "," PWWWP ","CPWYWPC"," PPPPP ","g  m  g"," gmmmg "],
	"san_angel":["  C C  "," PCCCP ","CCYYYCC"," PCWCP ","CCYYYCC"," PCCCP ","  C C  "],
	"museo":   ["   Y   ","  YWY  "," YWmWY ","YWmgmWY"," YWmWY ","  YWY  ","   Y   "],
	"ajusco":  ["   W   ","  WWW  "," WWBWW "," BWBWBW","BBmBBBB","BmmBmmB","mmmgmmm"],
	"coyoacan":["   K   ","BB K BB","BWBBBWB"," BBKBB ","  BKB  "," BW WB ","  B B  "],
	"marquesa":["  W W  ","  Y Y  ","Y     Y","Y YYY Y"," YWYYY "," YYYYY ","  Y Y  "],
	"bainbridge":["   Y   ","  WWW  "," WKWKW ","WWWWWWW","KWKWKWK"," mmmmm "," B B B "],
	"orcas":   ["KK   KK","KWW WWK"," KKKKK ","  KKK  ","   K   ","WB K BW"," BBBBB "]
}
const INK := {
	"W":Color("fff7df"), "g":Color("93bd36"), "y":Color("edfc61"),
	"m":Color("76efbc"), "Y":Color("ffdb59"), "C":Color("ff9060"),
	"B":Color("78d8ff"), "R":Color("fa3846"), "P":Color("ff94c5"), "K":Color("1e2342")
}
# Cloth, shadow under the fold, highlight behind the chin.
const FABRIC := {
	"home":[Color("dd3d45"),Color("ab283e"),Color("ff7562")],
	"park":[Color("2759ac"),Color("173976"),Color("4689d5")],
	"redmond":[Color("006457"),Color("004641"),Color("138973")],
	"kirkland":[Color("1077aa"),Color("115687"),Color("279bcb")],
	"seattle":[Color("674799"),Color("462e76"),Color("926bc6")],
	"alki":[Color("087f8a"),Color("095960"),Color("22acaa")],
	"orchard":[Color("ffdea0"),Color("e3a456"),Color("fff1be")],
	"xochimilco":[Color("16487a"),Color("19295b"),Color("236ba4")],
	"san_angel":[Color("932457"),Color("621544"),Color("c9396a")],
	"museo":[Color("174b52"),Color("122f3d"),Color("24746b")],
	"ajusco":[Color("4d4880"),Color("343264"),Color("7667ae")],
	"coyoacan":[Color("b33a66"),Color("7f244a"),Color("e95c86")],
	"marquesa":[Color("9c2c2a"),Color("601627"),Color("d65336")],
	"bainbridge":[Color("355696"),Color("1d336e"),Color("5779b3")],
	"orcas":[Color("28bcca"),Color("187b9e"),Color("61e1dd")]
}
const SpriteAtlas := preload("res://game/sprite_atlas.gd")
const RECOLOR_SHADER := preload("res://shaders/bandana_recolor.gdshader")
const SHEET_ORIGINS := {
	"turing-map-walk.png": [
		Vector2i(40,25), Vector2i(403,25), Vector2i(748,25), Vector2i(1111,25),
		Vector2i(87,358), Vector2i(439,358), Vector2i(791,358), Vector2i(1143,358),
		Vector2i(93,711), Vector2i(439,711), Vector2i(790,711), Vector2i(1139,711),
	],
	"turing-hop-right.png": [
		Vector2i(33,66), Vector2i(344,28), Vector2i(667,7), Vector2i(949,29),
		Vector2i(31,379), Vector2i(330,339), Vector2i(647,323), Vector2i(947,342),
		Vector2i(32,686), Vector2i(330,649), Vector2i(647,636), Vector2i(949,658),
		Vector2i(35,993),
	],
	"turing-hop-left.png": [
		Vector2i(43,31), Vector2i(362,5), Vector2i(660,4), Vector2i(969,45),
		Vector2i(44,351), Vector2i(366,325), Vector2i(667,325), Vector2i(973,352),
		Vector2i(43,975),
	],
	"turing-hop-down.png": [
		Vector2i(13,68), Vector2i(328,18), Vector2i(634,8), Vector2i(937,31),
		Vector2i(15,378), Vector2i(331,330), Vector2i(643,317), Vector2i(954,341),
		Vector2i(34,691), Vector2i(344,642), Vector2i(658,633), Vector2i(956,660),
		Vector2i(14,1009), Vector2i(326,963), Vector2i(633,952), Vector2i(939,979),
	],
}
static var _patches := {}
static var _masks := {}
static var _atlas: SpriteAtlas
static var _motif_textures: Dictionary[String, Texture2D] = {}
static var _cloth_masks: Dictionary = {}

static func _mask_for_sheet(sheet: Texture2D, origin: Vector2i) -> Dictionary:
	var sid := sheet.get_instance_id()
	var key := [sid,origin]
	if _masks.has(key):
		return _masks[key]
	# Extract compact 1-byte cloth masks for every pose on this sheet from one
	# temporary CPU Image, then immediately release the full Image (0 B retained).
	var img := sheet.get_image()
	if img.is_compressed():
		img.decompress()
	var file := sheet.resource_path.get_file()
	var origins: Array = SHEET_ORIGINS.get(file,[origin])
	for o: Vector2i in origins:
		if NECK.has(o):
			var win: Rect2i = NECK[o].grow(4)
			if win.position.x >= 0 and win.position.y >= 0 and win.end.x <= img.get_width() and win.end.y <= img.get_height():
				_masks[[sid,o]] = _extract_mask(img,win)
	if not _masks.has(key):
		_masks[key] = _extract_mask(img,NECK[origin].grow(4))
	return _masks[key]

static func motif_texture(theme: String) -> Texture2D:
	if not PRINTS.has(theme):
		return null
	if not _motif_textures.has(theme):
		var pattern: Array = PRINTS[theme]
		var img := Image.create_empty(7, 7, false, Image.FORMAT_RGBA8)
		for y in pattern.size():
			for x in mini(7, pattern[y].length()):
				var ch: String = pattern[y][x]
				if INK.has(ch):
					img.set_pixel(x, y, INK[ch])
		_motif_textures[theme] = ImageTexture.create_from_image(img)
	return _motif_textures[theme]

static func create_shader_material(theme: String, center_uv := Vector2(0.5, 0.5), motif_scale := Vector2.ONE) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = RECOLOR_SHADER
	var colors: Array = FABRIC.get(theme, [Color("2597b1"), Color("1d6688"), Color("69d4e0")])
	mat.set_shader_parameter("fabric_base", colors[0])
	mat.set_shader_parameter("fabric_shadow", colors[1])
	mat.set_shader_parameter("fabric_highlight", colors[2])
	mat.set_shader_parameter("cloth_center_uv", center_uv)
	mat.set_shader_parameter("motif_scale", motif_scale)
	var motif := motif_texture(theme)
	mat.set_shader_parameter("has_motif", 1.0 if motif != null else 0.0)
	if motif != null:
		mat.set_shader_parameter("motif_tex", motif)
	return mat

static func cloth_mask(sheet: Texture2D, src: Rect2) -> Dictionary:
	var origin := Vector2i(src.position)
	if not NECK.has(origin):
		return {}
	var window: Rect2i = NECK[origin].grow(4)
	var key := [sheet.get_instance_id(), window]
	if not _cloth_masks.has(key):
		var data := _mask_for_sheet(sheet, origin)
		var dim: Vector2i = data.size
		var center: Vector2 = data.center
		var block: float = data.block
		var bits: PackedByteArray = data.bits
		var mask := Image.create_empty(dim.x, dim.y, false, Image.FORMAT_RGBA8)
		for y in dim.y:
			var row_off := y * dim.x
			var zone := 0.5
			if y > center.y + block * 2.0:
				zone = 0.0
			elif y < center.y - block * 2.0:
				zone = 1.0
			for x in dim.x:
				if bits[row_off + x] != 0:
					mask.set_pixel(x, y, Color(1.0, zone, 0.0, 1.0))
		_cloth_masks[key] = {
			"texture": ImageTexture.create_from_image(mask),
			"window": window,
			"center_uv": center / Vector2(dim),
			"motif_scale": Vector2(dim) / block
		}
	return _cloth_masks[key]

static func draw(canvas: CanvasItem, sheet: Texture2D, src: Rect2, target: Rect2, theme: String) -> void:
	if theme!=RACING and not PRINTS.has(theme):
		return
	var origin := Vector2i(src.position)
	if not NECK.has(origin):
		return
	var window: Rect2i = NECK[origin].grow(4)
	var key := [sheet.get_instance_id(),origin,theme]
	if not _patches.has(key):
		var mask_data := _mask_for_sheet(sheet,origin)
		if _atlas == null:
			_atlas = SpriteAtlas.new(512)
		_patches[key] = _atlas.pack(_paint_mask(mask_data,theme))
	var scale_factor := target.size/src.size
	var corner := target.position+(Vector2(window.position)-src.position)*scale_factor
	canvas.draw_texture_rect(_patches[key],Rect2(corner,Vector2(window.size)*scale_factor),false)

## Fit the accessory to the visible fabric inside its ink outline so it
## stays behind the chin and paws. Keep the same pattern for every blink.
static func _extract_mask(atlas: Image, window: Rect2i) -> Dictionary:
	var w := window.size.x
	var h := window.size.y
	var bits := PackedByteArray()
	bits.resize(w * h)
	var pending: Array[Vector2i] = []
	for y in h:
		for x in w:
			var c := atlas.get_pixel(window.position.x+x,window.position.y+y)
			if c.g-c.r>0.14 and c.g>0.36 and c.g>=c.b-0.04 and c.b-c.r>0.10:
				bits[y*w+x] = 1
				pending.append(Vector2i(x,y))
	var center := Vector2.ZERO
	var count := 0
	while not pending.is_empty():
		var pos: Vector2i = pending.pop_back()
		center += Vector2(pos)
		count += 1
		for delta: Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			var nx := pos.x+delta.x
			var ny := pos.y+delta.y
			if nx<0 or ny<0 or nx>=w or ny>=h or bits[ny*w+nx]!=0:
				continue
			var c := atlas.get_pixel(window.position.x+nx,window.position.y+ny)
			if c.a>0.9 and (c.r>0.50 or (c.b>c.r+0.065 and c.g>c.r+0.06 and c.g>0.23)):
				bits[ny*w+nx] = 1
				pending.append(Vector2i(nx,ny))
	center /= maxi(1,count)
	# Cover the dark embroidery enclosed by fabric while leaving the outer
	# ink outline, the tongue and bright fur above the V untouched.
	for y in range(maxi(0,floori(center.y)-2),h):
		var left := -1
		var row_off := y*w
		for x in w:
			if bits[row_off+x]==0:
				continue
			if left>=0 and x>left+1 and x-left<10:
				for fx in range(left+1,x):
					bits[row_off+fx] = 1
			left = x
	var block := maxf(2.0,roundf(sqrt(float(count))*0.082))
	return {"size":Vector2i(w,h),"center":center,"block":block,"bits":bits}

static func _paint_mask(data: Dictionary, theme: String) -> Image:
	var dim: Vector2i = data.size
	var w := dim.x
	var h := dim.y
	var center: Vector2 = data.center
	var block: float = data.block
	var bits: PackedByteArray = data.bits
	var out := Image.create_empty(w,h,false,Image.FORMAT_RGBA8)
	if theme==RACING:
		# Register large checks to the fabric itself, including the side and
		# back of the scarf. Cache the finished patch with the normal cloth.
		var width := maxf(3.0,block*3.0)
		for y in h:
			var row := floori((y-center.y)/width+0.45)
			var zone := 1 if y>center.y+2*block else (2 if y<center.y-2*block else 0)
			for x in w:
				if bits[y*w+x]==0:
					continue
				var col := floori((x-center.x)/width+0.5)
				out.set_pixel(x,y,WHITE_CHECK[zone] if (row+col)&1 else BLACK_CHECK[zone])
		return out
	var pattern: Array = PRINTS[theme]
	var fabric: Array = FABRIC[theme]
	var low_y := center.y+block*2
	var high_y := center.y-block*2
	var inv_block := 1.0/block
	for y in h:
		var row_off := y*w
		var base_color: Color = fabric[1] if y>low_y else (fabric[2] if y<high_y else fabric[0])
		var uv_y := floori((float(y)-center.y)*inv_block+2.4)
		var pat_row: String = pattern[uv_y] if uv_y>=0 and uv_y<pattern.size() else ""
		for x in w:
			if bits[row_off+x]==0:
				continue
			var color := base_color
			if not pat_row.is_empty():
				var uv_x := floori((float(x)-center.x)*inv_block+3.5)
				if uv_x>=0 and uv_x<7:
					color = INK.get(pat_row[uv_x],color)
			out.set_pixel(x,y,color)
	return out

static func cloth(atlas: Image, window: Rect2i, theme: String) -> Texture2D:
	return ImageTexture.create_from_image(_paint_mask(_extract_mask(atlas,window),theme))
