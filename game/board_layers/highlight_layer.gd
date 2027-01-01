@tool
class_name BoardHighlightLayer
extends "res://game/illustration.gd"

## Foreground overlay drawing snow/ice-aware landing corners, mud/tunnel chain
## previews, desktop keyboard selection cursor, and Board 2 Peek border.
const Rules := preload("res://core/rules.gd")
const Items := preload("res://core/items.gd")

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
	var vf: int = board._view_floor()
	var static_view: bool = board.editing or board.peeking
	var side := Rules.side(board.design, vf)
	var bdata: Dictionary = board.design.boards[vf]
	var g := board.grid()
	var d := g.size.x / side
	var edge := clampf(roundf(g.size.x * 0.024), 5, 16)
	if board.immersive:
		edge = clampf(roundf(g.size.x * 0.016), 3, 12)
	var line := maxf(1.0, floorf(d / 46.0))
	var shake := board.current_shake()
	if shake != Vector2.ZERO:
		draw_set_transform(shake)

	if not static_view:
		var snow: bool = board.design.place == "snow"
		var items: Dictionary = board.run.items
		var legal := board.highlights()
		for tile: int in legal:
			var t_icy: bool = snow or items.get(tile, "") in ["ice1", "ice2", "ice3", "hole"]
			_landing_corners(board.cell_center(tile), d, Color("6c3413") if t_icy else Color("073d57"), Color("fffef0") if t_icy else Color("f1ffff"))
		if not legal.is_empty() and board.active_power != "bark":
			_draw_chain_previews(bdata, items, board.current_traffic_plans(), legal, side, d)
		if board.keyboard_cursor >= 0 and board.keyboard_cursor in legal and not board.busy() and not board.frozen:
			var kr := centered(board.cell_center(board.keyboard_cursor), Vector2.ONE * (d - line * 2.0))
			draw_rect(kr, INK, false, maxf(3.0, line * 3.0))
			draw_rect(kr.grow(-1.0), Color("ffe473"), false, maxf(2.0, line * 2.0))
	if board.peeking:
		draw_rect(g.grow(edge * 0.35), Color("ffcc50"), false, maxf(2.0, edge * 0.35))
	if shake != Vector2.ZERO:
		draw_set_transform(Vector2.ZERO)

func _landing_corners(at: Vector2, d: float, dark: Color, light: Color) -> void:
	var u := maxf(1, roundf(d / 45.0))
	var arm := maxf(6, roundf(d * 0.14))
	for x in [-1, 1]:
		for y in [-1, 1]:
			var p := (at + Vector2(x, y) * (d * 0.5 - u * 3.5)).round()
			for axis: Vector2 in [Vector2(-x, 0), Vector2(0, -y)]:
				var bar := centered(p + axis * (arm - u) * 0.5, Vector2.ONE * u + axis.abs() * (arm - u))
				box(bar.grow(1), light)
				box(bar, dark)

func _draw_chain_previews(bdata: Dictionary, items: Dictionary, plans: Dictionary, legal: Array[int], side: int, d: float) -> void:
	var dot_r := clampf(d * 0.055, 2.0, 4.0)
	for tile: int in legal:
		var kind: String = items.get(tile, "")
		if not kind.begins_with("mud_") and kind not in Items.TUNNELS:
			continue
		var path := []
		var dest := Items.slide(bdata, items, plans, tile, side, path)
		if dest < 0 or dest == tile:
			continue
		var a := board.cell_center(tile)
		var b := board.cell_center(dest)
		var mid := (a + b) * 0.5 + Vector2(0, -d * (0.34 if kind in Items.TUNNELS else 0.14))
		var steps := maxi(5, floori(a.distance_to(b) / maxf(9.0, d * 0.18)))
		for s in range(1, steps):
			var u := float(s) / steps
			var p := a.lerp(mid, u).lerp(mid.lerp(b, u), u).round()
			draw_circle(p, dot_r + 1.2, Color("241830c0"))
			draw_circle(p, dot_r, Color("ffe570"))
		draw_arc(b.round(), d * 0.24, 0, TAU, 24, Color("241830c8"), maxf(3.0, d * 0.065))
		draw_arc(b.round(), d * 0.24, 0, TAU, 24, Color("fff08c"), maxf(1.5, d * 0.036))
