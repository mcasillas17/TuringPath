@tool
extends RefCounted
## Each panel is a full portrait. Crop to fill, keeping the skyline high
## for the map, level header and postcard snapshots.
const Catalog := preload("res://core/catalog.gd")
const HOME := preload("res://art/marymoor-route.png")
const ORDER := ["park","redmond","kirkland","seattle","alki","orchard","snow","xochimilco","san_angel","museo","ajusco","marquesa","coyoacan","bainbridge","orcas","sky"]
static var sheets := {}

static func name_of(place: String) -> String:
	return Catalog.PLACES.get(place,place.capitalize())

static func backdrop(canvas: CanvasItem, rect: Rect2, place: String, anchor := 0.35) -> void:
	if rect.size.x <= 0 or rect.size.y <= 0:
		return
	var i := ORDER.find(place)
	var atlas := i >> 2
	var panel := i % 4
	var texture: Texture2D = HOME
	var count := 3
	if i >= 0:
		if not sheets.has(atlas):
			var path := "res://art/trails-%d.png" % atlas
			if ResourceLoader.exists(path):
				sheets[atlas] = load(path)
		if sheets.has(atlas):
			texture = sheets[atlas]
			count = 4
		else:
			panel = 2
	else:
		panel = 0
	var full := texture.get_size() / Vector2(count,1)
	var region := full - Vector2(8,4)
	var src := rect.size / maxf(rect.size.x / region.x,rect.size.y / region.y)
	var offset := Vector2(full.x*panel+4,2) + (region-src)*Vector2(0.5,anchor)
	canvas.draw_texture_rect_region(texture, rect, Rect2(offset,src))
