extends Node

## Pluggable platform capability bridge for safe areas, foldable cutouts,
## postcard saving/sharing, and future connected play (Game Center, Play Games,
## Supabase Auth / cloud sync) with clean offline defaults.
signal account_state_changed(signed_in: bool)

var _cloud_adapter: RefCounted = null
var _achievements_adapter: RefCounted = null

func display_safe_frame(window_size: Vector2) -> Dictionary:
	var frame := Rect2(Vector2.ZERO, window_size)
	var cutouts: Array[Rect2] = []
	if OS.has_feature("mobile"):
		var offset := Vector2(DisplayServer.window_get_position())
		var safe := Rect2(DisplayServer.get_display_safe_area())
		safe.position -= offset
		var clipped := frame.intersection(safe)
		if clipped.has_area():
			frame = clipped
		for hole: Rect2 in DisplayServer.get_display_cutouts():
			hole.position -= offset
			cutouts.append(hole)
	return {"frame": frame, "cutouts": cutouts}

func has_virtual_keyboard() -> bool:
	return DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD)

func save_postcard(image: Image, file_name: String) -> Dictionary:
	var folder := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
	if not folder.is_empty() and image.save_png(folder.path_join(file_name)) == OK:
		return {"ok": true, "message": "Saved to Pictures", "path": folder.path_join(file_name)}
	if OS.has_feature("mobile"):
		return {"ok": false, "message": "Use a screenshot to keep this card.", "path": ""}
	var path := "user://" + file_name
	if image.save_png(path) == OK:
		OS.shell_show_in_file_manager(ProjectSettings.globalize_path(path))
		return {"ok": true, "message": "Saved in Turing Path’s files", "path": path}
	return {"ok": false, "message": "Couldn’t save the postcard.", "path": ""}

func set_cloud_adapter(adapter: RefCounted) -> void:
	_cloud_adapter = adapter
	account_state_changed.emit(_cloud_adapter != null)

func set_achievements_adapter(adapter: RefCounted) -> void:
	_achievements_adapter = adapter

func is_cloud_connected() -> bool:
	return _cloud_adapter != null

func report_keepsake(keepsake_id: String, current_value: int, target_value: int) -> void:
	if _achievements_adapter != null and _achievements_adapter.has_method("report_keepsake"):
		_achievements_adapter.call("report_keepsake", keepsake_id, current_value, target_value)
