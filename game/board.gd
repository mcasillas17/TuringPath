@tool
class_name PuzzleBoard
extends "res://game/illustration.gd"

signal painted(tile: int)
signal changed
signal action_effect(event: String)

const Places := preload("res://game/places.gd")
const JourneyArt := preload("res://game/journey_art.gd")
const Rules := preload("res://core/rules.gd")
const RingArt := preload("res://game/ring_art.gd")
const FieldArt := preload("res://game/field_art.gd")
const Items := preload("res://core/items.gd")
const SANS_BOLD := preload("res://art/type/Nunito-Bold.ttf")
const TUNNEL_SECONDS := 0.34
const SLIDE_SECONDS := 0.17
const HOP_SECONDS := 0.45
const PICKUP_SECONDS := 0.29
const RIDE_SECONDS := 3.46
const SCENERY_FPS := 12
const SWAY := [0,0,1,1,2,3,3,3,2,2,1,0,-1,-2,-2,-1,-1,0,1,1,1,0]
const WAG := WAG_SWEEP + WAG_SWEEP + [0]
const BLINK := [1,2,1,0]
const TILT := [3,3,3,3,3,3,3,3,3,0]

# Light square, dark square, seam and painted rim. Keep snow cool alpine
# lavender-slate so cyan ice pops, and keep Alki sand high-contrast for props.
const SURFACES := {
	"home": [Color("f6d395"),Color("e6ad74"),Color("4d3528"),Color("9d5432")],
	"park": [Color("b8df71"),Color("8ec451"),Color("374534"),Color("865232")],
	"redmond": [Color("f4daba"),Color("d6ad91"),Color("574046"),Color("9b4738")],
	"kirkland": [Color("cef0b1"),Color("8dcda6"),Color("244855"),Color("27768a")],
	"seattle": [Color("d9dce3"),Color("a4b6c9"),Color("30354e"),Color("446181")],
	"alki": [Color("fff3cc"),Color("e0c694"),Color("4e3e37"),Color("226b78")],
	"orchard": [Color("d8e782"),Color("a8cf5d"),Color("47512f"),Color("a33736")],
	"snow": [Color("f3f5fc"),Color("cfd7eb"),Color("2a3456"),Color("4a6592")],
	"xochimilco": [Color("b7e991"),Color("72c677"),Color("245248"),Color("aa3553")],
	"san_angel": [Color("ffd493"),Color("ec9d77"),Color("623d49"),Color("924674")],
	"museo": [Color("f7e5bc"),Color("d5bc97"),Color("524442"),Color("207568")],
	"ajusco": [Color("c2db96"),Color("84b578"),Color("2d4740"),Color("345c4d")],
	"coyoacan": [Color("ffd5ac"),Color("dcae86"),Color("683d44"),Color("294e91")],
	"bainbridge": [Color("cfe2a5"),Color("94c687"),Color("36463d"),Color("276d70")],
	"orcas": [Color("c1e7bd"),Color("89c7a2"),Color("30475c"),Color("36527a")],
	"marquesa": [Color("dce985"),Color("a4cd65"),Color("384932"),Color("a35832")],
}

class PlantSway:
	var start: int
	var duration: int
	var pose := 0

var run: Rules
var design: Dictionary
var editing := false
var immersive := false:
	set(value):
		immersive = value
		redraw_layers(true, true)
var swap_from := -1:
	set(tile):
		swap_from = tile
		redraw_layers(true, true)
var grid_layer: Control = null
var actors_layer: Control = null
var highlight_layer: Control = null
var vfx_layer: Control = null
var crossing_stage: Control = null
var selected := false
var active_power := ""
var powered: bool:
	get: return not active_power.is_empty()
var _action := -1
var _using_power := false
var _bark := false
var _tunnel_exit := -1
var _slide := []
var _motion := {}
var _plans := {}
var _plans_dirty := true
var _cached_reserved: Dictionary = {}
var _cached_actor_colors: Dictionary = {}
var _traffic_recompute_count := 0
var riding := false
var floor_id := 0
var replaying := false
var idle_frame := 0
var facing := Vector2i.ZERO
var _facing_age := 0.0
var ambient_motion := true
var travel_motion := true
var snappy := false
var peeking := false:
	set(value):
		peeking = value
		_plans_dirty = true
		redraw_layers(true, true)
var key_focus: int:
	get: return keyboard_cursor
	set(v): keyboard_cursor = v
var _pressing := false
var _press_tile := -1
var _press_pos := Vector2.ZERO
var hop_target := -1
var elapsed := 0.0
var _route: Array = []
var _next_step := 0.0
var _idle_clock := 0.0
var _pose_time := 0.0
var _poses: Array = []
var _wag_next := false
var _random := RandomNumberGenerator.new()
var _spark := 0.0
var _picked_ball := -1
var _landing_item := ""
var _ring_in_flight := false
var _next_actor_turn := 0
var _hover := -1
var _scenery_time := 0.0
var _scenery_tick := 0
var _plants: Dictionary[int,PlantSway] = {}
var _petal_tile := -1
var _petal_start := 0
# Attention is visual only. A missed tap must never arm the next jump.
var attention_time := 0.0
var attention_tile := -1
var frozen := false
# Game-feel polish: input buffer, dust puffs, landing bounce, bark shake,
# floating on-board pickup callouts, and desktop keyboard cursor.
var _buffered_tile := -1
var _dust_pos := Vector2.ZERO
var _dust_time := 0.0
var _land_bounce := 0.0
var _shake_time := 0.0
var _callout_text := ""
var _callout_tile := -1
var _callout_time := 0.0
var keyboard_cursor := -1

func _ready() -> void:
	_random.randomize()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	clip_contents = true
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_ensure_layers()
	resized.connect(redraw_layers.bind(true, true))
	mouse_exited.connect(func() -> void:
		_hover = -1
		redraw_layers(true, false))

func _ensure_layers() -> void:
	if grid_layer == null:
		grid_layer = get_node_or_null("GridLayer") as Control
		if grid_layer == null:
			grid_layer = load("res://game/board_layers/grid_layer.gd").new()
			grid_layer.name = "GridLayer"
			add_child(grid_layer)
	grid_layer.set("board", self)
	if actors_layer == null:
		actors_layer = get_node_or_null("ActorsLayer") as Control
		if actors_layer == null:
			actors_layer = load("res://game/board_layers/actors_layer.gd").new()
			actors_layer.name = "ActorsLayer"
			add_child(actors_layer)
	actors_layer.set("board", self)
	if highlight_layer == null:
		highlight_layer = get_node_or_null("HighlightLayer") as Control
		if highlight_layer == null:
			highlight_layer = load("res://game/board_layers/highlight_layer.gd").new()
			highlight_layer.name = "HighlightLayer"
			add_child(highlight_layer)
	highlight_layer.set("board", self)
	if vfx_layer == null:
		vfx_layer = get_node_or_null("VfxLayer") as Control
		if vfx_layer == null:
			vfx_layer = load("res://game/board_layers/vfx_layer.gd").new()
			vfx_layer.name = "VfxLayer"
			add_child(vfx_layer)
	vfx_layer.set("board", self)
	if crossing_stage == null:
		crossing_stage = get_node_or_null("CrossingStage") as Control
		if crossing_stage == null:
			crossing_stage = load("res://game/board_layers/crossing_stage.gd").new()
			crossing_stage.name = "CrossingStage"
			add_child(crossing_stage)
	crossing_stage.set("board", self)

func redraw_layers(static_dirty := true, highlights_dirty := true) -> void:
	if grid_layer == null:
		if is_inside_tree():
			_ensure_layers()
		else:
			return
	var show_board := not riding
	grid_layer.visible = show_board
	actors_layer.visible = show_board
	highlight_layer.visible = show_board
	vfx_layer.visible = show_board
	crossing_stage.visible = riding
	if riding:
		crossing_stage.queue_redraw()
		return
	if static_dirty:
		grid_layer.queue_redraw()
	if highlights_dirty:
		highlight_layer.queue_redraw()
	actors_layer.queue_redraw()
	vfx_layer.queue_redraw()

func current_shake() -> Vector2:
	if _shake_time > 0 and ambient_motion:
		return Vector2(sin(_shake_time * 95.0) * 3.0 * (_shake_time / 0.18), 0.0).round()
	return Vector2.ZERO

func current_traffic_plans() -> Dictionary:
	if design.is_empty():
		return {}
	var vf := _view_floor()
	var static_view := editing or peeking
	var board_data: Dictionary = design.boards[vf]
	var items: Dictionary = board_data.get("items", {}) if static_view else run.items
	if static_view or _plans_dirty:
		_plans = Items.traffic(board_data, items, Rules.side(design, vf), {}, -1 if static_view else run.state.z)
		_cached_reserved.clear()
		_cached_actor_colors.clear()
		var actor_palette := [Color("a23f30"), Color("c46a10"), Color("6d3ca6")]
		var plan_keys := _plans.keys()
		plan_keys.sort()
		for idx in plan_keys.size():
			var src: int = plan_keys[idx]
			var col: Color = actor_palette[idx % actor_palette.size()]
			_cached_actor_colors[src] = col
			_cached_reserved[_plans[src][0]] = col
		_plans_dirty = static_view
		_traffic_recompute_count += 1
	return _plans

func setup(level: Dictionary, budget: int, edit_floor: int = -1, replay: Array = []) -> void:
	design = level
	outfit = level.place
	editing = edit_floor >= 0
	swap_from = -1
	floor_id = maxi(0,edit_floor)
	run = null if editing else Rules.new(level,budget)
	_route = replay.duplicate()
	replaying = not replay.is_empty()
	frozen = false
	peeking = false
	key_focus = -1
	_pressing = false
	_press_tile = -1
	attention_tile = -1
	attention_time = 0.0
	_buffered_tile = -1
	_dust_time = 0.0
	_land_bounce = 0.0
	_shake_time = 0.0
	_callout_text = ""
	_callout_tile = -1
	_callout_time = 0.0
	keyboard_cursor = -1
	_next_step = 0.48
	riding = false
	facing = Vector2i.ZERO
	_facing_age = 0.0
	hop_target = -1
	selected = false
	active_power = ""
	_using_power = false
	_bark = false
	_tunnel_exit = -1
	_slide.clear()
	_motion.clear()
	_plans_dirty = true
	elapsed = 0
	_spark = 0
	_picked_ball = -1
	_landing_item = ""
	_ring_in_flight = false
	_next_actor_turn = 0
	_scenery_time = 0.0
	_scenery_tick = 0
	reset_plants()
	_hover = -1
	reset_idle()
	redraw_layers(true, true)

func reset_idle() -> void:
	idle_frame = 0
	_poses = []
	_idle_clock = _random.randf_range(1.7,4.2)
	_pose_time = 0.0

func busy() -> bool:
	return riding or hop_target >= 0 or facing != Vector2i.ZERO

func highlights() -> Array[int]:
	if run != null and selected and not busy():
		return run.targets(active_power)
	return []

func toggle_power(kind: String) -> void:
	if not selected or busy() or replaying or frozen or kind not in run.powers() or run.targets(kind).is_empty():
		return
	active_power = "" if active_power==kind else kind
	var legal := highlights()
	if keyboard_cursor >= 0 and keyboard_cursor not in legal:
		keyboard_cursor = legal[0] if not legal.is_empty() else -1
	changed.emit()
	redraw_layers(true, true)

func spawn_callout(tile: int, text: String) -> void:
	if not immersive or text.is_empty():
		return
	_callout_tile = tile
	_callout_text = text
	_callout_time = 1.05

func handle_key(event: InputEventKey) -> bool:
	if frozen or editing or replaying or run == null or run.won() or run.lost():
		return false
	if riding:
		if event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
			skip_ride()
			return true
		return false
	if busy():
		return false
	var code := event.keycode
	if code in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
		if not selected:
			tap(run.state.y)
			var legal := highlights()
			keyboard_cursor = legal[0] if not legal.is_empty() else -1
			redraw_layers(false, true)
			return true
		if keyboard_cursor >= 0 and keyboard_cursor in highlights():
			var target := keyboard_cursor
			keyboard_cursor = -1
			tap(target)
			return true
		tap(run.state.y)
		keyboard_cursor = -1
		redraw_layers(true, true)
		return true
	var dir := Vector2i.ZERO
	match code:
		KEY_UP, KEY_W: dir = Vector2i.UP
		KEY_DOWN, KEY_S: dir = Vector2i.DOWN
		KEY_LEFT, KEY_A: dir = Vector2i.LEFT
		KEY_RIGHT, KEY_D: dir = Vector2i.RIGHT
	if dir != Vector2i.ZERO:
		if not selected:
			tap(run.state.y)
		var legal := highlights()
		if legal.is_empty():
			return true
		var origin_tile := keyboard_cursor if keyboard_cursor in legal else run.state.y
		var origin_p := Vector2(cell_coords(origin_tile))
		var best := -1
		var best_score := INF
		for candidate: int in legal:
			if candidate == origin_tile and legal.size() > 1:
				continue
			var v := Vector2(cell_coords(candidate)) - origin_p
			var forward := v.dot(Vector2(dir))
			if forward > 0.0:
				var lateral := absf(v.dot(Vector2(-dir.y, dir.x)))
				var score := forward + lateral * 2.2
				if score < best_score:
					best_score = score
					best = candidate
		if best < 0:
			var idx := legal.find(keyboard_cursor)
			best = legal[(idx + 1) % legal.size()]
		keyboard_cursor = best
		redraw_layers(false, true)
		return true
	return false

func tap(tile: int) -> void:
	if frozen:
		return
	if riding:
		skip_ride()
		return
	if peeking:
		peeking = false
		changed.emit()
		redraw_layers(true, true)
		return
	if editing:
		painted.emit(tile)
		return
	if replaying or run == null or run.won() or run.lost():
		return
	if busy():
		# Buffer a tap during the final ~0.25s of a hop/turn in live play so quick
		# rhythms feel responsive without breaking the landing-hold rule.
		if immersive and tile >= 0 and not riding:
			var late_hop := hop_target >= 0 and elapsed >= HOP_SECONDS * 0.62
			var turning := facing != Vector2i.ZERO and _facing_age >= 0.06
			if late_hop or turning:
				_buffered_tile = tile
		return
	_buffered_tile = -1
	if tile in highlights():
		keyboard_cursor = -1
		take_off(Rules.action_code(tile,active_power))
	elif tile == run.state.y:
		attention_time = 0.0
		selected = not selected
		active_power = ""
		if not selected:
			keyboard_cursor = -1
		changed.emit()
		redraw_layers(true, true)
	elif immersive and tile >= 0:
		attention_tile = tile if selected else run.state.y
		attention_time = 0.46
		redraw_layers(false, false)

func take_off(action: int) -> void:
	attention_time = 0.0
	_buffered_tile = -1
	keyboard_cursor = -1
	selected = false
	active_power = ""
	_action = action
	_using_power = action >= Rules.USE
	_bark = Rules.action_power(action)=="bark"
	hop_target = action%Rules.USE
	_tunnel_exit = -1
	_slide.clear()
	_motion.clear()
	var board: Dictionary = design.boards[floor_id]
	var side := Rules.side(design,floor_id)
	var plans := current_traffic_plans()
	if not _bark:
		var final := Items.slide(board,run.items,plans,hop_target,side,_slide)
		if final != (hop_target if _slide.is_empty() else _slide.back()):
			_tunnel_exit = final
		if immersive and ambient_motion:
			_dust_pos = cell_center(run.state.y)
			_dust_time = 0.22
	elif immersive and ambient_motion:
		_shake_time = 0.16
	elapsed = 0.0
	reset_idle()
	action_effect.emit("bark" if _bark else ("power" if _using_power else "jump"))
	redraw_layers(true, true)
	changed.emit()

func land() -> void:
	var dest := hop_target
	var origin := run.state.y
	var mask := run.state.z
	# Read the item before committing the turn, including a mud landing.
	var landing: int = dest if _slide.is_empty() else _slide.back()
	_landing_item = run.items.get(landing,"")
	if _bark and _landing_item!="rock":
		_landing_item = ""
	hop_target = -1
	elapsed = 0
	if not run.play_action(_action):
		replaying = false
		_route.clear()
		push_error("Replay tried an illegal move.")
		return
	riding = floor_id != run.state.x
	_motion = {} if riding else run.last_motion.duplicate()
	_plans_dirty = true
	if _slide.size()>0:
		origin = dest if _slide.size()==1 else _slide[-2]
		dest = _slide.back()
	if _tunnel_exit >= 0:
		origin = dest
		dest = _tunnel_exit
	facing = Vector2i.ZERO if riding else cell_coords(dest) - cell_coords(origin)
	if not riding and facing == Vector2i.ZERO:
		facing = Vector2i.DOWN
	_facing_age = 0.0
	if not riding and not _bark and immersive and ambient_motion:
		_land_bounce = 0.18
		_dust_pos = cell_center(run.state.y)
		_dust_time = 0.24
	if _bark and _landing_item == "rock" and immersive and ambient_motion:
		_shake_time = 0.18
		spawn_callout(landing, "Rock smashed!")
	_picked_ball = -1
	_ring_in_flight = not riding and (mask >> Rules.MAX_BALLS) != run.rings_left()
	if not riding and mask != run.state.z:
		_spark = PICKUP_SECONDS
		# Commit the move now, but wait to show the new ball in the basket.
		# Extra floors end in an elevator, and ring bits are separate.
		if floor_id==design.boards.size()-1 and (mask & ~run.state.z & Rules.BALL_MASK)!=0:
			var field: Dictionary=design.boards[floor_id]
			var slot: int=field.balls.find(run.state.y)
			if field.has("race"):
				var message := "Gate %d!"%(slot+1) if field.race=="lap" else ("Parked!" if slot%2 else "Pit stop!")
				spawn_callout(run.state.y,message)
			else:
				_picked_ball = slot
				spawn_callout(run.state.y, "Fetched!")
		elif _ring_in_flight:
			spawn_callout(run.state.y, ["Red ring!","Yellow ring!","Tower done!"][clampi(run.stacked()-1,0,2)])
	if not riding:
		if _landing_item in Items.POWERS:
			spawn_callout(run.state.y, "+1 " + _landing_item.capitalize())
		elif _landing_item in Items.TREATS:
			spawn_callout(run.state.y, "+1 move!")
		elif _landing_item == "dig":
			spawn_callout(run.state.y, "Bone found!")
		elif _landing_item == "hoop":
			spawn_callout(run.state.y, "Hoop!")
		else:
			for m_dest: int in _motion:
				if run.items.get(m_dest,"") == "penned":
					spawn_callout(m_dest, "Penned!")
					break
	var cue := landing_effect(mask)
	if not cue.is_empty():
		action_effect.emit(cue)
	_next_step = 0.38 if riding else 0.12
	reset_idle()
	changed.emit()
	redraw_layers(true, true)
	if vfx_layer != null and not riding and _landing_item in ["dig", "hoop"]:
		vfx_layer.call("emit_burst_particles", cell_center(run.state.y), Color("d28246") if _landing_item == "dig" else Color("ffca33"))

# One foreground response to a committed move. Rings finish their flight
# later, and a stationary Bark has no paw impact.
func landing_effect(previous_mask: int) -> String:
	if riding:
		return "travel"
	if _ring_in_flight:
		return ""
	if previous_mask != run.state.z:
		return "fetch"
	if _landing_item in ["rock","dig","hoop"]:
		return _landing_item
	if _landing_item in Items.POWERS or _landing_item in Items.TREATS:
		return "pickup"
	if _landing_item.begins_with("ice"):
		return "ice"
	for dest: int in _motion:
		if run.items[dest]=="penned":
			return "pen"
	if not _slide.is_empty() or _tunnel_exit>=0:
		return ""
	if not run.won() and not _motion.is_empty() and (_bark or run.turns>=_next_actor_turn):
		var actor := nearest_actor_effect()
		if not actor.is_empty():
			_next_actor_turn = run.turns+3
			return actor
	return "" if _bark else "land"

# Moving actors share a single slot every three turns. Choose the one
# passing closest to Turing, with a herded sheep ahead of passing traffic.
func nearest_actor_effect() -> String:
	var side := Rules.side(design,floor_id)
	var best := side*2
	var cue := ""
	for dest: int in _motion:
		var kind: String = run.items[dest]
		var start := Items.distance(_motion[dest],run.state.y,side)
		if Items.sheep(kind) and (_bark or start<=1):
			return "sheep"
		var distance := mini(start,Items.distance(dest,run.state.y,side))
		if _bark or distance>=best:
			continue
		best=distance
		var family := kind.get_slice("_",0)
		cue="sheep" if Items.sheep(kind) else ("truck" if family in ["blue","green"] else family)
	return cue

func skip_ride() -> void:
	if not riding:
		return
	floor_id = run.state.x
	_next_actor_turn = 0
	riding = false
	_plans_dirty = true
	elapsed = 0
	selected = false
	attention_tile = -1
	attention_time = 0.0
	reset_plants()
	reset_idle()
	changed.emit()
	redraw_layers(true, true)

func _process(delta: float) -> void:
	if is_visible_in_tree() and run != null and not editing:
		advance_time(delta)

func reset_plants() -> void:
	_plants.clear()
	_petal_tile = -1
	if editing or design.place=="snow":
		return
	for tile: int in design.boards[floor_id].blocked:
		var plant := PlantSway.new()
		schedule_sway(plant,true)
		_plants[tile] = plant

func schedule_sway(plant: PlantSway, first: bool) -> void:
	# Stagger the first gust, then give each plant a fresh rest after every sway.
	var pause := _random.randf_range(0.25,3.5) if first else _random.randf_range(3.0,7.0)
	plant.start = _scenery_tick + roundi(pause*SCENERY_FPS)
	plant.duration = roundi(_random.randf_range(1.5,2.25)*SCENERY_FPS)
	plant.pose = 0

func advance_plants() -> bool:
	var changed_any := false
	if _petal_tile>=0:
		changed_any = true
		if _scenery_tick-_petal_start>=3*SCENERY_FPS:
			_petal_tile = -1
	for tile: int in _plants:
		var plant := _plants[tile]
		var age := _scenery_tick-plant.start
		if age<0:
			continue
		if age>=plant.duration:
			if plant.pose!=0:
				changed_any = true
			schedule_sway(plant,false)
			continue
		var frame := floori(float(age)*SWAY.size()/plant.duration)
		var pose: int = SWAY[frame]
		# One pair of petals can fall at a time, released at the peak of a sway.
		if design.place=="park" and pose==3 and plant.pose!=3 and _petal_tile<0:
			_petal_tile = tile
			_petal_start = _scenery_tick
			changed_any = true
		if pose!=plant.pose:
			changed_any = true
		plant.pose = pose
	return changed_any

func wind_pose(tile: int) -> int:
	return _plants[tile].pose if _plants.has(tile) else 0

# Glints on toys and rocks are less frequent than the passing breeze.
func ambient_phase(tile: int) -> int:
	return _ambient_phase_at(tile,_scenery_tick)

func _ambient_phase_at(tile: int, tick: int) -> int:
	if editing or tick == 0:
		return 0
	var offset := (floori(tick*0.5)+tile*17+floor_id*11)%47
	return [1,1,2,2,1,1][offset] if offset<6 else 0

func _finish_frame_at(finish: String, tick: int) -> int:
	match finish:
		"flag": return tick%FinishArt.FLAG_FRAMES
		"sign": return floori(tick/5.0)%2
		"basket":
			var f := tick%45-15
			return FetchArt.BADGE_SWING[f] if f>=0 and f<FetchArt.BADGE_SWING.size() else 0
		_:
			var f := tick%40-9
			return FinishArt.PULSE[f] if f>=0 and f<FinishArt.PULSE.size() else 0

func _scenery_tick_changed(prev_tick: int, tick: int) -> bool:
	if editing or run == null:
		return false
	var board: Dictionary = design.boards[floor_id]
	var park: bool = design.place != "home"
	var finish := "flag" if park else "exit"
	if floor_id+1 < design.boards.size():
		finish = "sign" if park else "lift"
	elif not board.balls.is_empty() and not board.has("race"):
		finish = "basket"
	if _finish_frame_at(finish,prev_tick) != _finish_frame_at(finish,tick):
		return true
	if floori(prev_tick*0.5) != floori(tick*0.5):
		var mask: int = run.state.z
		for i in board.balls.size():
			if mask & (1 << i):
				var tile: int = board.balls[i]
				if _ambient_phase_at(tile,prev_tick) != _ambient_phase_at(tile,tick):
					return true
		if design.place == "snow":
			for tile: int in board.blocked:
				if _ambient_phase_at(tile,prev_tick) != _ambient_phase_at(tile,tick):
					return true
		for tile: int in run.items:
			if tile >= 0 and _ambient_phase_at(tile,prev_tick) != _ambient_phase_at(tile,tick):
				return true
	return false

func advance_time(delta: float) -> void:
	if frozen:
		return
	if attention_time > 0:
		attention_time = maxf(0,attention_time-delta)
		redraw_layers(false, false)
	if _dust_time > 0:
		_dust_time = maxf(0, _dust_time - delta)
		redraw_layers(false, false)
	if _land_bounce > 0:
		_land_bounce = maxf(0, _land_bounce - delta)
		redraw_layers(true, false)
	if _shake_time > 0:
		_shake_time = maxf(0, _shake_time - delta)
		redraw_layers(true, true)
	if _callout_time > 0:
		_callout_time = maxf(0, _callout_time - delta)
		if _callout_time == 0:
			_callout_text = ""
		redraw_layers(false, false)
	if not riding and ambient_motion:
		_scenery_time += delta
		var tick := floori(_scenery_time*SCENERY_FPS)
		if tick!=_scenery_tick:
			var prev_tick := _scenery_tick
			_scenery_tick = tick
			if advance_plants() or _scenery_tick_changed(prev_tick,tick):
				redraw_layers(false, false)
	if riding:
		elapsed += delta
		if not travel_motion or elapsed >= RIDE_SECONDS:
			skip_ride()
		redraw_layers(false, false)
	elif hop_target >= 0:
		var step_delta := delta * (2.0 if snappy and not replaying else 1.0)
		var previous := elapsed
		elapsed += step_delta
		var duration := HOP_SECONDS+SLIDE_SECONDS*_slide.size()
		# One cue per crossing, even for a chain of mud arrows. A tunnel
		# at the end takes priority and starts as Turing enters it.
		if _tunnel_exit >= 0:
			if previous<duration and elapsed>=duration:
				action_effect.emit("tunnel")
			duration += TUNNEL_SECONDS
		elif not _slide.is_empty() and previous<HOP_SECONDS and elapsed>=HOP_SECONDS:
			action_effect.emit("mud")
		if elapsed >= duration:
			var excess := elapsed - duration
			land()
			if facing != Vector2i.ZERO:
				advance_landing(excess)
		redraw_layers(false, false)
	elif facing != Vector2i.ZERO:
		advance_landing(delta * (2.0 if snappy and not replaying else 1.0))
	elif replaying and not _route.is_empty():
		_next_step -= delta
		if _next_step <= 0:
			take_off(_route.pop_front())
	elif ambient_motion:
		_idle_clock -= delta
		if _idle_clock <= 0:
			_wag_next = not _wag_next
			_poses = WAG.duplicate() if _wag_next else (BLINK.duplicate() if _random.randf()<0.65 else TILT.duplicate())
			_idle_clock = _random.randf_range(3.5,6.8)
			_pose_time = 0
		if not _poses.is_empty():
			_pose_time -= delta
			if _pose_time <= 0:
				idle_frame = _poses.pop_front()
				_pose_time = 0.065
				redraw_layers(false, false)

func advance_landing(delta: float) -> void:
	_facing_age += delta
	_spark = maxf(0.0,_spark-delta)
	if _spark == 0.0:
		_picked_ball = -1
		if _ring_in_flight:
			_ring_in_flight = false
			action_effect.emit("ring")
	var finished_turn := false
	if _facing_age >= LOOK_SECONDS + TURN_SECONDS:
		_landing_item = ""
		facing = Vector2i.ZERO
		_motion.clear()
		_facing_age = 0.0
		finished_turn = true
		if snappy and not replaying and not riding and run != null and not run.won() and not run.lost():
			selected = true
		changed.emit()
		if _buffered_tile >= 0 and immersive and not run.won() and not run.lost():
			var queued := _buffered_tile
			_buffered_tile = -1
			tap(queued)
	redraw_layers(finished_turn, finished_turn)

func _view_floor() -> int:
	return 1 if peeking and not editing and design.get("boards",[]).size() > 1 else floor_id

func grid() -> Rect2:
	var side := Rules.side(design,_view_floor())
	var available := minf(size.x,size.y)*0.94 if immersive else minf(size.x*0.87,size.y*0.79)
	var span := floorf(available/side)*side
	var center := size*Vector2(0.5,0.5 if immersive else 0.52)
	return Rect2((center-Vector2.ONE*span*0.5).round(),Vector2.ONE*span)

func cell_coords(tile: int) -> Vector2i:
	var side := Rules.side(design,_view_floor())
	return Vector2i(tile%side, floori(float(tile)/side))

func cell_center(tile: int) -> Vector2:
	var side := Rules.side(design,_view_floor())
	var g := grid()
	return g.position+(Vector2(cell_coords(tile))+Vector2(0.5,0.5))*g.size.x/side

func tile_at(pos: Vector2) -> int:
	if design.is_empty() or not grid().has_point(pos):
		return -1
	var side := Rules.side(design,_view_floor())
	var p := Vector2i((pos-grid().position)*side/grid().size.x)
	return p.y*side+p.x

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.canceled:
			_pressing = false
			_press_tile = -1
			accept_event()
			return
		var tile := tile_at(event.position)
		if event.pressed:
			if riding or peeking or tile >= 0:
				_pressing = true
				_press_tile = tile
				_press_pos = event.position
				accept_event()
		elif _pressing:
			_pressing = false
			if riding or peeking or (tile == _press_tile and event.position.distance_to(_press_pos) <= 24.0):
				tap(tile)
				accept_event()
			_press_tile = -1
	elif editing and event is InputEventMouseMotion:
		var tile := tile_at(event.position)
		if tile != _hover:
			_hover = tile
			redraw_layers(true, false)

