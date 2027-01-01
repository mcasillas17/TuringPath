@tool
extends RefCounted
## Each panel is a full portrait. Crop to fill, keeping the skyline high
## for the map, level header and postcard snapshots.
const Catalog := preload("res://core/catalog.gd")
const ORDER := ["park","redmond","kirkland","seattle","alki","orchard","snow","xochimilco","san_angel","museo","ajusco","marquesa","coyoacan","bainbridge","orcas","sky"]
const MAX_SHEETS := 2
static var _home: Texture2D
static var sheets := {}
static var _order: Array[int] = []

static func name_of(place: String) -> String:
	return Catalog.PLACES.get(place,place.capitalize())

static func _home_texture() -> Texture2D:
	if _home == null:
		_home = load("res://art/marymoor-route.png")
	return _home

static func backdrop(canvas: CanvasItem, rect: Rect2, place: String, anchor := 0.35, clip := Rect2()) -> void:
	if rect.size.x <= 0 or rect.size.y <= 0:
		return
	var i := ORDER.find(place)
	var atlas := i >> 2
	var panel := i % 4
	var texture: Texture2D
	var count := 3
	if i >= 0:
		if not sheets.has(atlas):
			var path := "res://art/trails-%d.png" % atlas
			if ResourceLoader.exists(path):
				if _order.size() >= MAX_SHEETS:
					var oldest: int = _order.pop_front()
					sheets.erase(oldest)
				sheets[atlas] = load(path)
				_order.append(atlas)
		else:
			_order.erase(atlas)
			_order.append(atlas)
		if sheets.has(atlas):
			texture = sheets[atlas]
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
