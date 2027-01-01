extends SceneTree

## Render 512x512 transparent circular medallion icons for Google Play Console
## achievements plus bulk-import CSV sheets into `tools/play_console/` (kept
## outside `art/` so icons are never bundled into the exported .pck).
##
## Usage:
##   /Applications/Godot.app/Contents/MacOS/Godot --headless --path . --script res://tools/package_achievement_icons.gd

const Achievements := preload("res://core/achievements.gd")
const Bandana := preload("res://game/bandana.gd")

const Icons := preload("res://journey/ui_icons.gd")
const Effects := preload("res://game/field_art.gd")
const Fetch := preload("res://game/fetch_art.gd")
const Transit := preload("res://game/journey_art.gd")
const Symbols := {
	"first_walk": "heart", "first_bandana": "scarf", "first_daily": "sun",
	"home_and_park": "home", "daily_7": "stamps", "tour_one": "map",
	"all_places": "region", "tour_two": "book", "shortest_paws": "check",
}
const OUT_DIR := "res://tools/play_console"
const ICON_DIR := "res://tools/play_console/icons"

const PALETTES := {
	"first_walk": ["116356", "a6e0c2", "ffd253", "home"],
	"first_bandana": ["195e54", "ffe198", "f86553", "park"],
	"first_daily": ["285990", "ffde99", "ffcc50", "alki"],
	"fetch_25": ["116356", "ffe97f", "f86553", "park"],
	"home_and_park": ["2a6357", "c4db58", "ffcc50", "redmond"],
	"dig_10": ["924933", "ffde99", "fff4d7", "orchard"],
	"herd_10": ["195e54", "a6e0c2", "fff4d7", "ajusco"],
	"agility_25": ["285990", "69d4e0", "ffcc50", "kirkland"],
	"daily_7": ["aa3540", "ffde99", "ffcc50", "seattle"],
	"mexico_bound": ["aa3540", "c4db58", "ffe198", "xochimilco"],
	"tour_one": ["103e3b", "67c675", "ffd253", "orchard"],
	"all_places": ["285990", "66cfe2", "ffd253", "bainbridge"],
	"tour_two": ["502d38", "f86553", "ffd253", "san_angel"],
	"all_bandanas": ["502d38", "ffde99", "f86553", "coyoacan"],
	"whole_trail": ["103e3b", "ffe97f", "ffcc50", "orcas"],
	"shortest_paws": ["282132", "69d4e0", "ffe97f", "museo"],
}

func _initialize() -> void:
	var err := DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ICON_DIR))
	if err != OK:
		printerr("Could not create icon directory: ", error_string(err))
		quit(1)
		return

	# Console CSVs are not translation tables. Keep generated files out of imports.
	_write_text(ProjectSettings.globalize_path(OUT_DIR.path_join(".gdignore")), "")
	# Crop before recoloring. Neck coordinates are relative to the first cel.
	var sheet := Image.load_from_file(ProjectSettings.globalize_path("res://art/turing-idle.png"))
	var base_dog := sheet.get_region(TuringIllustration.SEATED)
	var meta_lines := PackedStringArray()
	var icon_map_lines := PackedStringArray()
	var order := 10

	for entry: Dictionary in Achievements.ROSTER:
		var id: String = str(entry.id)
		var palette: Array = PALETTES.get(id, ["116356", "ffe198", "ffcc50", "home"])
		var icon := _render_medallion(id, base_dog, Color(palette[0]), Color(palette[1]), Color(palette[2]), str(palette[3]))
		var filename := id + ".png"
		var out_path := ProjectSettings.globalize_path(ICON_DIR.path_join(filename))
		var save_err := icon.save_png(out_path)
		if save_err != OK:
			printerr("Failed saving ", out_path, ": ", error_string(save_err))
			quit(1)
			return
		# Play Console bulk CSV import rejects commas inside Name/Description.
		var csv_name := str(entry.name).replace(",", "")
		var csv_desc := str(entry.description).replace(",", "")
		var inc_str := "True" if bool(entry.incremental) else "False"
		var steps_str := str(int(entry.target)) if bool(entry.incremental) else ""
		var state_str := "Hidden" if bool(entry.hidden) else "Revealed"
		meta_lines.append("%s,%s,%s,%s,%s,%d,%d" % [csv_name, csv_desc, inc_str, steps_str, state_str, int(entry.points), order])
		icon_map_lines.append("%s,%s" % [csv_name, filename])
		order += 10

	_write_text(ProjectSettings.globalize_path(OUT_DIR.path_join("AchievementsMetadata.csv")), "\n".join(meta_lines) + "\n")
	_write_text(ProjectSettings.globalize_path(OUT_DIR.path_join("AchievementsIconsMappings.csv")), "\n".join(icon_map_lines) + "\n")
	print("Generated ", Achievements.ROSTER.size(), " 512x512 achievement icons and Play Console CSVs in tools/play_console/")
	quit(0)

func _symbol(id: String) -> Texture2D:
	match id:
		"fetch_25": return Fetch.ball(0, 0)
		"dig_10": return Effects.icon("dig")
		"herd_10": return Effects.icon("sheep")
		"agility_25": return Effects.icon("hoop")
		"mexico_bound": return Transit.boat("xochimilco")
		"all_bandanas": return RingArtGenerator.tower(3)
		"whole_trail": return Transit.boat("orcas")
	return Icons.icon(Symbols[id])

func _render_medallion(id: String, base_dog: Image, bg: Color, ring: Color, accent: Color, bandana_style: String) -> Image:
	var dog := base_dog.duplicate() as Image
	var neck: Rect2i = Bandana.NECK[Vector2i.ZERO].grow(4)
	var scarf := Bandana.cloth(dog, neck, bandana_style).get_image()
	dog.blend_rect(scarf, Rect2i(Vector2i.ZERO, neck.size), neck.position)

	var canvas := Image.create_empty(128, 128, false, Image.FORMAT_RGBA8)
	canvas.fill(Color(0, 0, 0, 0))
	var center := Vector2(64.0, 64.0)
	var night := Color("282132")
	for y in 128:
		for x in 128:
			var d := Vector2(x + 0.5, y + 0.5).distance_to(center)
			if d > 61.5:
				continue
			if d > 58.5:
				canvas.set_pixel(x, y, night)
			elif d > 53.5:
				canvas.set_pixel(x, y, accent)
			elif d > 51.0:
				canvas.set_pixel(x, y, night)
			elif d > 44.0:
				canvas.set_pixel(x, y, ring)
			else:
				canvas.set_pixel(x, y, bg)

	# Four bright star glints inside the safe inner circle.
	for p: Vector2i in [Vector2i(26, 36), Vector2i(100, 34), Vector2i(24, 88), Vector2i(102, 86)]:
		for delta in range(-2, 3):
			canvas.set_pixel(p.x + delta, p.y, Color("fffce0"))
			canvas.set_pixel(p.x, p.y + delta, Color("fffce0"))

	# Keep the face large enough to recognize in a small circular notification.
	dog = dog.get_region(Rect2i(12, 0, 308, 308))
	dog.resize(92, 92, Image.INTERPOLATE_NEAREST)
	for y in 92:
		for x in 92:
			if Vector2(x - 45.5, y - 45.5).length() > 45.0:
				dog.set_pixel(x,y,Color.TRANSPARENT)
	canvas.blend_rect(dog, Rect2i(0, 0, 92, 92), Vector2i(18, 18))
	var stamp := Vector2i(93, 92)
	for y in range(-21,22):
		for x in range(-21,22):
			var radius := Vector2(x,y).length()
			if radius <= 21:
				canvas.set_pixelv(stamp + Vector2i(x,y), night if radius > 18.5 else Color("fff5d2"))
	var symbol := _symbol(id).get_image()
	symbol = symbol.get_region(symbol.get_used_rect())
	symbol.resize(27,27,Image.INTERPOLATE_NEAREST)
	canvas.blend_rect(symbol,Rect2i(0,0,27,27),stamp - Vector2i(13,13))
	# Re-mask outer border to stay crisp inside Google Play's circular toast crop.
	for y in 128:
		for x in 128:
			if Vector2(x + 0.5, y + 0.5).distance_to(center) > 61.5:
				canvas.set_pixel(x, y, Color(0, 0, 0, 0))
	canvas.resize(512, 512, Image.INTERPOLATE_NEAREST)
	return canvas

func _write_text(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file != null:
		file.store_string(text)
		file.close()
