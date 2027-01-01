@tool
class_name PlaceBackdrop
extends RefCounted
## Each panel is a full portrait. Crop to fill, keeping the skyline high
## for the map, level header and postcard snapshots.
const Catalog := preload("res://core/catalog.gd")
const ORDER := ["park","redmond","kirkland","seattle","alki","orchard","snow","xochimilco","san_angel","museo","ajusco","marquesa","coyoacan","bainbridge","orcas","sky"]
const MAX_SHEETS := 2
const MAX_CACHED_SHEETS := MAX_SHEETS
static var _home: Texture2D
static var sheets := {}
static var _order: Array[int] = []
static var _pending_loads: Dictionary[String, bool] = {}

static func name_of(place: String) -> String:
	return Catalog.PLACES.get(place,place.capitalize())

static func _home_texture() -> Texture2D:
	if _home == null:
		_home = load("res://art/marymoor-route.png")
	return _home

static func atlas_path_for(place: String) -> String:
	var i := ORDER.find(place)
	if i < 0:
		return ""
	return "res://art/trails-%d.png" % (i >> 2)

static func preload_async(path: String) -> void:
	# The dummy texture backend gains nothing from parallel GPU uploads.
	if DisplayServer.get_name() == "headless" or path.is_empty() or _pending_loads.has(path):
		return
	if ResourceLoader.has_cached(path) or not ResourceLoader.exists(path):
		return
	if ResourceLoader.load_threaded_request(path, "Texture2D") == OK:
		_pending_loads[path] = true

static func preload_place_async(place: String) -> void:
	preload_async(atlas_path_for(place))

static func load_texture(path: String) -> Texture2D:
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	if _pending_loads.has(path):
		_pending_loads.erase(path)
		var loaded := ResourceLoader.load_threaded_get(path) as Texture2D
		if loaded != null:
			return loaded
	return load(path) as Texture2D

static func clear_cache() -> void:
	# Godot keeps each successful request alive until it is collected, even
	# when the player never visits that chart. Drain these only at teardown.
	for path: String in _pending_loads:
		ResourceLoader.load_threaded_get(path)
	sheets.clear()
	_order.clear()
	_pending_loads.clear()
	_home = null

static func cached_sheet_count() -> int:
	return sheets.size()

static func _touch_atlas(atlas: int) -> Texture2D:
	if sheets.has(atlas):
		_order.erase(atlas)
		_order.append(atlas)
		return sheets[atlas]
	var path := "res://art/trails-%d.png" % atlas
	var tex := load_texture(path)
	if tex == null:
		return null
	while _order.size() >= MAX_CACHED_SHEETS:
		var oldest: int = _order.pop_front()
		sheets.erase(oldest)
	sheets[atlas] = tex
	_order.append(atlas)
	return tex

static func backdrop(canvas: CanvasItem, rect: Rect2, place: String, anchor := 0.35, clip := Rect2()) -> void:
	if rect.size.x <= 0 or rect.size.y <= 0:
		return
	var i := ORDER.find(place)
	var atlas := i >> 2
	var panel := i % 4
	var texture: Texture2D
	var count := 3
	if i >= 0:
		var sheet := _touch_atlas(atlas)
		if sheet != null:
			texture = sheet
			count = 4
		else:
			texture = _home_texture()
			panel = 2
	else:
		texture = _home_texture()
		panel = 0
	var full := texture.get_size() / Vector2(count,1)
	var region := full - Vector2(8,4)
	var src := rect.size / maxf(rect.size.x / region.x,rect.size.y / region.y)
	var offset := Vector2(full.x*panel+4,2) + (region-src)*Vector2(0.5,anchor)
	if clip.has_area():
		var dst := rect.intersection(clip)
		if not dst.has_area():
			return
		var scale_uv := src / rect.size
		var uv := Rect2(offset + (dst.position - rect.position) * scale_uv, dst.size * scale_uv)
		canvas.draw_texture_rect_region(texture, dst, uv)
		return
	canvas.draw_texture_rect_region(texture, rect, Rect2(offset,src))
