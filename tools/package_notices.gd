extends SceneTree

## Copy the engine's own notices into the build alongside the type licenses.
func _initialize() -> void:
	var notices := FileAccess.open("res://art/type/Godot-notices.txt",FileAccess.WRITE)
	notices.store_line(Engine.get_license_text())
	for part: Dictionary in Engine.get_copyright_info():
		notices.store_line("\n"+part.name)
		for entry: Dictionary in part.parts:
			for owner: String in entry.copyright:
				notices.store_line(owner)
			notices.store_line(entry.license)
	var licenses := Engine.get_license_info()
	for label: String in licenses:
		notices.store_line("\n"+label+"\n"+licenses[label])
	notices.close()
	# Android masks the central 72 dp of a 108 dp canvas. Keep the portrait
	# inside that circle and extend its background all the way to the edge.
	var portrait := Image.load_from_file(ProjectSettings.globalize_path("res://art/app-icon.png"))
	portrait.resize(288,288,Image.INTERPOLATE_LANCZOS)
	var adaptive := Image.create_empty(432,432,false,Image.FORMAT_RGB8)
	adaptive.fill(Color("ff923c"))
	adaptive.blit_rect(portrait,Rect2i(0,0,288,288),Vector2i(72,72))
	adaptive.save_png("res://art/android-icon.png")
	quit()
