@tool
class_name PlaceBackdrop
extends RefCounted
## Trails are portrait strips. City views are landscape quadrants, shared
## between story cards, walk headers and postcard snapshots.
const Catalog := preload("res://core/catalog.gd")
const ORDER := ["park","redmond","kirkland","seattle","alki","orchard","snow","xochimilco","san_angel","museo","ajusco","marquesa","coyoacan","bainbridge","orcas","sky"]
# These are camera views, not extra campaign stops. Keep the original
# chapter key for saves, music, stamps and the board surface.
const TRAIL_SHEETS := 4
const CITY_SHEETS := ["res://art/worlds/city-mexico.png","res://art/worlds/city-seattle.png"]
# Sheet, quadrant, horizontal crop anchor and short location.
const CITY := {
	"race":[0,0,0.50,"Reforma"],
	"reforma":[0,1,0.53,"Reforma"],
	"palace_photo":[0,2,0.50,"Bellas Artes"],
	"bellas_artes":[0,3,0.52,"Bellas Artes"],
	"pike_place":[1,0,0.60,"Pike Place"],
	"pier_57":[1,1,0.36,"Pier 57"],
	"king_street":[1,2,0.68,"King Street"],
	"kerry_park":[1,3,0.19,"Kerry Park"]
}
# One-based campaign numbers. Glass and steel and Westlake crossing
# keep their original downtown skyline. Never relocate an edited walk.
const SEATTLE_STOPS := {
	"king_street":[61,63,64,282,283,288,292,293,296,300,601,603,604,607,609,610,612,614,617],
	"pike_place":[65,69,284,285,291,295,297,605,611,613,616],
	"pier_57":[67,286,287,294,298,618],
	"kerry_park":[62,70,281,289,290,299,602,606,608,615,619,620]
}
const MAX_SHEETS := 2
const MAX_CACHED_SHEETS := MAX_SHEETS
static var _home: Texture2D
static var sheets := {}
static var _order: Array[int] = []

static func walk_scenery(level: Dictionary, number: int) -> String:
	if level.place=="seattle":
		for key: String in SEATTLE_STOPS:
			if number in SEATTLE_STOPS[key]:
				return key
	return level.get("scenery",level.place)

static func name_of(place: String) -> String:
	if place in CITY:
		return CITY[place][3]
	return Catalog.PLACES.get(place,place.capitalize())

static func _home_texture() -> Texture2D:
	if _home == null:
		_home = load("res://art/marymoor-route.png")
	return _home

static func atlas_path_for(place: String) -> String:
	if place in CITY:
		return CITY_SHEETS[CITY[place][0]]
	var i := ORDER.find(place)
	if i < 0:
		return ""
	return "res://art/trails-%d.png" % (i >> 2)

static func load_texture(path: String) -> Texture2D:
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D

static func clear_cache() -> void:
	sheets.clear()
	_order.clear()
	_home = null

static func cached_sheet_count() -> int:
	return sheets.size()

static func _touch_atlas(atlas: int) -> Texture2D:
	if sheets.has(atlas):
		_order.erase(atlas)
		_order.append(atlas)
		return sheets[atlas]
	var path: String = CITY_SHEETS[atlas-TRAIL_SHEETS] if atlas>=TRAIL_SHEETS else "res://art/trails-%d.png" % atlas
	var tex := load_texture(path)
	if tex == null:
		return null
	while _order.size() >= MAX_CACHED_SHEETS:
		var oldest: int = _order.pop_front()
		sheets.erase(oldest)
	sheets[atlas] = tex
	_order.append(atlas)
	return tex

static func backdrop(canvas: CanvasItem, rect: Rect2, place: String, anchor := 0.35, clip := Rect2(), side_margin := 0.0) -> Texture2D:
	if rect.size.x <= 0 or rect.size.y <= 0:
		return null
	var i := ORDER.find(place)
	var atlas := i >> 2
	var panel := i % 4
	var texture: Texture2D
	var layout := Vector2(3,1)
	var focus := Vector2(0.5,anchor)
	if place in CITY:
		var view: Array=CITY[place]
		texture=_touch_atlas(TRAIL_SHEETS+view[0])
		panel=view[1]
		layout=Vector2(2,2)
		focus.x=view[2]
	elif i>=0:
		texture=_touch_atlas(atlas)
		layout=Vector2(4,1)
	if texture==null:
		texture=_home_texture()
		panel=2 if i>=0 else 0
		layout=Vector2(3,1)
	if texture==null:
		return null
	var full := texture.get_size()/layout
	var inset := Vector2(4,4 if place in CITY else 2)
	var region := full-inset*2
	var origin := Vector2(panel%int(layout.x),floori(panel/layout.x))*full+inset
	# Keep fragments of the giant neon letters out of portrait crops.
	if place=="pike_place" and (rect.size.x<rect.size.y*1.1 or side_margin>0.0):
		origin.y+=region.y*0.45
		region.y*=0.55
	var src := rect.size/maxf(rect.size.x/region.x,rect.size.y/region.y)
	var offset := origin+(region-src)*focus
	# A tablet has room for a tall landmark to one side of the grid.
	if side_margin>=65 and place in CITY and place!="pike_place":
		var target := side_margin*0.5
		if place=="king_street":
			target=rect.size.x-target
		offset.x=origin.x+clampf(region.x*focus.x-src.x*target/rect.size.x,0.0,region.x-src.x)
	if clip.has_area():
		var dst := rect.intersection(clip)
		if not dst.has_area():
			return null
		var scale_uv := src / rect.size
		var uv := Rect2(offset + (dst.position - rect.position) * scale_uv, dst.size * scale_uv)
		canvas.draw_texture_rect_region(texture, dst, uv)
	else:
		canvas.draw_texture_rect_region(texture, rect, Rect2(offset,src))
	return texture
