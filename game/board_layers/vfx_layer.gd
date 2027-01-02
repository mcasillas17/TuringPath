@tool
class_name BoardVfxLayer
extends "res://game/illustration.gd"

## Transient board effects layer: falling petals, dig/hoop bursts, pickup
## sparks, flying ball/ring arcs, win glints, attention cues, floating
## on-board callout pills, and optional CPUParticles2D accents.
const Rules := preload("res://core/rules.gd")
const RingArt := preload("res://game/ring_art.gd")
const FieldArt := preload("res://game/field_art.gd")
const SANS_BOLD := preload("res://art/type/Nunito-Bold.ttf")

var board: PuzzleBoard = null
var redraw_count := 0
var _burst_particles: CPUParticles2D = null

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_burst_particles = CPUParticles2D.new()
	_burst_particles.emitting = false
	_burst_particles.one_shot = true
	_burst_particles.amount = 10
	_burst_particles.lifetime = 0.35
	_burst_particles.explosiveness = 0.9
	_burst_particles.spread = 180.0
	_burst_particles.initial_velocity_min = 35.0
	_burst_particles.initial_velocity_max = 95.0
	_burst_particles.gravity = Vector2(0, 160)
	_burst_particles.scale_amount_min = 2.0
	_burst_particles.scale_amount_max = 4.0
	add_child(_burst_particles)

func emit_burst_particles(at: Vector2, color: Color) -> void:
	if _burst_particles == null or board == null or not board.ambient_motion or not board.is_processing():
		return
	_burst_particles.position = at
	_burst_particles.color = color
	_burst_particles.restart()
	_burst_particles.emitting = true

func _draw() -> void:
	if board == null or board.design.is_empty() or size.x < 4 or size.y < 4 or board.riding:
		return
	redraw_count += 1
	var vf: int = board._view_floor()
	var static_view: bool = board.editing or board.peeking
	var side := Rules.side(board.design, vf)
	var bdata: Dictionary = board.design.boards[vf]
	var d := board.grid().size.x / side
	var seed := absi(bdata.start - bdata.goal)
	var dog: int = bdata.start if static_view else board.run.state.y
	var shake := board.current_shake()
	if shake != Vector2.ZERO:
		draw_set_transform(shake)

	if not static_view and board._petal_tile >= 0 and board._petal_tile in bdata.blocked:
		var style: int = bdata.blocked.find(board._petal_tile) + seed
		_draw_petals(board.cell_center(board._petal_tile), style % 4, d)

	if not static_view and dog >= 0 and board.hop_target < 0:
		var at := board.cell_center(dog)
		var mask: int = board.run.state.z
		var total := mini(bdata.balls.size(), Rules.MAX_BALLS)
		var ball_offset := seed % 3 if bdata.balls.size() == 1 and not bdata.has("errands") else 0
		var collected := ((~mask) & ((1 << total) - 1)) << ball_offset
		var incoming: int = board._picked_ball + ball_offset if board._picked_ball >= 0 else -1
		var tower: Dictionary = bdata.get("tower", {})
		var stacked := board.run.stacked()
		var flying: bool = board._ring_in_flight

		if board.immersive and board.ambient_motion and board.facing != Vector2i.ZERO and board.run.won():
			_finish_glints(at, d, board._facing_age / (LOOK_SECONDS + TURN_SECONDS))
		if board._landing_item in ["dig", "hoop"]:
			_draw_burst(at, d, board._facing_age / (LOOK_SECONDS + TURN_SECONDS), board._landing_item == "dig")
		if board._spark > 0:
			for j in 7:
				var point := at + Vector2.RIGHT.rotated(j * TAU / 7.0) * d * (0.7 - board._spark)
				var length: float = d * board._spark * 0.36
				box(centered(point, Vector2(length, 3)), PAPER)
				box(centered(point, Vector2(3, length)), RIM)
		if incoming >= 0:
			_draw_fetch(at, board.cell_center(bdata.goal), d, collected, incoming, 1.0 - board._spark / board.PICKUP_SECONDS)
		elif flying:
			var t: float = 1.0 - board._spark / board.PICKUP_SECONDS
			var peg := board.cell_center(tower.peg)
			var lift := 4.0 * t * (1.0 - t)
			var pos := (at - Vector2.DOWN * d * 0.51).lerp(peg, smoothstep(0.0, 0.75, t))
			pos.y += d * ((0.20 - 0.165 * (stacked - 1)) * t - 0.58 * lift)
			draw_texture_rect(RingArt.ring(stacked - 1), centered(pos, Vector2.ONE * d * 0.93), false)

	if not static_view and board.attention_time > 0 and not board.busy() and not board.frozen:
		var missed := board.cell_center(board.attention_tile)
		if board.attention_tile == dog:
			var length := minf(6.5, d * 0.08)
			var width := maxf(1, roundf(d * 0.025))
			var lift := 0.018 * sin(PI * board.attention_time / 0.46) if board.ambient_motion else 0.0
			for i in 3:
				var v := Vector2.UP.rotated(0.24 + i * 0.65)
				var p := missed + Vector2(0.26, -0.22) * d + v * (0.135 + lift) * d
				draw_line((p - v * (length * 0.5 + 1)).round(), (p + v * (length * 0.5 + 1)).round(), INK, width + 2)
				draw_line((p - v * length * 0.5).round(), (p + v * length * 0.5).round(), PAPER, width)
		else:
			var unit := maxf(1, roundf(d / 34))
			var bar := centered(missed.round(), Vector2(8, 2) * unit)
			box(bar.grow(unit), INK)
			box(bar, Color("ffac91"))

	if board._callout_time > 0 and not board._callout_text.is_empty() and board.immersive:
		_draw_callout(board._callout_tile, board._callout_text, 1.0 - board._callout_time / 1.05, d)
	if shake != Vector2.ZERO:
		draw_set_transform(Vector2.ZERO)

func _draw_callout(tile: int, text: String, t: float, d: float) -> void:
	var pos := board.cell_center(tile) - Vector2(0, d * 0.56 + 24.0 * smoothstep(0.0, 0.85, t))
	var alpha := smoothstep(0.0, 0.12, t) * (1.0 - smoothstep(0.70, 1.0, t))
	var pts := clampi(roundi(d * 0.28), 14, 20)
	var text_w := SANS_BOLD.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, pts).x
	var pill_w := text_w + 18.0
	var pill_h := pts + 10.0
	pos.x = clampf(pos.x, pill_w * 0.5 + 6.0, size.x - pill_w * 0.5 - 6.0)
	pos.y = clampf(pos.y, pill_h * 0.5 + 4.0, size.y - pill_h * 0.5 - 4.0)
	var rect := centered(pos.round(), Vector2(pill_w, pill_h))
	box(rect.grow(2), Color(0.16, 0.13, 0.20, alpha * 0.88))
	box(rect, Color(0.06, 0.24, 0.23, alpha * 0.95))
	var baseline := Vector2(rect.position.x, pos.y + (SANS_BOLD.get_ascent(pts) - SANS_BOLD.get_descent(pts)) * 0.5).round()
	draw_string(SANS_BOLD, baseline, text, HORIZONTAL_ALIGNMENT_CENTER, pill_w, pts, Color(1.0, 0.96, 0.78, alpha))

func _finish_glints(at: Vector2, d: float, t: float) -> void:
	for i in 9:
		var u := clampf((t - (i % 3) * 0.07) * 1.18, 0, 1)
		var v := Vector2.UP.rotated(i * TAU / 9.0 + 0.2)
		var point := (at + v * d * lerpf(0.27, 0.75, 1.0 - pow(1 - u, 2)) - Vector2(0, 0.11 * d * u)).round()
		var radius := roundf(d * 0.061 * sin(u * PI))
		if radius < 1:
			continue
		var color := [PAPER, Color("ffd052"), Color("8dffe3")][i % 3] as Color
		var width := maxf(1, roundf(radius * 0.62))
		box(centered(point, Vector2(width, radius * 2.6)), color)
		box(centered(point, Vector2(radius * 2, width)), color)
		box(centered(point, Vector2.ONE * width), PAPER)

func _draw_petals(center: Vector2, style: int, d: float) -> void:
	var age: int = board._scenery_tick - board._petal_start
	var colors: Array = GardenArt.FLOWERS[style]
	var unit := maxf(1.0, roundf(d / 41.0))
	for i in 2:
		var t := (age - i * 6) / 20.0
		if t < 0.0 or t >= 1.0:
			continue
		var flutter := sin(t * TAU * 1.5 + i * PI)
		var x := 0.01 - i * 0.11 + 0.37 * (1.0 - pow(1.0 - t, 3)) + 0.053 * flutter
		var y := -0.235 + 0.58 * t * t - 0.095 * sin(t * PI) + i * 0.05
		var p := (center + Vector2(x, y) * d).round()
		var fade := smoothstep(0.0, 0.1, t) * (1.0 - smoothstep(0.77, 1.0, t))
		var wide := absf(flutter) > 0.45
		var span := Vector2(4, 2) if wide else Vector2(2, 3)
		var edge := Vector2(signf(flutter), -1) * unit
		box(centered(p + Vector2.DOWN * unit, span * unit), Color(colors[0], fade))
		box(centered(p, span * unit), Color(colors[1], fade))
		box(centered(p + edge, Vector2(2, 2) * unit), Color(colors[2], fade))

func _draw_fetch(at: Vector2, goal: Vector2, d: float, collected: int, style: int, t: float) -> void:
	var toys := FetchArt.toys_in(collected)
	var slot := FetchArt.seat(toys.find(style), toys.size())
	var end := goal + (Vector2(slot) - Vector2(20, 20)) * (d * FetchArt.BASKET_SCALE / 41.0)
	var side := signf(goal.x - at.x) if goal.x != at.x else (1.0 if at.x < size.x * 0.5 else -1.0)
	var start := at + Vector2(side * 0.28, 0.16) * d
	var rise := minf(d * 0.95, d * 0.57 + start.distance_to(end) * 0.10)
	var apex := maxf(d * 0.27, minf(start.y, end.y) - rise)
	var launch := -sqrt(start.y - apex)
	var drop := sqrt(end.y - apex)
	var vertical := goal.x == at.x
	for i in range(3, -1, -1):
		var u := t - i * 0.054
		if u < 0.0:
			continue
		var p := start.lerp(end, u)
		p.y = apex + pow(lerpf(launch, drop, u), 2)
		if vertical:
			p.x += side * d * 0.22 * 4.0 * u * (1.0 - u)
		if i > 0:
			var pixel := d * (0.085 - i * 0.016) * (1.0 - smoothstep(0.72, 1.0, t))
			box(centered(p.round(), Vector2.ONE * pixel), PAPER if i == 1 else RIM)
		else:
			var diameter := lerpf(0.48, 0.24, smoothstep(0.1, 1.0, u)) * d
			var names: Array = board.design.boards[board.floor_id].get("errands", [])
			var sprite := FetchArt.ball(style, 0) if names.is_empty() else ErrandArt.icon(names[style])
			draw_texture_rect(sprite, centered(p.round(), Vector2.ONE * diameter), false)

func _draw_burst(at: Vector2, d: float, t: float, dirt: bool) -> void:
	var colors := ["a45b36", "d28246", "814130"] if dirt else ["ff365a", "ffca33", "39cfdd"]
	for i in 14:
		var u := clampf((t - 0.025 * (i % 6)) * 1.18, 0, 1)
		var side := -1 if i % 2 == 0 else 1
		var dx := side * (0.12 + u * (0.42 + 0.09 * (i % 4)))
		var dy := (0.32 if dirt else 0.11) + u * 0.19 - 4 * u * (1 - u) * (0.38 + 0.13 * (i % 5))
		var p := (at + Vector2(dx, dy) * d).round()
		var radius := roundf(d * (0.029 + 0.013 * (i % 3)) * sin(PI * pow(u, 0.7)))
		if radius <= 0:
			continue
		var span := Vector2(1.8, 1.4) * radius
		if dirt:
			box(centered(p + Vector2.DOWN * radius * 0.3, span * 1.35), Color("512d34"))
		else:
			span = Vector2(1.0 + absf(sin(u * TAU + i)) * 1.5, 1) * radius
		box(centered(p, span), Color(colors[i % 3]))
	if dirt:
		var toward := -1.0 if at.x > size.x * 0.5 else 1.0
		var drift := Vector2(toward * (0.22 + 0.37 * t), 0.09 - 0.58 * sin(t * PI))
		var diameter := d * 0.55 * (1.0 - smoothstep(0.65, 1.0, t))
		draw_texture_rect(FieldArt.TrailArt.icon("bone"), centered(at + drift * d, Vector2.ONE * diameter), false)
