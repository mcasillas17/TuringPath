extends SceneTree

## Build-time asset baker for Turing Path:
##   godot --headless --script res://tools/bake_atlases.gd
## Generates res://data/content_registry.tres and optional baked sprite atlases.
const Registry := preload("res://data/content_registry.gd")
const ThemeBuilder := preload("res://theme/turing_theme.gd")
const FieldArt := preload("res://game/field_art.gd")
const FetchArt := preload("res://game/fetch_art.gd")
const RingArt := preload("res://game/ring_art.gd")
const TrailArt := preload("res://game/trail_art.gd")
const FinishArt := preload("res://game/finish_art.gd")
const Waymark := preload("res://journey/waymark.gd")

const REGISTRY_OUT := "res://data/content_registry.tres"
const THEME_OUT := "res://theme/turing_theme.tres"

func _initialize() -> void:
	var reg := Registry.build_default()
	var errors := reg.validate()
	if not errors.is_empty():
		for msg: String in errors:
			printerr("VALIDATION ERROR: ", msg)
		quit(1)
		return
	var err := ResourceSaver.save(reg, REGISTRY_OUT)
	if err != OK:
		printerr("Failed to save ", REGISTRY_OUT, ": ", error_string(err))
		quit(1)
		return
	var ui_theme := ThemeBuilder.build()
	err = ResourceSaver.save(ui_theme, THEME_OUT)
	if err != OK:
		printerr("Failed to save ", THEME_OUT, ": ", error_string(err))
		quit(1)
		return
	var args := OS.get_cmdline_user_args()
	if "--bake-props" in args:
		var out_dir := "res://art/baked"
		DirAccess.make_dir_recursive_absolute(out_dir)
		var sprites := _collect_prop_textures()
		var cols := 8
		var cell := 41
		var rows := ceili(float(sprites.size()) / cols)
		var sheet := Image.create_empty(cols * cell, rows * cell, false, Image.FORMAT_RGBA8)
		var frames := SpriteFrames.new()
		for i in sprites.size():
			var entry: Array = sprites[i]
			var anim_name: StringName = StringName(entry[0])
			var tex: Texture2D = entry[1]
			var src := tex.get_image()
			var dst_x := (i % cols) * cell + floori((cell - src.get_width()) * 0.5)
			var dst_y := floori(float(i) / cols) * cell + floori((cell - src.get_height()) * 0.5)
			sheet.blit_rect(src, Rect2i(Vector2i.ZERO, src.get_size()), Vector2i(dst_x, dst_y))
			if not frames.has_animation(anim_name):
				frames.add_animation(anim_name)
		var png_path := out_dir.path_join("props_atlas.png")
		sheet.save_png(png_path)
		print("Baked %d props into %s" % [sprites.size(), png_path])
	print("Saved validated ContentRegistry (%d places, %d bandanas, %d landmarks, %d lessons, %d areas) -> %s" % [
		reg.places.size(), reg.bandanas.size(), reg.landmarks.size(), reg.lessons.size(), reg.areas.size(), REGISTRY_OUT
	])
	quit(0)

static func _collect_prop_textures() -> Array:
	var out := []
	for kind: String in ["pen", "sheep", "dog", "penned", "rock", "blue", "green", "gate", "gate_open", "plate", "plate_on", "tunnel_a", "tunnel_b", "mud", "dash", "diagonal", "bark", "ice1", "ice2", "ice3", "hole", "dig", "pit", "bone", "hoop", "scooter", "bike", "sign"]:
		out.append([kind, FieldArt.icon(kind)])
	for style in 6:
		out.append(["ball_%d" % style, FetchArt.ball(style, 0)])
	for rank in 3:
		out.append(["ring_%d" % rank, RingArt.ring(rank)])
	for count in 4:
		out.append(["tower_%d" % count, RingArt.tower(count)])
	out.append(["flag_0", FinishArt.flag(0)])
	for state: String in ["here", "done", "later"]:
		out.append(["waymark_%s" % state, Waymark.button(state)])
	return out
