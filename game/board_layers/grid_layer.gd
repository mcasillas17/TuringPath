@tool
class_name BoardGridLayer
extends "res://game/illustration.gd"

## Static board layer: non-immersive backdrop, sculpted diorama slab frame,
## GL-batched Pass 1 checkerboard tiles, biome seams, icy batch, snow/ice
## high-contrast highlights, colored reserved stripes, and Nunito coordinates.
## Skips redraws during idle plant sway and actor animation ticks.
const Places := preload("res://game/places.gd")
const Rules := preload("res://core/rules.gd")
const FieldArt := preload("res://game/field_art.gd")
const SANS_BOLD := preload("res://art/type/Nunito-Bold.ttf")

var board: PuzzleBoard = null
var redraw_count := 0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _draw() -> void:
	if board == null or board.design.is_empty() or size.x < 4 or size.y < 4 or board.riding:
		return
	redraw_count += 1
	outfit = board.outfit
	var park: bool = board.design.place != "home"
	var snow: bool = board.design.place == "snow"
	var vf: int = board._view_floor()
	var static_view: bool = board.editing or board.peeking
	var side := Rules.side(board.design, vf)
	var bdata: Dictionary = board.design.boards[vf]
	var items: Dictionary = bdata.get("items", {}) if static_view else board.run.items
	var plans := board.current_traffic_plans()
	var reserved: Dictionary = board._cached_reserved
	var seed := absi(bdata.start - bdata.goal)
	if not board.immersive:
		if park:
			Places.backdrop(self, Rect2(Vector2.ZERO, size), board.design.place)
		else:
			landscape(vf)
	var g := board.grid()
	var d := g.size.x / side
	var edge := clampf(roundf(g.size.x * 0.024), 5, 16)
	if board.immersive:
		edge = clampf(roundf(g.size.x * 0.016), 3, 12)
	var legal_set := {}
	if not static_view:
		for t_id: int in board.highlights():
			legal_set[t_id] = true
	var dog: int = bdata.start if static_view else board.run.state.y
	var line := maxf(1.0, floorf(d / 46.0))
	var colors: Array = board.SURFACES.get(board.design.place, board.SURFACES.park)
	var shake := board.current_shake()
	if shake != Vector2.ZERO:
		draw_set_transform(shake)
	var tile_count := side * side
	var cell_size := Vector2.ONE * d
	var half_line := line * 0.5
	# Pass 1: Sculpted frame & GL-batched tile surfaces (untextured fills, icy batch, bevels/borders).
	_draw_frame(g, edge, colors)
	var icy_tiles: Array[int] = []
	for tile in tile_count:
		var c := g.position + Vector2((tile % side) + 0.5, floori(float(tile) / side) + 0.5) * d
		var r := centered(c, cell_size).grow(-half_line)
		var kind: String = items.get(tile, "")
		if kind in ["ice1", "ice2", "ice3", "hole"]:
			icy_tiles.append(tile)
			continue
		var alt := (tile % side + floori(float(tile) / side)) % 2 == 1
		var swapping: bool = board.editing and tile == board.swap_from
		var is_legal := legal_set.has(tile)
		var fill: Color = (Color("#ffe066") if snow else Color("#89e6f4")) if (is_legal or swapping) else colors[int(alt)]
		box(r, fill)
		if kind.is_empty() and not reserved.has(tile) and not is_legal and not swapping:
			_draw_ground_detail(r, tile + seed, board.design.place)
	if not icy_tiles.is_empty():
		for tile: int in icy_tiles:
			var c := g.position + Vector2((tile % side) + 0.5, floori(float(tile) / side) + 0.5) * d
			var r := centered(c, cell_size).grow(-half_line)
			draw_texture_rect(FieldArt.icon(items[tile]), r, false)
	for tile in tile_count:
		var c := g.position + Vector2((tile % side) + 0.5, floori(float(tile) / side) + 0.5) * d
		var r := centered(c, cell_size).grow(-half_line)
		var swapping: bool = board.editing and tile == board.swap_from
		var is_legal := legal_set.has(tile)
		var icy: bool = items.get(tile, "") in ["ice1", "ice2", "ice3", "hole"]
		var gold_hl: bool = snow or icy
		if (is_legal or swapping) and icy:
			box(r, Color("ffda5268"))
		if board.immersive and tile == dog and board._land_bounce > 0 and board.ambient_motion:
			var press := sin((board._land_bounce / 0.18) * PI)
			box(Rect2(r.position, Vector2(r.size.x, line * 2.5)), Color(0.12, 0.08, 0.14, 0.24 * press))
			box(r.grow(-line), Color(0.10, 0.07, 0.14, 0.09 * press))
		box(Rect2(r.position, Vector2(r.size.x, line * 1.5)), Color("#ffffff57"))
		box(Rect2(r.position + Vector2.DOWN * (r.size.y - line * 1.5), Vector2(r.size.x, line * 1.5)), Color("#65422125"))
		if is_legal or swapping or (board.selected and dog == tile and not board.immersive) or (board.editing and tile == board._hover):
			var border := Color("#e47535") if board.editing and not swapping else (Color("#7c3b15") if gold_hl else Color("#124c64"))
			var inner_border := Color("#fffdf0") if gold_hl else Color("#e0ffff")
			draw_rect(r.grow(-line), border, false, 2 * line)
			draw_rect(r.grow(-line * 2.5), inner_border, false, line)
		if reserved.has(tile):
			var stripe_col: Color = reserved[tile]
			var fill_stripe := Color(stripe_col.r, stripe_col.g, stripe_col.b, 0.55)
			for i in range(-3, 4):
				var a := Vector2(maxf(0, i), maxf(0, -i)) / 4.0
				var b := Vector2(minf(4, 4 + i), minf(4, 4 - i)) / 4.0
				draw_line(r.position + a * r.size, r.position + b * r.size, fill_stripe, d * 0.070)
			draw_rect(r.grow(-line), stripe_col, false, 2 * line)
	if board.editing:
		var pts := clampi(roundi(d * 0.17), 10, 16)
		for i in side:
			_coordinate(SANS_BOLD, board.cell_center(i) - Vector2(0, d * 0.5 + edge + 5), String.chr(65 + i), pts)
			_coordinate(SANS_BOLD, board.cell_center(i * side) - Vector2(d * 0.5 + edge + 5, 0), str(i + 1), pts)
	if shake != Vector2.ZERO:
		draw_set_transform(Vector2.ZERO)
	var _unused := plans

func _draw_frame(g: Rect2, edge: float, colors: Array) -> void:
	var px := maxf(1, roundf(edge * 0.24))
	var slab := Rect2(g.position, g.size + Vector2(0, edge * 0.55))
	box(Rect2(slab.position + Vector2(0, 4 * px), slab.size).grow(edge + 4 * px), Color("150f242c"))
	box(Rect2(slab.position + Vector2(0, 2 * px), slab.size).grow(edge + 2 * px), Color("1b142958"))
	box(slab.grow(edge + 2 * px), INK)
	box(slab.grow(edge), colors[3].darkened(0.28))
	box(g.grow(edge), colors[3])
	box(Rect2(g.position - Vector2(edge, edge), Vector2(g.size.x + edge * 2, maxf(2, edge * 0.26))), colors[3].lightened(0.28))
	box(g.grow(edge * 0.70), RIM)
	box(g.grow(edge * 0.44), PAPER)
	box(g.grow(px * 1.5), colors[2])
	for x in [-1, 1]:
		for y in [-1, 1]:
			var corner := (g.get_center() + Vector2(x, y) * (g.size.x + edge) * 0.5).round()
			box(centered(corner, Vector2.ONE * (edge + px)), INK)
			box(centered(corner, Vector2.ONE * (edge - px)), RIM)
			box(centered(corner - Vector2.ONE * px, Vector2.ONE * px * 1.2), PAPER)

func _draw_ground_detail(r: Rect2, pattern: int, place: String) -> void:
	var unit := maxf(1, roundf(r.size.x / 38.0))
	if place == "home":
		box(Rect2(r.position.x + unit, r.position.y + r.size.y * 0.48, r.size.x - unit * 2, unit), Color("8d4b261c"))
	elif place in ["san_angel", "coyoacan", "museo", "redmond", "seattle"]:
		var seam_x := r.position.x + r.size.x * (0.35 if pattern % 2 == 0 else 0.65)
		box(Rect2(seam_x, r.position.y + unit * 2, unit, r.size.y * 0.42), Color("54393b1a"))
	if pattern % 5 in [0, 1]:
		return
	var p := (r.position + r.size * Vector2(0.14 if pattern % 3 == 1 else 0.72, 0.72 if pattern % 4 == 0 else 0.16)).round()
	var light := Color("fffde961")
	match place:
		"home", "san_angel", "coyoacan", "museo", "seattle", "redmond":
			box(Rect2(p, Vector2(5, 1) * unit), light)
			box(Rect2(p + Vector2(-2, 2) * unit, Vector2(3, 1) * unit), Color("823e371e"))
		"alki", "snow":
			box(Rect2(p, Vector2.ONE * 2 * unit), light)
			box(Rect2(p + Vector2(4, 1) * unit, Vector2(2, 1) * unit), light)
			box(Rect2(p + Vector2(3, 3) * unit, Vector2.ONE * unit), Color("573b4e25"))
		_:
			for i in 3:
				box(Rect2(p + Vector2(i * 2, absi(i - 1)) * unit, Vector2(1, 2) * unit), Color("23634138"))
			box(Rect2(p + Vector2(2, 2) * unit, Vector2(3, 1) * unit), light)

func _coordinate(font: Font, point: Vector2, title: String, pts: int) -> void:
	var origin := point + Vector2(-11, pts * 0.33)
	draw_string_outline(font, origin, title, HORIZONTAL_ALIGNMENT_CENTER, 22, pts, 4, INK)
	draw_string(font, origin, title, HORIZONTAL_ALIGNMENT_CENTER, 22, pts, PAPER)
