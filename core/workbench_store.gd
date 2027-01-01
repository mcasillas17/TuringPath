@tool
class_name WorkbenchStore
extends RefCounted

## Editor-only persistence for puzzle checkpoints, autosaved drafts,
## previous-save recovery, multi-window conflict snapshots, and workbench.json.
const Catalog := preload("res://core/catalog.gd")
const Solver := preload("res://core/solver.gd")
const MAX_LEVELS := 9999

var folder: String
var draft_folder: String
var _seen: Dictionary[String, String] = {}

func _init(checkpoint_folder: String, local_draft_folder: String) -> void:
	folder = checkpoint_folder
	draft_folder = local_draft_folder

func file_path(directory: String, prefix: String, index: int) -> String:
	return directory.path_join("%s_%03d.json" % [prefix, index + 1])

func load_directory(directory: String, drafts: bool, levels: Array, saved: Array, fresh_fn: Callable, on_slot_loaded := Callable()) -> int:
	var latest_draft := -1
	if not DirAccess.dir_exists_absolute(directory):
		return latest_draft
	var prefix := "draft_" if drafts else "level_"
	var latest_time := -1.0
	for name: String in DirAccess.get_files_at(directory):
		if not name.begins_with(prefix) or not name.ends_with(".json"):
			continue
		var slot := name.trim_prefix(prefix).trim_suffix(".json").to_int() - 1
		if slot < 0 or slot >= MAX_LEVELS or name != prefix + "%03d.json" % (slot + 1):
			continue
		var path := directory.path_join(name)
		var raw := FileAccess.get_file_as_string(path)
		_seen[path] = raw
		var data := Catalog.decode(JSON.parse_string(raw), drafts)
		if data.is_empty() or (not drafts and Solver.campaign_answer(slot, data).minimum < 0):
			push_warning("Ignoring invalid puzzle " + path)
			continue
		var stamp := float(data.get("_edited_at", 0.0))
		data.erase("_edited_at")
		while levels.size() <= slot:
			levels.append(fresh_fn.call(levels.size()))
			if drafts:
				saved.append({})
		levels[slot] = data
		if on_slot_loaded.is_valid():
			on_slot_loaded.call(slot)
		if drafts and data != saved[slot] and stamp >= latest_time:
			latest_time = stamp
			latest_draft = slot
	return latest_draft

func unchanged(path: String) -> bool:
	if FileAccess.file_exists(path):
		return _seen.get(path) == FileAccess.get_file_as_string(path)
	return not _seen.has(path)

func can_update(index: int) -> bool:
	return unchanged(file_path(draft_folder, "draft", index)) and unchanged(file_path(folder, "level", index)) and unchanged(file_path(draft_folder, "level", index))

func write_json(path: String, data: Dictionary) -> String:
	var status := DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	if status != OK:
		return error_string(status)
	var temp := path + ".%d.tmp" % OS.get_process_id()
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return error_string(FileAccess.get_open_error())
	var raw := JSON.stringify(data, "  ") + "\n"
	file.store_string(raw)
	file.flush()
	var write_error := file.get_error()
	file.close()
	if write_error != OK:
		return error_string(write_error)
	status = DirAccess.rename_absolute(temp, path)
	if status != OK:
		return error_string(status)
	_seen[path] = raw
	return ""

func remove_draft(index: int) -> String:
	var draft := file_path(draft_folder, "draft", index)
	if not FileAccess.file_exists(draft):
		return ""
	var result := DirAccess.remove_absolute(draft)
	if result == OK:
		_seen.erase(draft)
		return ""
	return error_string(result)

func has_previous(index: int) -> bool:
	return FileAccess.file_exists(file_path(draft_folder, "previous", index))

func read_previous(index: int) -> Dictionary:
	var path := file_path(draft_folder, "previous", index)
	if not FileAccess.file_exists(path):
		return {}
	return Catalog.decode(JSON.parse_string(FileAccess.get_file_as_string(path)))

func read_last_view(level_count: int) -> Dictionary:
	var path := draft_folder.path_join("workbench.json")
	if not FileAccess.file_exists(path):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		return {}
	var data: Dictionary = json.data
	if not Catalog.whole(data.get("level")) or data.level < 1 or data.level > level_count:
		return {}
	if data.get("mode") not in ["play", "editor"]:
		return {}
	return {"index": int(data.level) - 1, "editing": data.mode == "editor"}

func write_last_view(index: int, editing: bool) -> String:
	var path := draft_folder.path_join("workbench.json")
	return write_json(path, {"level": index + 1, "mode": "editor" if editing else "play"})
