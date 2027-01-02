@tool
extends "res://game/pixel_art.gd"

## Crisp 24x24 illustrated pixel UI icons matched to Turing's outline weight
## and palette, replacing the coarse 11x11 ASCII bitmap glyphs.
const SIZE := 24
static var _cache := {}

static func icon(key: String, tint: Color = Color("282132")) -> Texture2D:
	var cache_key := [key, tint.to_rgba32()]
	if _cache.has(cache_key):
		return _cache[cache_key]
	var art := new()
	art.image = Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var hex := tint.to_html(false)
	var hi := tint.lightened(0.32).to_html(false)
	var lo := tint.darkened(0.28).to_html(false)
	match key:
		"back": art._arrow_left(hex, hi)
		"prev": art._chevron(-1, hex, hi)
		"next": art._chevron(1, hex, hi)
		"down": art._chevron_down(hex, hi)
		"play": art._play(hex, hi)
		"pause": art._pause(hex, hi)
		"again": art._again(hex, hi)
		"sound": art._speaker(true, hex, hi)
		"quiet": art._speaker(false, hex, hi)
		"lock": art._lock(hex, hi, lo)
		"check": art._check(hex, hi)
		"close": art._close(hex, hi)
		"home": art._home(hex, hi)
		"help": art._help(hex, hi)
		"settings": art._gear(hex, hi)
		"fold": art._fold(hex, hi)
		"cross": art._cross(hex, hi)
		"map": art._folded_map()
		"region": art._compass()
		"list": art._list(hex, hi)
		"stamps": art._stamp_icon()
		"scarf": art._scarf()
		"racing":
			art.box(3,3,2,19,INK)
			art.box(5,3,17,13,INK)
			for y in 3:
				for x in 5:
					if (x+y)%2==0:
						art.box(6+x*3,5+y*3,3,3,CREAM)
			art.box(1,20,7,2,INK)
		"book": art._journal_book()
		"sun": art._sun()
		"heart": art._heart()
		"share": art._share(hex, hi)
		"music": art._music(hex, hi)
		"haptics": art._haptics(hex, hi)
		_: art._help(hex, hi)
	var tex := pack(art.image)
	_cache[cache_key] = tex
	return tex

func _arrow_left(c: String, hi: String) -> void:
	for i in 7:
		box(4 + i, 11 - i, 3, 2 + i * 2, c)
	box(8, 10, 12, 4, c)
	box(9, 10, 10, 1, hi)
	box(6, 11, 2, 1, hi)

func _chevron(dir: int, c: String, hi: String) -> void:
	for i in 7:
		var x := (14 - i) if dir < 0 else (7 + i)
		box(x, 4 + i, 4, 2, c)
		box(x, 18 - i, 4, 2, c)
		if i < 6:
			box(x + (0 if dir < 0 else 1), 4 + i, 2, 1, hi)

func _chevron_down(c: String, hi: String) -> void:
	for i in 7:
		box(4 + i, 8 + i, 2, 4, c)
		box(18 - i, 8 + i, 2, 4, c)
		if i < 6:
			box(4 + i, 8 + i, 2, 1, hi)

func _play(c: String, hi: String) -> void:
	for i in 8:
		var h := maxi(2, 16 - i * 2)
		var y := 12 - h / 2
		box(6 + i * 2, y, 2, h, c)
		if i < 6:
			box(6 + i * 2, y, 2, 1, hi)

func _pause(c: String, hi: String) -> void:
	for x in [6, 14]:
		box(x, 4, 4, 16, c)
		box(x, 4, 4, 2, hi)

func _again(c: String, hi: String) -> void:
	for y in range(4, 21):
		for x in range(4, 21):
			var d := Vector2(x - 12, y - 12).length()
			if d >= 5.2 and d <= 8.2:
				var ang := atan2(y - 12, x - 12)
				if not (ang > -2.55 and ang < -1.15):
					box(x, y, 1, 1, hi if y < 10 else c)
	# Arrowhead at top-left pointing counter-clockwise
	for i in 5:
		box(4 + i, 4 + i, 6 - i, 2, c)
	box(4, 5, 5, 2, hi)

func _speaker(on: bool, c: String, hi: String) -> void:
	box(3, 9, 4, 6, c)
	box(3, 9, 4, 1, hi)
	for i in 5:
		box(7 + i, 9 - i, 1, 6 + i * 2, c)
	box(8, 8, 3, 1, hi)
	if on:
		for r_idx in 2:
			var rad := 4.0 + r_idx * 3.5
			for deg in range(-48, 50, 8):
				var a := deg_to_rad(deg)
				var px := roundi(12.5 + cos(a) * rad)
				var py := roundi(12.0 + sin(a) * rad)
				if px < SIZE - 1 and py >= 2 and py < SIZE - 2:
					box(px, py, 2, 2, c)
	else:
		for i in 7:
			box(15 + i, 9 + i, 2, 2, "cb4740")
			box(21 - i, 9 + i, 2, 2, "cb4740")

func _lock(c: String, hi: String, lo: String) -> void:
	# Shackle arch
	for deg in range(180, 361, 10):
		var a := deg_to_rad(deg)
		var px := roundi(12.0 + cos(a) * 4.6)
		var py := roundi(9.0 + sin(a) * 5.0)
		box(px - 1, py - 1, 2, 2, c)
	box(7, 8, 2, 4, c)
	box(15, 8, 2, 4, c)
	# Body
	box(5, 11, 14, 10, c)
	box(6, 10, 12, 1, c)
	box(6, 21, 12, 1, lo)
	box(6, 12, 12, 2, hi)
	# Keyhole
	oval(12, 15, 1, 1, "fff4d7")
	box(11, 16, 2, 3, "fff4d7")

func _check(c: String, hi: String) -> void:
	for i in 5:
		box(4 + i, 12 + i, 3, 3, c)
	for i in 10:
		box(8 + i, 16 - i, 3, 3, hi if i > 6 else c)

func _close(c: String, hi: String) -> void:
	for i in 12:
		box(5 + i, 5 + i, 3, 3, hi if i < 3 else c)
		box(16 - i, 5 + i, 3, 3, hi if i < 3 else c)

func _home(c: String, hi: String) -> void:
	for i in 9:
		box(12 - i, 3 + i, i * 2, 2, hi if i < 3 else c)
	box(5, 11, 14, 10, c)
	box(10, 15, 4, 6, "fff4d7")

func _help(c: String, hi: String) -> void:
	# Rounded question mark
	box(8, 3, 8, 3, hi)
	box(6, 5, 3, 4, c)
	box(15, 5, 3, 5, c)
	box(13, 9, 4, 3, c)
	box(10, 11, 4, 4, c)
	box(10, 17, 4, 4, c)
	box(10, 17, 4, 1, hi)

func _gear(c: String, hi: String) -> void:
	for i in 8:
		var a := i * PI / 4.0
		var tx := roundi(12.0 + cos(a) * 8.2)
		var ty := roundi(12.0 + sin(a) * 8.2)
		box(tx - 1, ty - 1, 3, 3, hi if ty < 10 else c)
	oval(12, 12, 6, 6, c)
	oval(12, 11, 5, 5, hi)
	oval(12, 12, 5, 5, c)
	oval(12, 12, 2, 2, "fff4d7")

func _fold(c: String, hi: String) -> void:
	box(3, 3, 18, 8, c)
	box(5, 5, 14, 4, "fff4d7")
	box(3, 13, 18, 8, c)
	box(5, 15, 14, 4, "fff4d7")
	box(3, 3, 18, 1, hi)

func _cross(c: String, hi: String) -> void:
	box(10, 4, 4, 16, c)
	box(4, 10, 16, 4, c)
	box(10, 4, 4, 2, hi)
	box(4, 10, 16, 1, hi)

func _folded_map() -> void:
	# Three-panel folded paper trail map with road & pin
	box(2, 4, 20, 17, INK)
	box(3, 5, 6, 15, "f4e2b3")
	box(9, 6, 6, 14, "e5cf99")
	box(15, 5, 6, 15, "f4e2b3")
	# Green park & blue water patches
	box(4, 7, 4, 6, "67b863")
	box(10, 8, 4, 5, "4ca469")
	box(16, 10, 4, 8, "5bb8d4")
	# Dotted golden trail across panels
	for p: Vector2i in [Vector2i(5,15), Vector2i(8,14), Vector2i(11,13), Vector2i(14,11), Vector2i(17,9)]:
		box(p.x, p.y, 2, 2, "b56435")
	# Tiny coral pin
	oval(17, 7, 2, 2, INK)
	box(16, 6, 2, 2, "f86553")

func _compass() -> void:
	# Brass explorer compass for Regional Overview
	oval(12, 12, 10, 10, INK)
	oval(12, 12, 9, 9, "db802f")
	oval(12, 11, 8, 8, "ffcc50")
	oval(12, 12, 6, 6, "fff4d7")
	# North (coral) & South (spruce) needle
	for i in 5:
		box(12 - (1 if i < 2 else 0), 7 + i, 2 if i < 2 else 1, 1, "cb4740")
		box(11, 12 + i, 2 if i < 2 else 1, 1, "165e54")
	box(11, 11, 2, 2, INK)

func _list(c: String, hi: String) -> void:
	for row in 3:
		var y := 5 + row * 6
		box(3, y, 4, 4, "d5884d")
		box(4, y + 1, 2, 2, "fff4d7")
		box(9, y + 1, 12, 2, hi if row == 0 else c)

func _stamp_icon() -> void:
	# Perforated postage stamp with paw emblem
	box(3, 3, 18, 18, INK)
	box(4, 4, 16, 16, "fff8df")
	for i in range(4, 20, 4):
		box(i, 2, 2, 2, "fff8df")
		box(i, 20, 2, 2, "fff8df")
		box(2, i, 2, 2, "fff8df")
		box(20, i, 2, 2, "fff8df")
	box(6, 6, 12, 12, "195e54")
	box(7, 7, 10, 10, "388c75")
	# Tiny cream paw inside
	box(9, 9, 2, 2, "fff8df")
	box(13, 9, 2, 2, "fff8df")
	box(8, 11, 1, 2, "fff8df")
	box(15, 11, 1, 2, "fff8df")
	box(10, 12, 4, 3, "fff8df")

func _scarf() -> void:
	# Crisp triangular bandana with fold & white heart
	for row in 12:
		var half := 9 - maxi(0, row - 2)
		if half <= 0:
			break
		var y := 6 + row
		box(12 - half - 1, y, half * 2 + 2, 2, INK)
	for row in 11:
		var half := 9 - maxi(0, row - 2)
		if half <= 0:
			break
		var y := 6 + row
		var tone := "ff7562" if row < 2 else ("ab283e" if row > 7 else "dd3d45")
		box(12 - half, y, half * 2, 1, tone)
	# Tied corners at top
	box(3, 5, 3, 2, "ff7562")
	box(18, 5, 3, 2, "ff7562")
	# Crisp mini heart in center
	box(10, 9, 2, 2, "fff8df")
	box(12, 9, 2, 2, "fff8df")
	box(10, 11, 4, 1, "fff8df")
	box(11, 12, 2, 1, "fff8df")

func _journal_book() -> void:
	# Leather-bound travel journal with gold spine & bookmark ribbon
	box(4, 3, 16, 18, INK)
	box(5, 4, 14, 16, "a45432")
	box(5, 4, 3, 16, "6e332c")
	box(8, 4, 11, 2, "d98b4e")
	# Cream page edge on right
	box(18, 5, 2, 14, "fff4d7")
	# Gold label plaque on cover
	box(10, 7, 7, 5, "ffcc50")
	box(11, 8, 5, 3, "fff4d7")
	# Coral bookmark hanging out bottom
	box(10, 20, 3, 3, "f86553")

func _sun() -> void:
	# Radiant golden sun for Daily Walk
	for i in 8:
		var a := i * PI / 4.0
		for dist in [8, 9, 10]:
			var px := roundi(12.0 + cos(a) * dist)
			var py := roundi(12.0 + sin(a) * dist)
			if px >= 1 and px < SIZE - 1 and py >= 1 and py < SIZE - 1:
				box(px, py, 2, 2, "ffcc50" if dist < 10 else "fff19f")
	oval(12, 12, 6, 6, INK)
	oval(12, 12, 5, 5, "ffbe3b")
	oval(11, 11, 4, 4, "ffe47a")
	box(9, 9, 2, 2, "fffdf0")

func _heart() -> void:
	for y in range(4, 20):
		for x in range(3, 21):
			var nx := (x - 11.5) / 6.2
			var ny := -(y - 11.5) / 6.2
			var f := pow(nx * nx + ny * ny - 1.0, 3.0) - nx * nx * ny * ny * ny
			if f <= 0.12:
				box(x, y, 1, 1, INK)
	for y in range(5, 19):
		for x in range(4, 20):
			var nx := (x - 11.5) / 5.4
			var ny := -(y - 11.5) / 5.4
			var f := pow(nx * nx + ny * ny - 1.0, 3.0) - nx * nx * ny * ny * ny
			if f <= 0.0:
				box(x, y, 1, 1, "ac3848" if y > 13 else "f86553")
	box(7, 8, 2, 2, "fff8df")

func _share(c: String, hi: String) -> void:
	for i in 5:
		box(12 - i, 4 + i, i * 2, 2, hi if i < 2 else c)
	box(11, 6, 2, 10, c)
	box(4, 13, 2, 7, c)
	box(18, 13, 2, 7, c)
	box(4, 18, 16, 2, c)

func _music(c: String, hi: String) -> void:
	box(9, 5, 10, 3, hi)
	box(9, 6, 2, 11, c)
	box(17, 6, 2, 10, c)
	oval(7, 17, 3, 2, c)
	oval(15, 16, 3, 2, c)

func _haptics(c: String, hi: String) -> void:
	box(8, 4, 8, 16, c)
	box(10, 6, 4, 11, "fff4d7")
	box(11, 18, 2, 1, hi)
	for side: int in [-1, 1]:
		var x: int = 12 + side * 7
		box(x, 7, 1, 10, hi)
		box(x + side * 2, 9, 1, 6, c)
