extends SceneTree

## Render 512x512 transparent circular medallion icons for Google Play Console
## achievements plus bulk-import CSV sheets into `tools/play_console/` (kept
## outside `art/` so icons are never bundled into the exported .pck).
##
## Usage:
##   /Applications/Godot.app/Contents/MacOS/Godot --headless --path . --script res://tools/package_achievement_icons.gd

const Achievements := preload("res://core/achievements.gd")
const Bandana := preload("res://game/bandana.gd")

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

	var base_dog := Image.load_from_file("res://art/turing-idle.png")
	var meta_lines := PackedStringArray()
	var icon_map_lines := PackedStringArray()
	var order := 10

	for entry: Dictionary in Achievements.ROSTER:
		var id: String = str(entry.id)
		var palette: Array = PALETTES.get(id, ["116356", "ffe198", "ffcc50", "home"])
		var icon := _render_medallion(base_dog, Color(palette[0]), Color(palette[1]), Color(palette[2]), str(palette[3]))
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

func _render_medallion(base_dog: Image, bg: Color, ring: Color, accent: Color, bandana_style: String) -> Image:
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

	dog.resize(96, 96, Image.INTERPOLATE_NEAREST)
	canvas.blend_rect(dog, Rect2i(0, 0, 96, 96), Vector2i(16, 18))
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
