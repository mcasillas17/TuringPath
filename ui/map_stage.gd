class_name MapStage
extends Node2D

## Unified Godot 2D map stage replacing duplicated manual camera/road/path
## code across world & trail maps using Camera2D, Path2D/Curve2D, PathFollow2D,
## GPU-batched Line2D roads, and Tween easing with deterministic custom_step(dt).
signal focus_finished
signal stroll_finished

@export var min_zoom := 1.0
@export var max_zoom := 2.8

var map_sprite: Sprite2D = null
var camera: Camera2D = null
var route_path: Path2D = null
var follower: PathFollow2D = null
var road_shadow: Line2D = null
var road_border: Line2D = null
var road_fill: Line2D = null

var map_bounds := Rect2(Vector2.ZERO, Vector2(1024, 1536))
var ambient_motion := true
var _camera_tween: Tween = null
var _stroll_tween: Tween = null

func _ready() -> void:
	_ensure_nodes()

func _ensure_nodes() -> void:
	if map_sprite == null:
		map_sprite = get_node_or_null("MapSprite") as Sprite2D
		if map_sprite == null:
			map_sprite = Sprite2D.new()
			map_sprite.name = "MapSprite"
			map_sprite.centered = false
			add_child(map_sprite)
	if road_shadow == null:
		road_shadow = _ensure_line("RoadShadow", 20.0, Color("402235bd"))
	if road_border == null:
		road_border = _ensure_line("RoadBorder", 16.0, Color("b56435"))
	if road_fill == null:
		road_fill = _ensure_line("RoadFill", 12.0, Color("ffce68"))
	if route_path == null:
		route_path = get_node_or_null("RoutePath") as Path2D
		if route_path == null:
			route_path = Path2D.new()
			route_path.name = "RoutePath"
			route_path.curve = Curve2D.new()
			add_child(route_path)
	if follower == null:
		follower = route_path.get_node_or_null("Follower") as PathFollow2D
		if follower == null:
			follower = PathFollow2D.new()
			follower.name = "Follower"
			follower.rotates = false
			follower.loop = false
			route_path.add_child(follower)
	if camera == null:
		camera = get_node_or_null("Camera2D") as Camera2D
		if camera == null:
			camera = Camera2D.new()
			camera.name = "Camera2D"
			camera.position_smoothing_enabled = false
			add_child(camera)

func _ensure_line(node_name: String, width: float, color: Color) -> Line2D:
	var line := get_node_or_null(node_name) as Line2D
	if line == null:
		line = Line2D.new()
		line.name = node_name
		line.width = width
		line.default_color = color
		line.joint_mode = Line2D.LINE_JOINT_ROUND
		line.begin_cap_mode = Line2D.LINE_CAP_ROUND
		line.end_cap_mode = Line2D.LINE_CAP_ROUND
		add_child(line)
	return line

func load_map_texture(texture: Texture2D) -> void:
	_ensure_nodes()
	map_sprite.texture = texture
	if texture != null:
		map_bounds = Rect2(Vector2.ZERO, texture.get_size())
		camera.limit_left = 0
		camera.limit_top = 0
		camera.limit_right = int(map_bounds.size.x)
		camera.limit_bottom = int(map_bounds.size.y)

func set_road_curve(curve: Curve2D, open := true) -> void:
	_ensure_nodes()
	route_path.curve = curve if curve != null else Curve2D.new()
	var baked := route_path.curve.get_baked_points()
	road_shadow.points = baked
	road_border.points = baked
	road_fill.points = baked
	road_border.default_color = Color("b56435") if open else Color("92705c")
	road_fill.default_color = Color("ffce68") if open else Color("e6c797")
	follower.progress_ratio = 0.0

func load_area_road(area: AreaMapData, origin: String, destination: String, open := true) -> void:
	if area == null:
		return
	var tex := PlaceBackdrop.load_texture(area.texture_path())
	if tex != null:
		load_map_texture(tex)
	set_road_curve(area.curve_for(origin, destination), open)

func pan(delta: Vector2) -> void:
	_ensure_nodes()
	if _camera_tween != null and _camera_tween.is_valid():
		_camera_tween.kill()
	camera.position = (camera.position - delta / camera.zoom.x).clamp(map_bounds.position, map_bounds.end)

func zoom_at(factor: float, world_anchor: Vector2) -> void:
	_ensure_nodes()
	var before := camera.zoom.x
	var after := clampf(before * factor, min_zoom, max_zoom)
	camera.zoom = Vector2.ONE * after
	camera.position = (camera.position + (world_anchor - camera.position) * (1.0 - before / after)).clamp(map_bounds.position, map_bounds.end)

func focus_on(target_pos: Vector2, target_zoom: float, duration := 0.39) -> void:
	_ensure_nodes()
	if _camera_tween != null and _camera_tween.is_valid():
		_camera_tween.kill()
	var clamped_pos := target_pos.clamp(map_bounds.position, map_bounds.end)
	var clamped_zoom := Vector2.ONE * clampf(target_zoom, min_zoom, max_zoom)
	if not ambient_motion or duration <= 0.0:
		camera.position = clamped_pos
		camera.zoom = clamped_zoom
		focus_finished.emit()
		return
	_camera_tween = create_tween().set_parallel(true)
	_camera_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_camera_tween.tween_property(camera, "position", clamped_pos, duration)
	_camera_tween.tween_property(camera, "zoom", clamped_zoom, duration)
	_camera_tween.chain().tween_callback(func() -> void: focus_finished.emit())

func start_stroll(duration := 1.4, reverse := false) -> void:
	_ensure_nodes()
	if _stroll_tween != null and _stroll_tween.is_valid():
		_stroll_tween.kill()
	var start_ratio := 1.0 if reverse else 0.0
	var end_ratio := 0.0 if reverse else 1.0
	follower.progress_ratio = start_ratio
	if not ambient_motion or duration <= 0.0:
		follower.progress_ratio = end_ratio
		stroll_finished.emit()
		return
	_stroll_tween = create_tween()
	_stroll_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_stroll_tween.tween_property(follower, "progress_ratio", end_ratio, duration)
	_stroll_tween.tween_callback(func() -> void: stroll_finished.emit())

func step(delta: float) -> void:
	if _camera_tween != null and _camera_tween.is_valid():
		_camera_tween.custom_step(delta)
	if _stroll_tween != null and _stroll_tween.is_valid():
		_stroll_tween.custom_step(delta)
	if follower != null and _stroll_tween != null and _stroll_tween.is_valid():
		camera.position = follower.position.clamp(map_bounds.position, map_bounds.end)
