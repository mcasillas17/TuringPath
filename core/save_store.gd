@tool
class_name SaveRepository
extends RefCounted

## Unified, schema-versioned, atomic player persistence layer with lossless
## migration from legacy trail.cfg + progress.json + wardrobe.json and
## CRDT-friendly merge semantics for future cross-device sync.
signal profile_changed
signal progress_recorded(slot: int, win_key: String)
signal wardrobe_changed(favorite: String)
signal daily_recorded(day: String, moves: int)

const SCHEMA_VERSION := 2
const RULES_VERSION := 1
const PROFILE_FILE := "profile_v2.json"

var folder: String = "user://"
var profile_path: String = "user://profile_v2.json"
var last_error: String = ""

var schema_version: int = SCHEMA_VERSION
var updated_at_utc: int = 0
var completed_layouts: Dictionary = {}
var _won_slots: Dictionary = {}
var daily_records: Dictionary = {}
var memories: Dictionary = {}
var discoveries: Dictionary = {}
var stats: Dictionary = {"balls": 0, "dig": 0, "pen": 0, "hoop": 0}
var profile_data: Dictionary = {
	"name": "",
	"portrait": "",
	"avatar": 0,
	"favorite_bandana": "auto",
	"updated_at_utc": 0
}
var local_data: Dictionary = {
	"last_walk": 0,
	"next_walk": 0,
	"playing": false,
	"sound": true,
	"ambient_motion": true,
	"travel_motion": true
}

func _init(save_folder: String = "user://", file_name: String = PROFILE_FILE) -> void:
	folder = save_folder
	profile_path = folder.path_join(file_name)

func load_or_migrate(legacy_edits_folder: String = "", legacy_trail_cfg: String = "") -> bool:
	last_error = ""
	if FileAccess.file_exists(profile_path):
		return _load_v2(profile_path)
	var migrated := false
	if not legacy_edits_folder.is_empty():
		migrated = _import_legacy_progress(legacy_edits_folder.path_join("progress.json")) or migrated
		migrated = _import_legacy_wardrobe(legacy_edits_folder.path_join("wardrobe.json")) or migrated
	if not legacy_trail_cfg.is_empty() and FileAccess.file_exists(legacy_trail_cfg):
		migrated = _import_legacy_trail_cfg(legacy_trail_cfg) or migrated
	if migrated:
		save()
	return migrated

func _load_v2(path: String) -> bool:
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		last_error = "Couldn’t read saved profile."
		return false
	var data: Dictionary = json.data
	schema_version = int(data.get("schema_version", SCHEMA_VERSION))
	updated_at_utc = int(data.get("updated_at_utc", 0))
	completed_layouts.clear()
	_won_slots.clear()
	var wins: Variant = data.get("completed_layouts", {})
	if wins is Dictionary:
		for key: Variant in wins:
			if key is String:
				completed_layouts[key] = int(wins[key])
				_won_slots[key.get_slice(":", 0).to_int() - 1] = true
	if data.get("daily_records") is Dictionary:
		daily_records = data.daily_records.duplicate(true)
	if data.get("memories") is Dictionary:
		memories = data.memories.duplicate(true)
	if data.get("discoveries") is Dictionary:
		discoveries = data.discoveries.duplicate(true)
	if data.get("stats") is Dictionary:
		for k: String in stats:
			stats[k] = int(data.stats.get(k, 0))
	if data.get("profile") is Dictionary:
		for k: String in profile_data:
			if data.profile.has(k):
				profile_data[k] = data.profile[k]
		profile_data["avatar"] = int(profile_data.get("avatar", 0))
		profile_data["updated_at_utc"] = int(profile_data.get("updated_at_utc", 0))
	if data.get("local") is Dictionary:
		for k: String in local_data:
			if data.local.has(k):
				local_data[k] = data.local[k]
		local_data["last_walk"] = int(local_data.get("last_walk", 0))
		local_data["next_walk"] = int(local_data.get("next_walk", 0))
	return true

func _import_legacy_progress(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary or not json.data.get("completed") is Array:
		return false
	var now := int(Time.get_unix_time_from_system())
	for key: Variant in json.data.completed:
		if key is String:
			if not completed_layouts.has(key):
				completed_layouts[key] = now
			_won_slots[key.get_slice(":", 0).to_int() - 1] = true
	return true

func _import_legacy_wardrobe(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		return false
	var fav: Variant = json.data.get("favorite")
	if fav is String and not fav.is_empty():
		profile_data["favorite_bandana"] = fav
	return true

func _import_legacy_trail_cfg(path: String) -> bool:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return false
	if cfg.has_section("walk"):
		local_data["last_walk"] = int(cfg.get_value("walk", "last", 0))
		local_data["next_walk"] = int(cfg.get_value("walk", "next", 0))
		local_data["playing"] = bool(cfg.get_value("walk", "playing", false))
	if cfg.has_section("audio"):
		local_data["sound"] = bool(cfg.get_value("audio", "effects", true))
	if cfg.has_section("motion"):
		local_data["ambient_motion"] = bool(cfg.get_value("motion", "ambient", true))
		local_data["travel_motion"] = bool(cfg.get_value("motion", "travel", true))
	if cfg.has_section("player"):
		profile_data["name"] = str(cfg.get_value("player", "name", ""))
		profile_data["avatar"] = int(cfg.get_value("player", "avatar", 0))
		profile_data["portrait"] = str(cfg.get_value("player", "portrait", ""))
	if cfg.has_section("discoveries"):
		for place_key: String in cfg.get_section_keys("discoveries"):
			discoveries[place_key] = int(cfg.get_value("discoveries", place_key, 0))
	if cfg.has_section("memories"):
		for place_key: String in cfg.get_section_keys("memories"):
			var entry: Variant = cfg.get_value("memories", place_key, {})
			if entry is Dictionary:
				memories[place_key] = entry.duplicate(true)
	if cfg.has_section("daily"):
		for day_key: String in cfg.get_section_keys("daily"):
			var best := int(cfg.get_value("daily", day_key, 0))
			if best > 0:
				daily_records[day_key] = {
					"best_moves": best,
					"puzzle_id": "daily:" + day_key,
					"rules_version": RULES_VERSION
				}
	if cfg.has_section("stats"):
		for k: String in stats:
			stats[k] = int(cfg.get_value("stats", k, 0))
	return true

func has_slot(slot: int) -> bool:
	return _won_slots.has(slot)

func has_win(win_key: String) -> bool:
	return completed_layouts.has(win_key)

func record_win(slot: int, win_key: String) -> bool:
	if completed_layouts.has(win_key):
		return false
	var now := int(Time.get_unix_time_from_system())
	completed_layouts[win_key] = now
	_won_slots[slot] = true
	updated_at_utc = now
	progress_recorded.emit(slot, win_key)
	return true

func record_daily(day: String, moves: int, course: Dictionary = {}, limit: int = 0) -> void:
	var existing: Dictionary = daily_records.get(day, {})
	var best: int = mini(int(existing.get("best_moves", moves)), moves)
	var rec := {
		"best_moves": best,
		"puzzle_id": "daily:" + day,
		"rules_version": RULES_VERSION
	}
	if not course.is_empty():
		rec["board"] = course.duplicate(true)
		rec["limit"] = limit
	elif existing.has("board"):
		rec["board"] = existing["board"]
		rec["limit"] = int(existing.get("limit", 0))
	daily_records[day] = rec
	updated_at_utc = int(Time.get_unix_time_from_system())
	daily_recorded.emit(day, best)

func set_favorite_bandana(style: String) -> void:
	profile_data["favorite_bandana"] = style
	profile_data["updated_at_utc"] = int(Time.get_unix_time_from_system())
	updated_at_utc = int(profile_data["updated_at_utc"])
	wardrobe_changed.emit(style)

func set_profile_identity(trail_name: String, portrait_id: String, avatar_index: int) -> void:
	profile_data["name"] = trail_name.strip_edges()
	profile_data["portrait"] = portrait_id
	profile_data["avatar"] = avatar_index
	profile_data["updated_at_utc"] = int(Time.get_unix_time_from_system())
	updated_at_utc = int(profile_data["updated_at_utc"])
	profile_changed.emit()

func record_memory(place: String, walk_number: int, style: String) -> void:
	if not memories.has(place):
		memories[place] = {"walk": walk_number, "style": style}
		updated_at_utc = int(Time.get_unix_time_from_system())

func record_discovery(place: String, visit: int) -> void:
	var prev := int(discoveries.get(place, 0))
	if visit > prev:
		discoveries[place] = visit
		updated_at_utc = int(Time.get_unix_time_from_system())

func add_stats(delta: Dictionary) -> void:
	for k: String in delta:
		if stats.has(k):
			stats[k] = int(stats[k]) + int(delta[k])
	updated_at_utc = int(Time.get_unix_time_from_system())

func to_dict() -> Dictionary:
	return {
		"schema_version": SCHEMA_VERSION,
		"updated_at_utc": updated_at_utc,
		"completed_layouts": completed_layouts.duplicate(),
		"daily_records": daily_records.duplicate(true),
		"memories": memories.duplicate(true),
		"discoveries": discoveries.duplicate(),
		"stats": stats.duplicate(),
		"profile": profile_data.duplicate(),
		"local": local_data.duplicate()
	}

## Deterministic offline-first cloud merge (Supabase Auth ready).
func merge_remote(remote: Dictionary) -> void:
	if remote.get("completed_layouts") is Dictionary:
		for key: Variant in remote.completed_layouts:
			if not key is String:
				continue
			var r_ts := int(remote.completed_layouts[key])
			if completed_layouts.has(key):
				completed_layouts[key] = mini(int(completed_layouts[key]), r_ts)
			else:
				completed_layouts[key] = r_ts
				_won_slots[key.get_slice(":", 0).to_int() - 1] = true
	if remote.get("daily_records") is Dictionary:
		for day: Variant in remote.daily_records:
			if not day is String or not remote.daily_records[day] is Dictionary:
				continue
			var r_rec: Dictionary = remote.daily_records[day]
			var r_best := int(r_rec.get("best_moves", 0))
			if r_best <= 0:
				continue
			if not daily_records.has(day) or r_best < int(daily_records[day].get("best_moves", r_best + 1)):
				daily_records[day] = r_rec.duplicate(true)
	if remote.get("discoveries") is Dictionary:
		for place: Variant in remote.discoveries:
			if place is String:
				discoveries[place] = maxi(int(discoveries.get(place, 0)), int(remote.discoveries[place]))
	if remote.get("memories") is Dictionary:
		for place: Variant in remote.memories:
			if place is String and not memories.has(place) and remote.memories[place] is Dictionary:
				memories[place] = remote.memories[place].duplicate(true)
	if remote.get("stats") is Dictionary:
		for k: String in stats:
			stats[k] = maxi(int(stats[k]), int(remote.stats.get(k, 0)))
	if remote.get("profile") is Dictionary:
		var r_prof: Dictionary = remote.profile
		if int(r_prof.get("updated_at_utc", 0)) > int(profile_data.get("updated_at_utc", 0)):
			for k: String in profile_data:
				if r_prof.has(k):
					profile_data[k] = r_prof[k]
	updated_at_utc = maxi(updated_at_utc, int(remote.get("updated_at_utc", 0)))
	profile_changed.emit()

func save() -> String:
	last_error = _write_atomic(profile_path, to_dict())
	return last_error

static func _write_atomic(path: String, data: Dictionary) -> String:
	var status := DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	if status != OK:
		return error_string(status)
	var temp := path + ".%d.tmp" % OS.get_process_id()
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return error_string(FileAccess.get_open_error())
	file.store_string(JSON.stringify(data, "  ") + "\n")
	file.flush()
	var write_error := file.get_error()
	file.close()
	if write_error != OK:
		return error_string(write_error)
	status = DirAccess.rename_absolute(temp, path)
	if status != OK:
		return error_string(status)
	return ""
