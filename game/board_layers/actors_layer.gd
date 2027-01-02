@tool
class_name BoardActorsLayer
extends "res://game/illustration.gd"

## Pass 2 gameplay actors layer: shared-atlas features, obstacles, goals,
## plate circuits, traffic links, moving traffic/sheep, dust puffs, Turing's
## ground halo, squash/stretch landing bounce, and directional hops.
const Rules := preload("res://core/rules.gd")
const Items := preload("res://core/items.gd")
const RingArt := preload("res://game/ring_art.gd")
const FieldArt := preload("res://game/field_art.gd")

var board: PuzzleBoard = null
var redraw_count := 0

# A single actor wears this material. Keep it off the layer itself so the
# shader cannot recolor obstacles, the dog's coat or the landing halo.
var _cloth: Sprite2D
var _cloth_theme := ""
var _pose_transform := Transform2D.IDENTITY

func draw_cloth(sheet: Texture2D, src: Rect2, target: Rect2) -> void:
	if _cloth == null or outfit==Bandana.RACING:
		super.draw_cloth(sheet, src, target)
		return
	if not Bandana.PRINTS.has(outfit):
		return
	var mask := Bandana.cloth_mask(sheet, src)
	if mask.is_empty():
		return
	if _cloth_theme != outfit:
		_cloth.material = Bandana.create_shader_material(outfit)
		_cloth_theme = outfit
	var mat := _cloth.material as ShaderMaterial
	mat.set_shader_parameter("cloth_center_uv", mask.center_uv)
	mat.set_shader_parameter("motif_scale", mask.motif_scale)
	var factor := target.size / src.size
	var corner := target.position + (Vector2(mask.window.position) - src.position) * factor
	_cloth.texture = mask.texture
	_cloth.transform = _pose_transform * Transform2D(0, factor, 0, corner)
	_cloth.show()

func _ready() -> void:
	if DisplayServer.get_name() != "headless":
		_cloth = Sprite2D.new()
		_cloth.centered = false
		_cloth.name = "Bandana"
		_cloth.hide()
		add_child(_cloth)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _draw() -> void:
	if _cloth:
		_cloth.hide()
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
	var actor_color: Dictionary = board._cached_actor_colors
	var open := Items.gate_open(bdata, items)
	var plate: Variant = bdata.get("items", {}).find_key("plate")
	if not static_view and plate != null and board._facing_age < 0.10:
		if board._motion.has(plate):
			open = false
		elif plate in board._motion.values():
			open = true
	var finish := "flag" if park else "exit"
	if vf + 1 < board.design.boards.size():
		finish = "sign" if park else "lift"
	elif not bdata.balls.is_empty() and not bdata.has("race"):
		finish = "basket"
	var seed := absi(bdata.start - bdata.goal)
	var ball_offset := seed % 3 if bdata.balls.size() == 1 and not bdata.has("errands") else 0
	var g := board.grid()
	var d := g.size.x / side
	var legal_set := {}
	if not static_view:
		for t_id: int in board.highlights():
			legal_set[t_id] = true
	var dog: int = bdata.start if static_view else board.run.state.y
	var mask: int = -1 if static_view else board.run.state.z
	var total := mini(bdata.balls.size(), Rules.MAX_BALLS)
	var collected := ((~mask) & ((1 << total) - 1)) << ball_offset
	var incoming := -1 if static_view else (board._picked_ball + ball_offset if board._picked_ball >= 0 else -1)
	var tower: Dictionary = bdata.get("tower", {})
	var stacked := 0 if static_view else board.run.stacked()
	var flying := false if static_view else board._ring_in_flight
	var shake := board.current_shake()
	_pose_transform = Transform2D(0, shake)
	if shake != Vector2.ZERO:
		draw_set_transform(shake)
	var tile_count := side * side
	var blocked_set := {}
	for bi in bdata.blocked.size():
		blocked_set[bdata.blocked[bi]] = bi
	var finish_tick := 0 if static_view else board._scenery_tick

	for tile in tile_count:
		var c := g.position + Vector2((tile % side) + 0.5, floori(float(tile) / side) + 0.5) * d
		var kind: String = items.get(tile, "")
		var icy := kind in ["ice1", "ice2", "ice3", "hole"]
		if tile == plate:
			_draw_feature("plate_on" if open else "plate", c + Vector2.DOWN * d * 0.11 if open else c, d)
		if kind == "gate" and (open or (not static_view and tile == dog)):
			kind = "gate_open"
		if not kind.is_empty() and kind != "plate" and not icy and (static_view or not board._motion.has(tile)):
			if kind == "rock":
				_draw_obstacle(kind, c, d, (tile + seed) % 3, board.ambient_phase(tile))
			elif tile == plate:
				_draw_feature(kind, c - Vector2.DOWN * d * 0.13, d * 0.84)
			else:
				var heading := Vector2i.ZERO
				if plans.has(tile) and not static_view:
					heading = (board.cell_coords(plans[tile][0]) - board.cell_coords(tile)).sign()
				elif kind.begins_with("roam_") and not static_view:
					heading = Items.roam_heading(bdata, items, tile, dog, side, board.run.state.z)
				_draw_feature(kind, c, d, heading, board.ambient_phase(tile))
				if plans.size() > 1 and actor_color.has(tile):
					var pip := c + Vector2(d * 0.30, -d * 0.30)
					draw_circle(pip, maxf(3.0, d * 0.085), INK)
					draw_circle(pip, maxf(2.0, d * 0.06), actor_color[tile])
		if tile == dog and board.hop_target < 0:
			continue
		var ball_idx: int = bdata.balls.find(tile)
		var piece: Variant = tower.find_key(tile)
		var rank := Rules.RINGS.find(piece)
		if tile == bdata.goal:
			if finish == "basket":
				var seated := collected & ~(1 << incoming) if incoming >= 0 else collected
				shadow(c + Vector2.DOWN * d * 0.36, d * 0.35, 0.21)
				FetchArt.draw_basket(self, centered(c, Vector2.ONE * d * FetchArt.BASKET_SCALE), seated, total, finish_tick, bdata.get("errands", []))
			elif finish == "sign":
				shadow(c + Vector2.DOWN * d * 0.37, d * 0.29, 0.18)
				var sign_texture := FieldArt.icon("sign", floori(finish_tick / 5.0) % 2)
				draw_texture_rect(sign_texture, centered(c, Vector2.ONE * d * 0.91), false)
			else:
				item(finish, c, d, 0, finish_tick)
		elif blocked_set.has(tile):
			var style: int = blocked_set[tile] + seed
			if snow:
				_draw_obstacle("fir", c, d, style % 3, board.ambient_phase(tile))
			elif board.design.place in ["orchard", "alki", "ajusco", "marquesa", "bainbridge", "orcas"]:
				shadow(c + Vector2.DOWN * d * 0.37, d * 0.32, 0.18)
				var prop := FieldArt.TrailArt.landmark(board.design.place, style % 3, board.wind_pose(tile))
				draw_texture_rect(prop, centered(c, Vector2.ONE * d * 0.9), false)
			else:
				var potted: bool = board.design.place in GardenArt.POTTED
				var location: String = board.design.get("scenery", board.design.place)
				item("block" if potted else "bush", c, d, GardenArt.style_for(location, style % 4), board.wind_pose(tile))
		elif piece == "peg":
			shadow(c + Vector2.DOWN * d * 0.39, d * 0.40)
			draw_texture_rect(RingArt.tower(stacked - int(flying)), centered(c, Vector2.ONE * d * 0.91), false)
		elif rank >= stacked:
			_draw_ring(c, d, rank)
		elif ball_idx >= 0 and mask & (1 << ball_idx):
			if bdata.has("errands"):
				var active: bool = static_view or not bdata.has("race") or Rules.race_target(bdata.race, mask, ball_idx)
				draw_texture_rect(ErrandArt.icon(bdata.errands[ball_idx]), centered(c, Vector2.ONE * d * 0.74), false, Color.WHITE if active else Color(1,1,1,0.53))
			else:
				item("ball", c, d, (ball_idx + ball_offset) % Rules.MAX_BALLS, board.ambient_phase(tile))
		elif legal_set.has(tile) and kind.is_empty():
			paw(c, d * 0.41, Color("#6c3413") if (snow or icy) else Color("#15536c"))

	if plate != null:
		_draw_plate_circuits(plate, items, open, d)
	if not static_view and not plans.is_empty():
		_draw_traffic_links(plans, d)

	if not static_view:
		for dest: int in board._motion:
			if board.hop_target < 0:
				var progress := smoothstep(0, 0.21, board._facing_age)
				var c := board.cell_center(board._motion[dest]).lerp(board.cell_center(dest), progress)
				var kind: String = items[dest]
				var raised := lerpf(float(board._motion[dest] == plate), float(dest == plate), progress)
				var heading := (board.cell_coords(dest) - board.cell_coords(board._motion[dest])).sign()
				if progress >= 1.0 and plans.has(dest):
					heading = (board.cell_coords(plans[dest][0]) - board.cell_coords(dest)).sign()
				if kind.begins_with("dog_"):
					c.y -= d * 0.09 * sin(PI * progress)
				_draw_feature("sheep" if kind == "penned" and board._facing_age < 0.2 else kind, c - Vector2.DOWN * d * 0.13 * raised, d * (1.0 - 0.16 * raised), heading)

	if not static_view and board._dust_time > 0 and board.immersive and board.ambient_motion:
		_draw_dust(board._dust_pos, d, 1.0 - board._dust_time / 0.24)

	if dog >= 0:
		var at := board.cell_center(dog)
		if not static_view and board.hop_target >= 0:
			if board._bark:
				sitting(at, d, 0)
				var fraction: float = board.elapsed / board.HOP_SECONDS
				var aim := at.lerp(board.cell_center(board.hop_target), smoothstep(0, 0.8, fraction))
				for i in 3:
					var radius := d * (fraction + 0.08 * i)
					draw_arc(aim, radius, 0, TAU, 36, Color(1, 0.95, 0.64, 1 - fraction), maxf(2, d * 0.05))
			elif board._tunnel_exit >= 0 and board.elapsed >= board.HOP_SECONDS + board.SLIDE_SECONDS * board._slide.size():
				var entrance: int = board.hop_target if board._slide.is_empty() else board._slide.back()
				var phase: float = (board.elapsed - board.HOP_SECONDS - board.SLIDE_SECONDS * board._slide.size()) / board.TUNNEL_SECONDS
				var pos := board.cell_center(entrance if phase < 0.5 else board._tunnel_exit)
				var amount := smoothstep(0.0, 0.48, absf(phase - 0.5))
				var heading := board.cell_coords(board._tunnel_exit) - board.cell_coords(entrance)
				if amount > 0.04:
					on_ground(pos + Vector2.DOWN * d * 0.13 * (1.0 - amount), d * amount, heading, 0)
				for j in 6:
					var p := pos + Vector2.RIGHT.rotated(TAU * j / 6.0) * d * (0.3 + amount * 0.16)
					box(centered(p, Vector2.ONE * d * 0.06), PAPER)
			elif board.elapsed >= board.HOP_SECONDS and not board._slide.is_empty():
				var t: float = (board.elapsed - board.HOP_SECONDS) / board.SLIDE_SECONDS
				var i := mini(floori(t), board._slide.size() - 1)
				var from: int = board.hop_target if i == 0 else board._slide[i - 1]
				var to: int = board._slide[i]
				var point := board.cell_center(from).lerp(board.cell_center(to), t - i)
				on_ground(point, d, board.cell_coords(to) - board.cell_coords(from), 0)
			else:
				board_hop(at, board.cell_center(board.hop_target), d, board.elapsed / board.HOP_SECONDS, not board._using_power)
		else:
			if board.immersive and not board.busy() and not board.frozen:
				draw_set_transform((at + Vector2(0, d * 0.376)).round() + shake, 0, Vector2(1, 0.24))
				if board.selected:
					draw_circle(Vector2.ZERO, roundf(d * 0.44), Color("7c3b15") if snow else Color("115268"))
					draw_circle(Vector2.ZERO, roundf(d * 0.40), Color("ffe066") if snow else Color("93faff"))
				else:
					var pulse := 1.0 + (0.05 * sin(board._scenery_time * 3.2) if board.ambient_motion else 0.0)
					draw_circle(Vector2.ZERO, roundf(d * 0.41 * pulse), Color(1.0, 0.95, 0.72, 0.42))
					draw_circle(Vector2.ZERO, roundf(d * 0.36 * pulse), Color(1.0, 0.98, 0.86, 0.52))
				draw_set_transform(shake)
			var listening: bool = not static_view and board.attention_time > 0 and board.attention_tile == dog and board.ambient_motion
			var bounce_y := 0.0
			if not static_view and board.immersive and board._land_bounce > 0 and board.ambient_motion:
				var bt: float = board._land_bounce / 0.18
				bounce_y = sin(bt * PI) * d * 0.045
			if bounce_y > 0.5:
				var pivot := (at + Vector2(0, d * 0.445)).round()
				var s := sin((board._land_bounce / 0.18) * PI)
				_pose_transform = Transform2D(0, Vector2(1.0 + 0.07 * s, 1.0 - 0.08 * s), 0, pivot + shake)
				draw_set_transform_matrix(_pose_transform)
				on_ground(Vector2(0, -d * 0.445), d, board.facing, board._facing_age, 3 if listening else board.idle_frame)
				draw_set_transform(shake)
			else:
				on_ground(at, d, Vector2i.ZERO if static_view else board.facing, 0.0 if static_view else board._facing_age, 3 if listening else (0 if static_view else board.idle_frame))

	if shake != Vector2.ZERO:
		draw_set_transform(Vector2.ZERO)

func _draw_plate_circuits(plate_tile: int, items: Dictionary, open: bool, d: float) -> void:
	var origin := board.cell_center(plate_tile)
	var wire_color := Color("7af27e") if open else Color("ffb946")
	var rim_color := Color("164b3b") if open else Color("5c3222")
	var dot_r := clampf(d * 0.055, 2.0, 4.0)
	for tile: int in items:
		if items[tile] not in ["gate", "gate_open"]:
			continue
		var target := board.cell_center(tile)
		var elbow := Vector2(target.x, origin.y)
		var pts := [origin, elbow, target]
		for seg in 2:
			var a: Vector2 = pts[seg]
			var b: Vector2 = pts[seg + 1]
			var dist := a.distance_to(b)
			if dist < 4.0:
				continue
			var steps := maxi(2, floori(dist / maxf(8.0, d * 0.20)))
			for s in range(1, steps):
				var p := a.lerp(b, float(s) / steps).round()
				draw_circle(p, dot_r + 1.0, Color(rim_color, 0.72))
				draw_circle(p, dot_r, Color(wire_color, 0.90))
		var badge := target + Vector2(d * 0.30, -d * 0.30)
		draw_circle(badge, dot_r + 2.0, rim_color)
		draw_circle(badge, dot_r + 0.5, wire_color)
	var p_badge := origin + Vector2(d * 0.30, -d * 0.30)
	draw_circle(p_badge, dot_r + 2.0, rim_color)
	draw_circle(p_badge, dot_r + 0.5, wire_color)

func _draw_traffic_links(plans: Dictionary, d: float) -> void:
	var dot_r := clampf(d * 0.048, 1.8, 3.5)
	for actor_tile: int in plans:
		var dest_tile: int = plans[actor_tile][0]
		var a := board.cell_center(actor_tile)
		var b := board.cell_center(dest_tile)
		var dir := (b - a).normalized()
		var start := a + dir * d * 0.32
		var finish := b - dir * d * 0.32
		var dist := start.distance_to(finish)
		if dist < 4.0:
			continue
		var steps := maxi(2, floori(dist / maxf(7.0, d * 0.18)))
		for s in range(steps + 1):
			var p := start.lerp(finish, float(s) / steps).round()
			draw_circle(p, dot_r + 1.0, Color("5a1e1a9e"))
			draw_circle(p, dot_r, Color("ffd9c4d6"))
		var tip := finish.round()
		var perp := dir.orthogonal() * (dot_r * 2.1)
		var back := tip - dir * (dot_r * 2.6)
		draw_line(back + perp, tip, Color("5a1e1ad0"), maxf(2.0, dot_r * 1.3))
		draw_line(back - perp, tip, Color("5a1e1ad0"), maxf(2.0, dot_r * 1.3))
		draw_line(back + perp, tip, Color("fff0dc"), maxf(1.0, dot_r * 0.7))
		draw_line(back - perp, tip, Color("fff0dc"), maxf(1.0, dot_r * 0.7))

func _draw_dust(origin: Vector2, d: float, t: float) -> void:
	var alpha := (1.0 - t) * 0.72
	for i in 6:
		var side := -1.0 if i % 2 == 0 else 1.0
		var spread := (0.14 + 0.34 * sqrt(t)) * (0.7 + 0.18 * (i / 2))
		var lift := -0.05 * sin(t * PI) - 0.04 * (i / 2)
		var p := (origin + Vector2(side * spread, 0.38 + lift) * d).round()
		var r := maxf(1.5, d * (0.065 - 0.035 * t))
		draw_circle(p, r, Color(1.0, 0.96, 0.85, alpha))

func _draw_obstacle(kind: String, c: Vector2, d: float, style: int, phase: int) -> void:
	shadow(c + Vector2.DOWN * d * (0.39 if kind == "fir" else 0.25), d * 0.32, 0.18)
	draw_texture_rect(FieldArt.obstacle(kind, style, phase), centered(c, Vector2.ONE * d * 0.88), false)

func _draw_feature(kind: String, c: Vector2, d: float, heading := Vector2i.ZERO, phase := 0) -> void:
	var actor := Items.truck(kind) or kind.begins_with("roam_")
	if heading == Vector2i.ZERO and (actor or kind.begins_with("mud_")):
		heading = Items.heading(kind)
	var scale_factor := 0.94 if actor else (0.99 if kind.begins_with("plate") else 0.88)
	var pos := c + Vector2.DOWN * d * 0.085 if actor else c
	var rect := centered(pos, Vector2.ONE * d * scale_factor)
	if actor:
		shadow(c + Vector2.DOWN * d * 0.43, d * 0.39, 0.20)
		if heading.x < 0:
			rect.size.x *= -1
	draw_texture_rect(FieldArt.icon(kind, phase), rect, false)
	if kind.begins_with("mud_") or actor:
		var a := c + Vector2.UP * d * 0.33 if actor else c
		if kind.get_slice("_", 0) in ["bike", "scooter", "dog"]:
			a.x += d * (0.18 if heading.x < 0 else -0.18)
		var span := d * (0.29 if actor else 0.47)
		draw_texture_rect(FieldArt.arrow(heading), centered(a, Vector2.ONE * span), false)

func _draw_ring(c: Vector2, d: float, rank: int) -> void:
	shadow(c + Vector2.DOWN * d * (0.30 - 0.028 * rank), d * (0.35 - 0.065 * rank), 0.20)
	draw_texture_rect(RingArt.ring(rank), centered(c, Vector2.ONE * d * 0.95), false)
