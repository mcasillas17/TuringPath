@tool
extends "res://game/pixel_art.gd"

## Two checker colors, eight variations per color and a strip of matching trim.
## Pack all of a place's artwork together once, regardless of level or board size.
const CELL := 41
const VARIANTS := 8
const TRIM := Rect2(0, 82, 240, 7)
const CAP := Rect2(240, 82, 9, 9)
static var _sheets := {}

static func sheet(place: String, colors: Array) -> Texture2D:
	if place not in ["home", "park", "xochimilco"]:
		return null
	if not _sheets.has(place):
		var art := new()
		var pixels := Image.create_empty(CELL * VARIANTS, CELL * 2 + 9, false, Image.FORMAT_RGBA8)
		for row in 2:
			for variant in VARIANTS:
				art.image.fill(colors[row])
				match place:
					"home": art._floorboards(variant, colors[row])
					"park": art._meadow(variant, colors[row])
					"xochimilco": art._chinampa(variant, colors[row])
				pixels.blit_rect(art.image, Rect2i(0, 0, CELL, CELL), Vector2i(variant, row) * CELL)
		art.image = pixels
		art._trim(place)
		_sheets[place] = pack(pixels)
	return _sheets[place]

static func tile_region(col: int, row: int, seed: int, dark: bool) -> Rect2:
	# Stagger the same eight cels so neighboring squares never repeat.
	const ROW_OFFSETS := [0, 3, 7, 2, 6, 1, 5, 4]
	var variant: int = (col * 3 + ROW_OFFSETS[row % VARIANTS] + seed) % VARIANTS
	return Rect2(variant * CELL, int(dark) * CELL, CELL, CELL)

static func draw_trim(canvas: CanvasItem, texture: Texture2D, grid: Rect2, width: float) -> void:
	var span := grid.size.x
	for offset: float in [-width, span]:
		var across := Rect2(grid.position + Vector2(0, offset), Vector2(span, width))
		# Godot transposes the destination too. Both strips start horizontal.
		var down := Rect2(grid.position + Vector2(offset, 0), across.size)
		canvas.draw_texture_rect_region(texture, across, TRIM)
		canvas.draw_texture_rect_region(texture, down, TRIM, Color.WHITE, true)
		for y: float in [-width, span]:
			canvas.draw_texture_rect_region(texture, Rect2(grid.position + Vector2(offset, y), Vector2.ONE * width), CAP)

func _floorboards(v: int, base: Color) -> void:
	var grain := base.lerp(Color("a64522"), 0.17).to_html(false)
	var shine := base.lerp(Color("fff7ca"), 0.32).to_html(false)
	var joint := base.lerp(Color("873c21"), 0.23).to_html(false)
	for i in 3:
		var y := i * 14
		var k := (v * 7 + i * 11) % 19
		if i == 1:
			box(0, y, CELL, 14, base.lerp(Color("e68b3c"), 0.14).to_html(false))
		if i > 0:
			box(0, y - 1, CELL, 1, joint)
			box(0, y, CELL, 1, shine)
		if i == v % 3:
			var x := 7 + v * 13 % 28
			box(x, y + 1, 1, 12, joint)
			box(x + 1, y + 1, 1, 12, shine)
		if i != (v + 1) % 3:
			box(k + 2, y + 3, 8 + i, 1, shine)
			box(k + 10 + i, y + 4, 6, 1, shine)
		if (i + v) % 5 == 0:
			stamp(24 - k, y + 6, ["   xxxx   ", " xx    xxx", "   xxx    ", "  xxxxx   "], grain)
		else:
			box(21 - k, y + 9, 6 + k % 8, 1, grain)

func _meadow(v: int, base: Color) -> void:
	var shade := base.lerp(Color("297344"), 0.24).to_html(false)
	var leaf := base.lerp(Color("286638"), 0.47).to_html(false)
	var sun := base.lerp(Color("fffb98"), 0.52).to_html(false)
	var grass := base.lerp(Color("276233"), 0.12).to_html(false)
	for i in 6:
		var x := (v * 7 + i * 13) % 34
		var y := 1 + (v * 9 + i * 19) % 36
		stamp(x, y, ["  xxx  ", "xxxxxxx", " xxxx  "], grass)
		box(x + 1, y, 2, 1, sun if i % 2 else shade)
	for i in 2:
		var x := 3 + (v * 5 + i * 19) % 29
		var y := 3 + (v * 3) % 6 + 25 * i
		stamp(x, y, ["  x   ", "x x  x", " xxxx "], leaf)
		stamp(x, y, ["   x x", " x  x "], sun)
	if v in [0, 3, 6]:
		var x := 4 + v * 4
		stamp(x, 4, ["  xx  ", "  xx  ", "xx  xx", "xxxxxx", "  x   ", " x    "], leaf)
		stamp(x, 4, ["  xx  ", "      ", "x   x "], shade)
	elif v in [1, 4]:
		var x := 7 if v == 1 else 31
		stamp(x - 2, 32, ["  x  ", "x xx ", " xxx ", "  x  "], leaf)
		_flower(x, 31, "fffcd7")

func _chinampa(v: int, base: Color) -> void:
	# Short timber walls meet the water at the foot of each garden bed.
	var light := base.lerp(Color("fff594"), 0.44).to_html(false)
	var leaf := base.lerp(Color("166453"), 0.38).to_html(false)
	var shade := base.lerp(Color("1c7c54"), 0.16).to_html(false)
	box(0, 0, CELL, 1, "359fa5")
	box(0, 1, 1, 38, "50bcc2")
	box(1, 1, 39, 1, light)
	box(40, 1, 1, 38, "20748c")
	box(39, 2, 1, 36, leaf)
	box(1, 37, 39, 1, leaf)
	box(1, 38, 39, 1, "a0693e")
	box(0, 39, CELL, 2, "23758b")
	box(0, 40, CELL, 1, "42bcc2")
	box(4 + v * 3, 40, 7, 1, "a3f4da")
	for x in [1, 37]:
		box(x, 1, 3, 1, "359fa5")
		box(x, 37, 3, 2, "74503c")
		box(x, 36, 3, 1, "e3a35b")
		box(x, 36, 2, 1, "ffdb88")
	for i in 3:
		var x := 3 + (v * 13 + i * 7) % 30
		var y := 4 + (v * 5 + i * 9) % 27
		stamp(x, y, ["   xxx  ", "xxxxxxx ", "  xxxxx "], shade)
		box(x + 2, y, 3, 1, light)
	var left := v % 2 == 0
	var x := 3 + v if left else 30 - v
	var y := 4 + v if v < 4 else 33 - v
	stamp(x, y, ["   xx    ", " x xx  xx", "  xxxxx  ", "   xxx   "], leaf)
	if v in [0, 3, 6]:
		_flower(x + 4, y, "ffbd36" if v < 4 else "ff8496")

func _trim(place: String) -> void:
	var tones: Array
	match place:
		"home": tones = ["793b28","ed9851","ffcf7c","d7793e","c06131","e98a41","713527"]
		"park": tones = ["335334","729831","b4db46","92c437","61a036","427533","284937"]
		_: tones = ["18445d","27809e","25a6b9","36c8c1","229eb5","1b819e","14506b"]
	for i in tones.size():
		box(0, 82 + i, 240, 1, tones[i])
	for i in 12:
		var x := 3 + 20 * i + i * 7 % 8
		match place:
			"home":
				box(x, 83, 1, 5, "934427")
				box(x + 1, 83, 1, 4, "ffc267")
				box(x + 5, 85 + i % 2, 8, 1, "ea934c")
			"park":
				stamp(x, 83, [" xx    x ", "  xx xx  ", "   xxx   ", "    x    "], "4d8727")
				stamp(x + 1, 83, [" xx    xx", "   x xx  "], "d1e749")
				if i % 3 == 1:
					_flower(x + 7, 85, "fffee0")
			"xochimilco":
				stamp(x, 83 + i % 3, ["  xxxxx  ", "xx     xx"], "94eee1")
				if i % 6 == 3:
					box(x - 3, 82, 14, 7, "734234")
					for j in 4:
						box(x - 2 + j * 3, 82, 2, 6, "ec9a4f")
						box(x - 2 + j * 3, 82, 1, 6, "ffcf7c")
				elif i % 4 == 1:
					oval(x + 9, 86, 4, 1, "509647")
					_flower(x + 9, 84, "ff88a2")
	box(240, 82, 9, 9, tones[0])
	box(241, 83, 7, 7, tones[4])
	if place == "home":
		box(241, 83, 7, 7, "f4b658")
		box(242, 84, 5, 5, "ba642d")
		box(243, 85, 3, 3, "ffec9d")
	else:
		oval(244, 86, 4, 3, "347238")
		_flower(244, 86, "fff9d2" if place == "park" else "ff797b")

func _flower(x: int, y: int, shade: String) -> void:
	stamp(x - 2, y - 2, ["  x  ", " xxx ", "xxxxx", " xxx ", "  x  "], shade)
	box(x, y, 1, 1, "ef9c31")
