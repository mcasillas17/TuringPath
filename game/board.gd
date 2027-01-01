@tool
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
		queue_redraw()
var swap_from := -1:
	set(tile):
		swap_from = tile
		queue_redraw()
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
var riding := false
var floor_id := 0
var replaying := false
var idle_frame := 0
var facing := Vector2i.ZERO
var _facing_age := 0.0
var ambient_motion := true
var travel_motion := true
var snappy := false
var peeking := false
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
	mouse_exited.connect(func() -> void:
		_hover = -1
		queue_redraw())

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
	queue_redraw()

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
	queue_redraw()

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
			queue_redraw()
			return true
		if keyboard_cursor >= 0 and keyboard_cursor in highlights():
			var target := keyboard_cursor
			keyboard_cursor = -1
			tap(target)
			return true
		tap(run.state.y)
		keyboard_cursor = -1
		queue_redraw()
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
		queue_redraw()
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
		queue_redraw()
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
		queue_redraw()
	elif immersive and tile >= 0:
		attention_tile = tile if selected else run.state.y
		attention_time = 0.46
		queue_redraw()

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
	var plans := Items.traffic(board,run.items,side,{},run.state.z)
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
	queue_redraw()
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
			_picked_ball = design.boards[floor_id].balls.find(run.state.y)
			spawn_callout(run.state.y, "Fetched!")
		elif _ring_in_flight:
			spawn_callout(run.state.y, ["Red ring!","Yellow ring!","Tower done!"][clampi(run.stacked()-1,0,2)])
	if not riding:
		if _landing_item in Items.POWERS:
			spawn_callout(run.state.y, "+1 " + _landing_item.capitalize())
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
	queue_redraw()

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
	if _landing_item in Items.POWERS:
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
	queue_redraw()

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
	elif not board.balls.is_empty():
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
		queue_redraw()
	if _dust_time > 0:
		_dust_time = maxf(0, _dust_time - delta)
		queue_redraw()
	if _land_bounce > 0:
		_land_bounce = maxf(0, _land_bounce - delta)
		queue_redraw()
	if _shake_time > 0:
		_shake_time = maxf(0, _shake_time - delta)
		queue_redraw()
	if _callout_time > 0:
		_callout_time = maxf(0, _callout_time - delta)
		if _callout_time == 0:
			_callout_text = ""
		queue_redraw()
	if not riding and ambient_motion:
		_scenery_time += delta
		var tick := floori(_scenery_time*SCENERY_FPS)
		if tick!=_scenery_tick:
			var prev_tick := _scenery_tick
			_scenery_tick = tick
			if advance_plants() or _scenery_tick_changed(prev_tick,tick):
				queue_redraw()
	if riding:
		elapsed += delta
		if not travel_motion or elapsed >= RIDE_SECONDS:
			skip_ride()
		queue_redraw()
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
		queue_redraw()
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
				queue_redraw()

func advance_landing(delta: float) -> void:
	_facing_age += delta
	_spark = maxf(0.0,_spark-delta)
	if _spark == 0.0:
		_picked_ball = -1
		if _ring_in_flight:
			_ring_in_flight = false
			action_effect.emit("ring")
	if _facing_age >= LOOK_SECONDS + TURN_SECONDS:
		_landing_item = ""
		facing = Vector2i.ZERO
		_motion.clear()
		_facing_age = 0.0
		if snappy and not replaying and not riding and run != null and not run.won() and not run.lost():
			selected = true
		changed.emit()
		if _buffered_tile >= 0 and immersive and not run.won() and not run.lost():
			var queued := _buffered_tile
			_buffered_tile = -1
			tap(queued)
	queue_redraw()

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
			queue_redraw()

func _draw() -> void:
	if design.is_empty() or size.x < 4 or size.y < 4:
		return
	if riding:
		if design.place=="home":
			lift_scene(elapsed/RIDE_SECONDS)
		else:
			JourneyArt.draw(self,design.place,elapsed/RIDE_SECONDS)
		return
	var park: bool = design.place != "home"
	var snow: bool = design.place == "snow"
	var vf := _view_floor()
	var static_view := editing or peeking
	var side := Rules.side(design,vf)
	var board: Dictionary = design.boards[vf]
	var items: Dictionary = board.get("items",{}) if static_view else run.items
	if static_view or _plans_dirty:
		_plans = Items.traffic(board,items,side,{},-1 if static_view else run.state.z)
		_plans_dirty = static_view
	var plans := _plans
	var open := Items.gate_open(board,items)
	var plate: Variant = board.get("items",{}).find_key("plate")
	if not static_view and plate != null and _facing_age < 0.10:
		if _motion.has(plate):
			open = false
		elif plate in _motion.values():
			open = true
	var actor_palette := [Color("a23f30"),Color("c46a10"),Color("6d3ca6")]
	var actor_color := {}
	var reserved := {}
	var plan_keys := plans.keys()
	plan_keys.sort()
	for idx in plan_keys.size():
		var src: int = plan_keys[idx]
		var col: Color = actor_palette[idx % actor_palette.size()]
		actor_color[src] = col
		reserved[plans[src][0]] = col
	var finish := "flag" if park else "exit"
	if vf+1 < design.boards.size():
		finish = "sign" if park else "lift"
	elif not board.balls.is_empty():
		finish = "basket"
	var seed := absi(board.start-board.goal)
	var ball_offset := seed%3 if board.balls.size()==1 else 0
	if not immersive:
		if park:
			Places.backdrop(self,Rect2(Vector2.ZERO,size),design.place)
		else:
			landscape(vf)
	var g := grid()
	var d := g.size.x/side
	var edge := clampf(roundf(g.size.x*0.024),5,16)
	if immersive:
		edge = clampf(roundf(g.size.x*0.016),3,12)
	var legal: Array[int] = []
	var legal_set := {}
	if not static_view:
		legal = highlights()
		for t_id: int in legal:
			legal_set[t_id] = true
	var dog: int = board.start if static_view else run.state.y
	var mask: int = -1 if static_view else run.state.z
	var total := mini(board.balls.size(),Rules.MAX_BALLS)
	var collected := ((~mask)&((1<<total)-1))<<ball_offset
	var incoming := -1 if static_view else (_picked_ball+ball_offset if _picked_ball>=0 else -1)
	var tower: Dictionary = board.get("tower",{})
	var stacked := 0 if static_view else run.stacked()
	var flying := false if static_view else _ring_in_flight
	var line := maxf(1.0,floorf(d/46.0))
	var colors: Array = SURFACES.get(design.place,SURFACES.park)
	var shake := Vector2.ZERO
	if _shake_time > 0 and ambient_motion:
		shake = Vector2(sin(_shake_time * 95.0) * 3.0 * (_shake_time / 0.18), 0.0).round()
	if shake != Vector2.ZERO:
		draw_set_transform(shake)
	var tile_count := side*side
	var cell_size := Vector2.ONE*d
	var half_line := line*0.5
	# Pass 1: Sculpted frame & tile surfaces (batched untextured fills, optional icy batch, then bevels/borders).
	draw_frame(g,edge,colors)
	var icy_tiles: Array[int] = []
	for tile in tile_count:
		var c := g.position+Vector2((tile%side)+0.5,floori(float(tile)/side)+0.5)*d
		var r := centered(c,cell_size).grow(-half_line)
		var kind: String = items.get(tile,"")
		if kind in ["ice1","ice2","ice3","hole"]:
			icy_tiles.append(tile)
			continue
		var alt := (tile%side + floori(float(tile)/side))%2 == 1
		var swapping := editing and tile == swap_from
		var is_legal := legal_set.has(tile)
		var fill: Color = (Color("#ffe066") if snow else Color("#89e6f4")) if (is_legal or swapping) else colors[int(alt)]
		box(r,fill)
		if kind.is_empty() and not reserved.has(tile) and not is_legal and not swapping:
			draw_ground_detail(r,tile+seed,design.place)
	if not icy_tiles.is_empty():
		for tile: int in icy_tiles:
			var c := g.position+Vector2((tile%side)+0.5,floori(float(tile)/side)+0.5)*d
			var r := centered(c,cell_size).grow(-half_line)
			draw_texture_rect(FieldArt.icon(items[tile]),r,false)
	for tile in tile_count:
		var c := g.position+Vector2((tile%side)+0.5,floori(float(tile)/side)+0.5)*d
		var r := centered(c,cell_size).grow(-half_line)
		var swapping := editing and tile == swap_from
		var is_legal := legal_set.has(tile)
		var icy: bool = items.get(tile,"") in ["ice1","ice2","ice3","hole"]
		var gold_hl: bool = snow or icy
		if (is_legal or swapping) and icy:
			box(r,Color("ffda5268"))
		# Subtle tile depression on landing contact for tactile ground weight.
		if immersive and tile == dog and _land_bounce > 0 and ambient_motion:
			var press := sin((_land_bounce / 0.18) * PI)
			box(Rect2(r.position, Vector2(r.size.x, line * 2.5)), Color(0.12, 0.08, 0.14, 0.24 * press))
			box(r.grow(-line), Color(0.10, 0.07, 0.14, 0.09 * press))
		box(Rect2(r.position,Vector2(r.size.x,line*1.5)),Color("#ffffff57"))
		box(Rect2(r.position+Vector2.DOWN*(r.size.y-line*1.5),Vector2(r.size.x,line*1.5)),Color("#65422125"))
		if is_legal or swapping or (selected and dog==tile and not immersive) or (editing and tile == _hover):
			var border := Color("#e47535") if editing and not swapping else (Color("#7c3b15") if gold_hl else Color("#124c64"))
			var inner_border := Color("#fffdf0") if gold_hl else Color("#e0ffff")
			draw_rect(r.grow(-line),border,false,2*line)
			draw_rect(r.grow(-line*2.5),inner_border,false,line)
		if reserved.has(tile):
			var stripe_col: Color = reserved[tile]
			var fill_stripe := Color(stripe_col.r,stripe_col.g,stripe_col.b,0.55)
			for i in range(-3,4):
				var a := Vector2(maxf(0,i),maxf(0,-i))/4.0
				var b := Vector2(minf(4,4+i),minf(4,4-i))/4.0
				draw_line(r.position+a*r.size,r.position+b*r.size,fill_stripe,d*0.070)
			draw_rect(r.grow(-line),stripe_col,false,2*line)
	# Pass 2: All shadows, terrain features, obstacles, goals, rings, balls & paws
	# share PixelArt._atlas so Godot batches the entire board into ~1–2 GL draw calls.
	var petal_pos := Vector2.ZERO
	var petal_style := -1
	var blocked_set := {}
	for bi in board.blocked.size():
		blocked_set[board.blocked[bi]] = bi
	var finish_tick := 0 if static_view else _scenery_tick
	for tile in tile_count:
		var c := g.position+Vector2((tile%side)+0.5,floori(float(tile)/side)+0.5)*d
		var kind: String = items.get(tile,"")
		var icy := kind in ["ice1","ice2","ice3","hole"]
		if tile == plate:
			draw_feature("plate_on" if open else "plate",c+Vector2.DOWN*d*0.11 if open else c,d)
		if kind=="gate" and (open or (not static_view and tile==dog)):
			kind = "gate_open"
		if not kind.is_empty() and kind!="plate" and not icy and (static_view or not _motion.has(tile)):
			if kind=="rock":
				draw_obstacle(kind,c,d,(tile+seed)%3,ambient_phase(tile))
			elif tile==plate:
				draw_feature(kind,c-Vector2.DOWN*d*0.13,d*0.84)
			else:
				var heading := Vector2i.ZERO
				if plans.has(tile) and not static_view:
					# The dog's stored direction is for the following turn.
					heading = (cell_coords(plans[tile][0])-cell_coords(tile)).sign()
				elif kind.begins_with("roam_") and not static_view:
					heading = Items.roam_heading(board,items,tile,dog,side,run.state.z)
				draw_feature(kind,c,d,heading,ambient_phase(tile))
				if plans.size() > 1 and actor_color.has(tile):
					var pip := c + Vector2(d*0.30, -d*0.30)
					draw_circle(pip, maxf(3.0, d*0.085), INK)
					draw_circle(pip, maxf(2.0, d*0.06), actor_color[tile])
		if tile == dog and hop_target < 0:
			continue
		var ball_idx: int = board.balls.find(tile)
		var piece: Variant = tower.find_key(tile)
		var rank := Rules.RINGS.find(piece)
		if tile == board.goal:
			if finish=="basket":
				var seated := collected & ~(1<<incoming) if incoming>=0 else collected
				shadow(c+Vector2.DOWN*d*0.36,d*0.35,0.21)
				FetchArt.draw_basket(self,centered(c,Vector2.ONE*d*FetchArt.BASKET_SCALE),seated,total,finish_tick)
			elif finish=="sign":
				shadow(c+Vector2.DOWN*d*0.37,d*0.29,0.18)
				var sign_texture := FieldArt.icon("sign",floori(finish_tick/5.0)%2)
				draw_texture_rect(sign_texture,centered(c,Vector2.ONE*d*0.91),false)
			else:
				item(finish,c,d,0,finish_tick)
		elif blocked_set.has(tile):
			var style: int = blocked_set[tile]+seed
			if snow:
				draw_obstacle("fir",c,d,style%3,ambient_phase(tile))
			elif design.place in ["orchard","alki","ajusco","marquesa","bainbridge","orcas"]:
				shadow(c+Vector2.DOWN*d*0.37,d*0.32,0.18)
				var prop := FieldArt.TrailArt.landmark(design.place,style%3,wind_pose(tile))
				draw_texture_rect(prop,centered(c,Vector2.ONE*d*0.9),false)
			else:
				var potted: bool = design.place in ["home","san_angel","coyoacan","seattle","redmond","museo"]
				item("block" if potted else "bush",c,d,style%4,wind_pose(tile))
				if tile==_petal_tile:
					petal_pos = c
					petal_style = style%4
		elif piece == "peg":
			shadow(c+Vector2.DOWN*d*0.39,d*0.40)
			draw_texture_rect(RingArt.tower(stacked-int(flying)),centered(c,Vector2.ONE*d*0.91),false)
		elif rank >= stacked:
			draw_ring(c,d,rank)
		elif ball_idx >= 0 and mask & (1 << ball_idx):
			item("ball",c,d,(ball_idx+ball_offset)%Rules.MAX_BALLS,ambient_phase(tile))
		elif legal_set.has(tile) and kind.is_empty():
			paw(c,d*0.41,Color("#6c3413") if (snow or icy) else Color("#15536c"))
	if petal_style >= 0:
		draw_petals(petal_pos,petal_style,d)
	# Inlaid circuit link between Pressure Plate and Gates, plus Actor -> Reserved links.
	if plate != null:
		_draw_plate_circuits(plate, items, open, d)
	if not static_view and not plans.is_empty():
		_draw_traffic_links(plans, d)
	if not static_view:
		for dest: int in _motion:
			if hop_target < 0:
				var progress := smoothstep(0,0.21,_facing_age)
				var c := cell_center(_motion[dest]).lerp(cell_center(dest),progress)
				var kind: String = items[dest]
				var raised := lerpf(float(_motion[dest]==plate),float(dest==plate),progress)
				var heading := (cell_coords(dest)-cell_coords(_motion[dest])).sign()
				if progress>=1.0 and plans.has(dest):
					heading = (cell_coords(plans[dest][0])-cell_coords(dest)).sign()
				if kind.begins_with("dog_"):
					c.y -= d*0.09*sin(PI*progress)
				draw_feature("sheep" if kind=="penned" and _facing_age < 0.2 else kind,c-Vector2.DOWN*d*0.13*raised,d*(1.0-0.16*raised),heading)
	if not static_view and _dust_time > 0 and immersive and ambient_motion:
		_draw_dust(_dust_pos, d, 1.0 - _dust_time / 0.24)
	if dog >= 0:
		var at := cell_center(dog)
		if not static_view and hop_target >= 0:
			if _bark:
				sitting(at,d,0)
				var fraction := elapsed/HOP_SECONDS
				var aim := at.lerp(cell_center(hop_target),smoothstep(0,0.8,fraction))
				for i in 3:
					var radius := d*(fraction+0.08*i)
					draw_arc(aim,radius,0,TAU,36,Color(1,0.95,0.64,1-fraction),maxf(2,d*0.05))
			elif _tunnel_exit >= 0 and elapsed >= HOP_SECONDS+SLIDE_SECONDS*_slide.size():
				var entrance: int = hop_target if _slide.is_empty() else _slide.back()
				var phase := (elapsed-HOP_SECONDS-SLIDE_SECONDS*_slide.size())/TUNNEL_SECONDS
				var pos := cell_center(entrance if phase<0.5 else _tunnel_exit)
				var amount := smoothstep(0.0,0.48,absf(phase-0.5))
				var heading := cell_coords(_tunnel_exit)-cell_coords(entrance)
				if amount>0.04:
					on_ground(pos+Vector2.DOWN*d*0.13*(1.0-amount),d*amount,heading,0)
				for j in 6:
					var p := pos+Vector2.RIGHT.rotated(TAU*j/6.0)*d*(0.3+amount*0.16)
					box(centered(p,Vector2.ONE*d*0.06),PAPER)
			elif elapsed >= HOP_SECONDS and not _slide.is_empty():
				var t := (elapsed-HOP_SECONDS)/SLIDE_SECONDS
				var i := mini(floori(t),_slide.size()-1)
				var from: int = hop_target if i==0 else _slide[i-1]
				var to: int = _slide[i]
				var point := cell_center(from).lerp(cell_center(to),t-i)
				on_ground(point,d,cell_coords(to)-cell_coords(from),0)
			else:
				board_hop(at,cell_center(hop_target),d,elapsed/HOP_SECONDS,not _using_power)
		else:
			if immersive and not busy() and not frozen:
				# Continuous subtle warm ground halo keeps Turing instantly findable
				# on crowded 8x8 boards; expands to crisp aqua/gold ring when selected.
				draw_set_transform((at+Vector2(0,d*0.376)).round(),0,Vector2(1,0.24))
				if selected:
					draw_circle(Vector2.ZERO,roundf(d*0.44),Color("7c3b15") if snow else Color("115268"))
					draw_circle(Vector2.ZERO,roundf(d*0.40),Color("ffe066") if snow else Color("93faff"))
				else:
					var pulse := 1.0 + (0.05 * sin(_scenery_time * 3.2) if ambient_motion else 0.0)
					draw_circle(Vector2.ZERO,roundf(d*0.41*pulse),Color(1.0,0.95,0.72,0.42))
					draw_circle(Vector2.ZERO,roundf(d*0.36*pulse),Color(1.0,0.98,0.86,0.52))
				draw_set_transform(Vector2.ZERO)
			var listening := not static_view and attention_time>0 and attention_tile==dog and ambient_motion
			var bounce_y := 0.0
			if not static_view and immersive and _land_bounce > 0 and ambient_motion:
				var bt := _land_bounce / 0.18
				bounce_y = sin(bt * PI) * d * 0.045
			if bounce_y > 0.5:
				var pivot := (at + Vector2(0, d * 0.445)).round()
				var s := sin((_land_bounce / 0.18) * PI)
				draw_set_transform(pivot + shake, 0.0, Vector2(1.0 + 0.07 * s, 1.0 - 0.08 * s))
				on_ground(Vector2(0, -d * 0.445), d, facing, _facing_age, 3 if listening else idle_frame)
				draw_set_transform(shake)
			else:
				on_ground(at,d,Vector2i.ZERO if static_view else facing,0.0 if static_view else _facing_age,3 if listening else (0 if static_view else idle_frame))
			if not static_view and immersive and ambient_motion and facing!=Vector2i.ZERO and run.won():
				finish_glints(at,d,_facing_age/(LOOK_SECONDS+TURN_SECONDS))
			if not static_view and _landing_item in ["dig","hoop"]:
				draw_burst(at,d,_facing_age/(LOOK_SECONDS+TURN_SECONDS),_landing_item=="dig")
			if not static_view and _spark > 0:
				for j in 7:
					var point := at + Vector2.RIGHT.rotated(j*TAU/7.0)*d*(0.7-_spark)
					var length := d*_spark*0.36
					box(centered(point,Vector2(length,3)),PAPER)
					box(centered(point,Vector2(3,length)),RIM)
			if incoming>=0:
				draw_fetch(at,cell_center(board.goal),d,collected,incoming,1.0-_spark/PICKUP_SECONDS)
			elif flying:
				var t := 1.0-_spark/PICKUP_SECONDS
				var peg := cell_center(tower.peg)
				var lift := 4.0*t*(1.0-t)
				var pos := (at-Vector2.DOWN*d*0.51).lerp(peg,smoothstep(0.0,0.75,t))
				pos.y += d*((0.20-0.165*(stacked-1))*t - 0.58*lift)
				draw_texture_rect(RingArt.ring(stacked-1),centered(pos,Vector2.ONE*d*0.93),false)
	# Draw above actors, the goal and collectibles, so an occupied destination
	# has the same four corners as an empty one, even over cracked ice.
	for tile: int in legal:
		var t_icy: bool = snow or items.get(tile,"") in ["ice1","ice2","ice3","hole"]
		landing_corners(cell_center(tile),d,Color("6c3413") if t_icy else Color("073d57"),Color("fffef0") if t_icy else Color("f1ffff"))
	# Dotted destination previews for highlighted Mud slides & Tunnel exits.
	if not legal.is_empty() and not static_view and active_power != "bark":
		_draw_chain_previews(board, items, plans, legal, side, d)
	# Desktop keyboard selection cursor.
	if not static_view and keyboard_cursor >= 0 and keyboard_cursor in legal and not busy() and not frozen:
		var kr := centered(cell_center(keyboard_cursor), Vector2.ONE * (d - line * 2.0))
		draw_rect(kr, INK, false, maxf(3.0, line * 3.0))
		draw_rect(kr.grow(-1.0), Color("ffe473"), false, maxf(2.0, line * 2.0))
	if peeking:
		draw_rect(g.grow(edge*0.35),Color("ffcc50"),false,maxf(2.0,edge*0.35))
	if not static_view and attention_time > 0 and not busy() and not frozen:
		var missed := cell_center(attention_tile)
		if attention_tile==dog:
			# Turing tilts his head and perks up at the player. The little
			# marks stay inside his tile even on a crowded 8 × 8 board.
			var length := minf(6.5,d*0.08)
			var width := maxf(1,roundf(d*0.025))
			var lift := 0.018*sin(PI*attention_time/0.46) if ambient_motion else 0.0
			for i in 3:
				var v := Vector2.UP.rotated(0.24+i*0.65)
				var p := missed+Vector2(0.26,-0.22)*d+v*(0.135+lift)*d
				draw_line((p-v*(length*0.5+1)).round(),(p+v*(length*0.5+1)).round(),INK,width+2)
				draw_line((p-v*length*0.5).round(),(p+v*length*0.5).round(),PAPER,width)
		else:
			# A wrong landing leaves the selected dog and his legal moves intact.
			var unit := maxf(1,roundf(d/34))
			var bar := centered(missed.round(),Vector2(8,2)*unit)
			box(bar.grow(unit),INK)
			box(bar,Color("ffac91"))
	if _callout_time > 0 and not _callout_text.is_empty() and immersive:
		_draw_callout(_callout_tile, _callout_text, 1.0 - _callout_time / 1.05, d)
	if editing:
		var pts := clampi(roundi(d*0.17),10,16)
		for i in side:
			coordinate(SANS_BOLD,cell_center(i)-Vector2(0,d*0.5+edge+5),String.chr(65+i),pts)
			coordinate(SANS_BOLD,cell_center(i*side)-Vector2(d*0.5+edge+5,0),str(i+1),pts)
	if shake != Vector2.ZERO:
		draw_set_transform(Vector2.ZERO)

# The final contact is celebrated during the existing landing hold. The
# rules, input lock and 0.15-second look remain exactly the same.
func finish_glints(at: Vector2, d: float, t: float) -> void:
	for i in 9:
		var u := clampf((t-(i%3)*0.07)*1.18,0,1)
		var v := Vector2.UP.rotated(i*TAU/9.0+0.2)
		var point := (at+v*d*lerpf(0.27,0.75,1.0-pow(1-u,2))-Vector2(0,0.11*d*u)).round()
		var radius := roundf(d*0.061*sin(u*PI))
		if radius<1:
			continue
		var color := [PAPER,Color("ffd052"),Color("8dffe3")][i%3] as Color
		var width := maxf(1,roundf(radius*0.62))
		box(centered(point,Vector2(width,radius*2.6)),color)
		box(centered(point,Vector2(radius*2,width)),color)
		box(centered(point,Vector2.ONE*width),PAPER)

func landing_corners(at: Vector2, d: float, dark: Color, light: Color) -> void:
	var u := maxf(1,roundf(d/45.0))
	var arm := maxf(6,roundf(d*0.14))
	for x in [-1,1]:
		for y in [-1,1]:
			var p := (at+Vector2(x,y)*(d*0.5-u*3.5)).round()
			for axis: Vector2 in [Vector2(-x,0),Vector2(0,-y)]:
				var bar := centered(p+axis*(arm-u)*0.5,Vector2.ONE*u+axis.abs()*(arm-u))
				box(bar.grow(1),light)
				box(bar,dark)

func draw_petals(center: Vector2, style: int, d: float) -> void:
	var age := _scenery_tick-_petal_start
	var colors: Array = GardenArt.FLOWERS[style]
	var unit := maxf(1.0,roundf(d/41.0))
	for i in 2:
		var t := (age-i*6)/20.0
		if t<0.0 or t>=1.0:
			continue
		var flutter := sin(t*TAU*1.5+i*PI)
		var x := 0.01-i*0.11+0.37*(1.0-pow(1.0-t,3))+0.053*flutter
		var y := -0.235+0.58*t*t-0.095*sin(t*PI)+i*0.05
		var p := (center+Vector2(x,y)*d).round()
		var fade := smoothstep(0.0,0.1,t)*(1.0-smoothstep(0.77,1.0,t))
		var wide := absf(flutter)>0.45
		var span := Vector2(4,2) if wide else Vector2(2,3)
		var edge := Vector2(signf(flutter),-1)*unit
		box(centered(p+Vector2.DOWN*unit,span*unit),Color(colors[0],fade))
		box(centered(p,span*unit),Color(colors[1],fade))
		box(centered(p+edge,Vector2(2,2)*unit),Color(colors[2],fade))

func draw_fetch(at: Vector2, goal: Vector2, d: float, collected: int, style: int, t: float) -> void:
	var toys := FetchArt.toys_in(collected)
	var slot := FetchArt.seat(toys.find(style),toys.size())
	var end := goal+(Vector2(slot)-Vector2(20,20))*(d*FetchArt.BASKET_SCALE/41.0)
	# Launch beside his paws, clear his face on vertical throws, and keep
	# the apex inside the viewport even when the basket is in the top row.
	var side := signf(goal.x-at.x) if goal.x!=at.x else (1.0 if at.x<size.x*0.5 else -1.0)
	var start := at+Vector2(side*0.28,0.16)*d
	var rise := minf(d*0.95,d*0.57+start.distance_to(end)*0.10)
	var apex := maxf(d*0.27,minf(start.y,end.y)-rise)
	var launch := -sqrt(start.y-apex)
	var drop := sqrt(end.y-apex)
	var vertical := goal.x==at.x
	# A short, tapering trail follows the same parabola as the toy.
	for i in range(3,-1,-1):
		var u := t-i*0.054
		if u<0.0:
			continue
		var p := start.lerp(end,u)
		p.y = apex+pow(lerpf(launch,drop,u),2)
		if vertical:
			p.x += side*d*0.22*4.0*u*(1.0-u)
		if i>0:
			var pixel := d*(0.085-i*0.016)*(1.0-smoothstep(0.72,1.0,t))
			box(centered(p.round(),Vector2.ONE*pixel),PAPER if i==1 else RIM)
		else:
			var diameter := lerpf(0.48,0.24,smoothstep(0.1,1.0,u))*d
			draw_texture_rect(FetchArt.ball(style,0),centered(p.round(),Vector2.ONE*diameter),false)

func draw_frame(g: Rect2, edge: float, colors: Array) -> void:
	var px := maxf(1,roundf(edge*0.24))
	# Soft multi-layered drop shadow & recessed diorama slab thickness.
	var slab := Rect2(g.position, g.size + Vector2(0, edge * 0.55))
	box(Rect2(slab.position+Vector2(0,4*px),slab.size).grow(edge+4*px),Color("150f242c"))
	box(Rect2(slab.position+Vector2(0,2*px),slab.size).grow(edge+2*px),Color("1b142958"))
	box(slab.grow(edge+2*px),INK)
	# Deep bottom lip gives the board physical thickness above the world.
	box(slab.grow(edge),colors[3].darkened(0.28))
	box(g.grow(edge),colors[3])
	# Sculpted warm bevel along upper edge.
	box(Rect2(g.position-Vector2(edge,edge),Vector2(g.size.x+edge*2,maxf(2,edge*0.26))),colors[3].lightened(0.28))
	box(g.grow(edge*0.70),RIM)
	box(g.grow(edge*0.44),PAPER)
	box(g.grow(px*1.5),colors[2])
	# Brass corner rivets fasten the board over its sculpted regional rim.
	for x in [-1,1]:
		for y in [-1,1]:
			var corner := (g.get_center()+Vector2(x,y)*(g.size.x+edge)*0.5).round()
			box(centered(corner,Vector2.ONE*(edge+px)),INK)
			box(centered(corner,Vector2.ONE*(edge-px)),RIM)
			box(centered(corner-Vector2.ONE*px,Vector2.ONE*px*1.2),PAPER)

func draw_ground_detail(r: Rect2, pattern: int, place: String) -> void:
	# Quiet tactile biome surface texture (<6% luminance delta so props stay king).
	var unit := maxf(1,roundf(r.size.x/38.0))
	# Subtle plank seam / stone joint texture across every tile.
	if place == "home":
		box(Rect2(r.position.x + unit, r.position.y + r.size.y * 0.48, r.size.x - unit * 2, unit), Color("8d4b261c"))
	elif place in ["san_angel", "coyoacan", "museo", "redmond", "seattle"]:
		var seam_x := r.position.x + r.size.x * (0.35 if pattern % 2 == 0 else 0.65)
		box(Rect2(seam_x, r.position.y + unit * 2, unit, r.size.y * 0.42), Color("54393b1a"))
	if pattern%5 in [0,1]:
		return
	var p := (r.position+r.size*Vector2(0.14 if pattern%3==1 else 0.72,0.72 if pattern%4==0 else 0.16)).round()
	var light := Color("fffde961")
	match place:
		"home","san_angel","coyoacan","museo","seattle","redmond":
			box(Rect2(p,Vector2(5,1)*unit),light)
			box(Rect2(p+Vector2(-2,2)*unit,Vector2(3,1)*unit),Color("823e371e"))
		"alki","snow":
			box(Rect2(p,Vector2.ONE*2*unit),light)
			box(Rect2(p+Vector2(4,1)*unit,Vector2(2,1)*unit),light)
			box(Rect2(p+Vector2(3,3)*unit,Vector2.ONE*unit),Color("573b4e25"))
		_:
			for i in 3:
				box(Rect2(p+Vector2(i*2,absi(i-1))*unit,Vector2(1,2)*unit),Color("23634138"))
			box(Rect2(p+Vector2(2,2)*unit,Vector2(3,1)*unit),light)

func _draw_plate_circuits(plate_tile: int, items: Dictionary, open: bool, d: float) -> void:
	var origin := cell_center(plate_tile)
	var wire_color := Color("7af27e") if open else Color("ffb946")
	var rim_color := Color("164b3b") if open else Color("5c3222")
	var dot_r := clampf(d * 0.055, 2.0, 4.0)
	for tile: int in items:
		if items[tile] not in ["gate", "gate_open"]:
			continue
		var target := cell_center(tile)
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
		# Matching gem pip on gate corner.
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
		var a := cell_center(actor_tile)
		var b := cell_center(dest_tile)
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
		# Small directional tip near the reserved square.
		var tip := finish.round()
		var perp := dir.orthogonal() * (dot_r * 2.1)
		var back := tip - dir * (dot_r * 2.6)
		draw_line(back + perp, tip, Color("5a1e1ad0"), maxf(2.0, dot_r * 1.3))
		draw_line(back - perp, tip, Color("5a1e1ad0"), maxf(2.0, dot_r * 1.3))
		draw_line(back + perp, tip, Color("fff0dc"), maxf(1.0, dot_r * 0.7))
		draw_line(back - perp, tip, Color("fff0dc"), maxf(1.0, dot_r * 0.7))

func _draw_chain_previews(board: Dictionary, items: Dictionary, plans: Dictionary, legal: Array[int], side: int, d: float) -> void:
	var dot_r := clampf(d * 0.055, 2.0, 4.0)
	for tile: int in legal:
		var kind: String = items.get(tile, "")
		if not kind.begins_with("mud_") and kind not in Items.TUNNELS:
			continue
		var path := []
		var dest := Items.slide(board, items, plans, tile, side, path)
		if dest < 0 or dest == tile:
			continue
		var a := cell_center(tile)
		var b := cell_center(dest)
		var mid := (a + b) * 0.5 + Vector2(0, -d * (0.34 if kind in Items.TUNNELS else 0.14))
		var steps := maxi(5, floori(a.distance_to(b) / maxf(9.0, d * 0.18)))
		for s in range(1, steps):
			var u := float(s) / steps
			var p := a.lerp(mid, u).lerp(mid.lerp(b, u), u).round()
			draw_circle(p, dot_r + 1.2, Color("241830c0"))
			draw_circle(p, dot_r, Color("ffe570"))
		# Landing destination ring.
		draw_arc(b.round(), d * 0.24, 0, TAU, 24, Color("241830c8"), maxf(3.0, d * 0.065))
		draw_arc(b.round(), d * 0.24, 0, TAU, 24, Color("fff08c"), maxf(1.5, d * 0.036))

func _draw_dust(origin: Vector2, d: float, t: float) -> void:
	var alpha := (1.0 - t) * 0.72
	for i in 6:
		var side := -1.0 if i % 2 == 0 else 1.0
		var spread := (0.14 + 0.34 * sqrt(t)) * (0.7 + 0.18 * (i / 2))
		var lift := -0.05 * sin(t * PI) - 0.04 * (i / 2)
		var p := (origin + Vector2(side * spread, 0.38 + lift) * d).round()
		var r := maxf(1.5, d * (0.065 - 0.035 * t))
		draw_circle(p, r, Color(1.0, 0.96, 0.85, alpha))

func _draw_callout(tile: int, text: String, t: float, d: float) -> void:
	var pos := cell_center(tile) - Vector2(0, d * 0.56 + 24.0 * smoothstep(0.0, 0.85, t))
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

func draw_burst(at: Vector2, d: float, t: float, dirt: bool) -> void:
	# Dirt kicks out to either side in two staggered sprays. The agility
	# hoop releases lighter, tumbling paper in the same landing interval.
	var colors := ["a45b36","d28246","814130"] if dirt else ["ff365a","ffca33","39cfdd"]
	for i in 14:
		var u := clampf((t-0.025*(i%6))*1.18,0,1)
		var side := -1 if i%2==0 else 1
		var dx := side*(0.12+u*(0.42+0.09*(i%4)))
		var dy := (0.32 if dirt else 0.11)+u*0.19-4*u*(1-u)*(0.38+0.13*(i%5))
		var p := (at+Vector2(dx,dy)*d).round()
		var radius := roundf(d*(0.029+0.013*(i%3))*sin(PI*pow(u,0.7)))
		if radius<=0:
			continue
		var span := Vector2(1.8,1.4)*radius
		if dirt:
			box(centered(p+Vector2.DOWN*radius*0.3,span*1.35),Color("512d34"))
		else:
			span = Vector2(1.0+absf(sin(u*TAU+i))*1.5,1)*radius
		box(centered(p,span),Color(colors[i%3]))
	if dirt:
		var toward := -1.0 if at.x>size.x*0.5 else 1.0
		var drift := Vector2(toward*(0.22+0.37*t),0.09-0.58*sin(t*PI))
		var diameter := d*0.55*(1.0-smoothstep(0.65,1.0,t))
		draw_texture_rect(FieldArt.TrailArt.icon("bone"),centered(at+drift*d,Vector2.ONE*diameter),false)

func draw_obstacle(kind: String, c: Vector2, d: float, style: int, phase: int) -> void:
	shadow(c+Vector2.DOWN*d*(0.39 if kind=="fir" else 0.25),d*0.32,0.18)
	draw_texture_rect(FieldArt.obstacle(kind,style,phase),centered(c,Vector2.ONE*d*0.88),false)

func draw_feature(kind: String, c: Vector2, d: float, heading := Vector2i.ZERO, phase := 0) -> void:
	var actor := Items.truck(kind) or kind.begins_with("roam_")
	if heading == Vector2i.ZERO and (actor or kind.begins_with("mud_")):
		heading = Items.heading(kind)
	var scale_factor := 0.94 if actor else (0.99 if kind.begins_with("plate") else 0.88)
	var pos := c+Vector2.DOWN*d*0.085 if actor else c
	var rect := centered(pos,Vector2.ONE*d*scale_factor)
	if actor:
		shadow(c+Vector2.DOWN*d*0.43,d*0.39,0.20)
		if heading.x<0:
			rect.size.x *= -1
	draw_texture_rect(FieldArt.icon(kind,phase),rect,false)
	if kind.begins_with("mud_") or actor:
		var a := c+Vector2.UP*d*0.33 if actor else c
		if kind.get_slice("_",0) in ["bike","scooter","dog"]:
			a.x += d*(0.18 if heading.x<0 else -0.18)
		var span := d*(0.29 if actor else 0.47)
		draw_texture_rect(FieldArt.arrow(heading),centered(a,Vector2.ONE*span),false)

func draw_ring(c: Vector2, d: float, rank: int) -> void:
	shadow(c+Vector2.DOWN*d*(0.30-0.028*rank),d*(0.35-0.065*rank),0.20)
	draw_texture_rect(RingArt.ring(rank),centered(c,Vector2.ONE*d*0.95),false)

func coordinate(font: Font, point: Vector2, title: String, pts: int) -> void:
	var origin := point + Vector2(-11,pts*0.33)
	draw_string_outline(font,origin,title,HORIZONTAL_ALIGNMENT_CENTER,22,pts,4,INK)
	draw_string(font,origin,title,HORIZONTAL_ALIGNMENT_CENTER,22,pts,PAPER)
