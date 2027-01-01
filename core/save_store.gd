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

const Catalog := preload("res://core/catalog.gd")
const SCHEMA_VERSION := 2
const RULES_VERSION := 1
const PROFILE_FILE := "profile_v2.json"

var folder: String = "user://"
var profile_path: String = "user://profile_v2.json"
var edits_folder: String
var trail_path: String
var last_error: String = ""
var _write_blocked := ""
var _last_contents := ""
var _has_trail := false
var _trail_extras := {}
var _needs_upgrade := false
var _checked_trail := ""

var schema_version: int = SCHEMA_VERSION
var updated_at_utc: int = 0
var completed_layouts: Dictionary = {}
var optimal := {} # Local only. Never merged from another device.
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
	"favorite_updated_at": 0,
	"updated_at_utc": 0
}
var local_data: Dictionary = {
	"has_walk": false,
	"last_walk": 0,
	"next_walk": 0,
	"playing": false,
	"sound": true,
	"ambient_motion": true,
	"travel_motion": true
}

func _init(save_folder: String = "user://", file_name: String = PROFILE_FILE) -> void:
	folder = save_folder
	edits_folder = folder
	trail_path = folder.path_join("trail.cfg")
	profile_path = folder.path_join(file_name)

## A complete v2 file is authoritative. Legacy files remain readable by an
## older build and are recovery sources if the primary file cannot be read.
func load_or_migrate(legacy_edits_folder: String = "", legacy_trail_cfg: String = "") -> bool:
	edits_folder = legacy_edits_folder if not legacy_edits_folder.is_empty() else folder
	trail_path = legacy_trail_cfg if not legacy_trail_cfg.is_empty() else folder.path_join("trail.cfg")
	last_error = ""
	var loaded := false
	if FileAccess.file_exists(profile_path):
		var raw := FileAccess.get_file_as_string(profile_path)
		loaded = _load_v2(raw)
		if loaded and not _needs_upgrade:
			return true
		# Also preserve the original of any early v2 profile before filling
		# in fields omitted by that importer.
		if _write_blocked.is_empty():
			_backup_input(profile_path)
	var previous := to_dict() if loaded else {}
	var migrated := _import_legacy_progress(edits_folder.path_join("progress.json"))
	migrated = _import_legacy_wardrobe(edits_folder.path_join("wardrobe.json")) or migrated
	migrated = _import_legacy_trail_cfg(trail_path) or migrated
	if loaded and migrated:
		# A trial v2 profile may already have richer memories, stats and
		# Daily Walk records than the last journal written by an old build.
		merge_remote(previous)
	if migrated or loaded:
		return save().is_empty()
	return false

func _backup_input(path: String) -> void:
	var backup := path + ".%d-%d.bak" % [Time.get_unix_time_from_system(), Time.get_ticks_usec()]
	if FileAccess.file_exists(backup) or DirAccess.copy_absolute(path, backup) != OK:
		_write_blocked = "Couldn’t back up " + path.get_file() + "."
		last_error = _write_blocked
	elif path == profile_path:
		_last_contents = FileAccess.get_file_as_string(path)

## Consecutive saves from two playtest windows must retain each other's wins.
## Skip parsing our own output, including any unsaved Daily Walk snapshot.
func refresh() -> void:
	if not FileAccess.file_exists(profile_path) or not _write_blocked.is_empty():
		return
	var raw := FileAccess.get_file_as_string(profile_path)
	if raw != _last_contents and not _load_v2(raw) and _write_blocked.is_empty():
		_backup_input(profile_path)

func _load_v2(raw: String) -> bool:
	var json := JSON.new()
	last_error = "Couldn’t read saved profile."
	if json.parse(raw) != OK or not json.data is Dictionary:
		return false
	var data: Dictionary = json.data
	if data.get("schema_version") != SCHEMA_VERSION:
		if data.has("schema_version"):
			_write_blocked = "Unsupported profile version."
			last_error = _write_blocked
		return false
	if not data.get("completed_layouts") is Dictionary or not data.get("optimal", []) is Array:
		return false
	for field: String in ["daily_records", "memories", "discoveries", "stats", "profile", "local", "trail_extras"]:
		if not data.get(field, {}) is Dictionary:
			return false
	for stamp: Variant in data.completed_layouts.values():
		if not Catalog.whole(stamp):
			return false
	for rec: Variant in data.get("daily_records", {}).values():
		if not rec is Dictionary or not Catalog.whole(rec.get("best_moves")):
			return false
		if rec.has("board"):
			rec.board = Catalog.decode(rec.board)
			if rec.board.is_empty():
				rec.erase("board")
		rec.best_moves = int(rec.best_moves)
		if rec.has("limit") and Catalog.whole(rec.limit):
			rec.limit = int(rec.limit)
	for entry: Variant in data.get("memories", {}).values():
		if not entry is Dictionary or not Catalog.whole(entry.get("walk")):
			return false
		entry.walk = int(entry.walk)
	for field: String in ["discoveries", "stats"]:
		for key: String in data.get(field, {}):
			if not Catalog.whole(data[field][key]):
				return false
			data[field][key] = int(data[field][key])
	for section: Variant in data.get("trail_extras", {}).values():
		if not section is Dictionary:
			return false
	for fields: Array in [["profile", profile_data], ["local", local_data]]:
		var src: Dictionary = data.get(fields[0], {})
		var dest: Dictionary = fields[1]
		for k: String in dest:
			if not src.has(k):
				continue
			if dest[k] is int:
				if not Catalog.whole(src[k]):
					return false
				src[k] = int(src[k])
			elif typeof(src[k]) != typeof(dest[k]):
				return false
	if not Catalog.whole(data.get("updated_at_utc", 0)):
		return false
	updated_at_utc = int(data.get("updated_at_utc", 0))
	for key: String in data.completed_layouts:
		completed_layouts[key] = int(data.completed_layouts[key])
		_won_slots[key.get_slice(":", 0).to_int() - 1] = true
	_import_optimal(data.get("optimal", []))
	daily_records = data.get("daily_records", {})
	memories = data.get("memories", {})
	discoveries = data.get("discoveries", {})
	stats.merge(data.get("stats", {}), true)
	profile_data.merge(data.get("profile", {}), true)
	local_data.merge(data.get("local", {}), true)
	_trail_extras = data.get("trail_extras", {})
	_has_trail = data.get("has_trail", false) == true
	# Early v2 builds omitted local seals and journal-only fields.
	_needs_upgrade = not data.has("optimal") or not data.has("trail_extras")
	if _needs_upgrade:
		local_data.has_walk = local_data.playing or local_data.last_walk > 0 or local_data.next_walk > 0
	_last_contents = raw
	last_error = ""
	return true

func _import_optimal(keys: Array) -> void:
	for key: Variant in keys:
		if key is String and completed_layouts.has(key):
			optimal[key] = true

func _import_legacy_progress(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary or not json.data.get("completed") is Array:
		_backup_input(path)
		return false
	var now := int(Time.get_unix_time_from_system())
	for key: Variant in json.data.completed:
		if key is String:
			if not completed_layouts.has(key):
				completed_layouts[key] = now
			_won_slots[key.get_slice(":", 0).to_int() - 1] = true
	if json.data.get("optimal") is Array:
		_import_optimal(json.data.optimal)
	return true

func _import_legacy_wardrobe(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		_backup_input(path)
		return false
	var fav: Variant = json.data.get("favorite")
	if fav is String and not fav.is_empty():
		profile_data["favorite_bandana"] = fav
	var stamp: Variant = json.data.get("favorite_updated_at")
	if Catalog.whole(stamp):
		profile_data.favorite_updated_at = maxi(0, int(stamp))
	return true

func _import_legacy_trail_cfg(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return false
	_checked_trail = path
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		_backup_input(path)
		return false
	capture_trail(cfg)
	return true

## ConfigFile is the in-memory view used by the journey and cloud adapter.
## Keep extension sections (replays, achievements, memory times, settings)
## alongside the typed fields, without storing a second copy of the journal.
const LOCAL_FIELDS := {
	"walk": {"last": "last_walk", "next": "next_walk", "playing": "playing"},
	"audio": {"effects": "sound"},
	"motion": {"ambient": "ambient_motion", "travel": "travel_motion"}
}
const PLAYER_FIELDS := {"name": "name", "avatar": "avatar", "portrait": "portrait", "updated_at": "updated_at_utc"}

func capture_trail(cfg: ConfigFile) -> void:
	_has_trail = true
	local_data.has_walk = cfg.has_section("walk")
	_trail_extras.clear()
	memories.clear()
	discoveries.clear()
	for section: String in cfg.get_sections():
		for key: String in cfg.get_section_keys(section):
			var value: Variant = cfg.get_value(section, key)
			if LOCAL_FIELDS.has(section) and LOCAL_FIELDS[section].has(key):
				var field: String = LOCAL_FIELDS[section][key]
				if typeof(value) == typeof(local_data[field]):
					local_data[field] = value
			elif section == "player" and PLAYER_FIELDS.has(key):
				var field: String = PLAYER_FIELDS[key]
				if typeof(value) == typeof(profile_data[field]):
					profile_data[field] = value
			elif section == "memories" and value is Dictionary and Catalog.whole(value.get("walk")):
				memories[key] = value.duplicate(true)
			elif section == "discoveries" and Catalog.whole(value):
				discoveries[key] = int(value)
			elif section == "stats" and stats.has(key) and Catalog.whole(value):
				stats[key] = int(value)
			elif section == "daily" and Catalog.whole(value) and value > 0:
				if not daily_records.has(key) or value < daily_records[key].best_moves:
					record_daily(key, int(value))
			elif section not in ["daily", "memories", "discoveries", "stats"]:
				if not _trail_extras.has(section):
					_trail_extras[section] = {}
				_trail_extras[section][key] = value
	updated_at_utc = int(Time.get_unix_time_from_system())
	profile_changed.emit()

func restore_trail(cfg: ConfigFile, path: String) -> void:
	trail_path = path
	if not _has_trail and _checked_trail != path and _import_legacy_trail_cfg(path):
		save()
	cfg.clear()
	for section: String in _trail_extras:
		for key: String in _trail_extras[section]:
			var value: Variant = _trail_extras[section][key]
			cfg.set_value(section, key, int(value) if Catalog.whole(value) else value)
	for section: String in LOCAL_FIELDS:
		if section == "walk" and not local_data.has_walk:
			continue
		for key: String in LOCAL_FIELDS[section]:
			cfg.set_value(section, key, local_data[LOCAL_FIELDS[section][key]])
	for key: String in PLAYER_FIELDS:
		if key == "portrait" and profile_data.portrait.is_empty():
			continue # Older journals only have an avatar index.
		cfg.set_value("player", key, profile_data[PLAYER_FIELDS[key]])
	for section: String in ["discoveries", "memories", "stats"]:
		var entries: Dictionary = get(section)
		for key: String in entries:
			cfg.set_value(section, key, entries[key])
	for key: String in daily_records:
		cfg.set_value("daily", key, int(daily_records[key].best_moves))

func save_trail(cfg: ConfigFile) -> String:
	refresh()
	capture_trail(cfg)
	if not save().is_empty():
		return last_error
	# Keep the journal readable on devices running an older build.
	var temp := trail_path + ".%d.tmp.cfg" % OS.get_process_id()
	var code := DirAccess.make_dir_recursive_absolute(trail_path.get_base_dir())
	if code == OK:
		code = cfg.save(temp)
	if code == OK:
		code = DirAccess.rename_absolute(temp, trail_path)
	if code != OK:
		last_error = error_string(code)
	return last_error

func has_slot(slot: int) -> bool:
	return _won_slots.has(slot)

func has_win(win_key: String) -> bool:
	return completed_layouts.has(win_key)

func record_win(slot: int, win_key: String, gold := false) -> bool:
	if gold and not optimal.has(win_key):
		optimal[win_key] = true
		if completed_layouts.has(win_key):
			updated_at_utc = int(Time.get_unix_time_from_system())
			progress_recorded.emit(slot, win_key)
			return true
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

func set_favorite_bandana(style: String, stamp := -1) -> void:
	profile_data["favorite_bandana"] = style
	updated_at_utc = int(Time.get_unix_time_from_system())
	profile_data.favorite_updated_at = updated_at_utc if stamp < 0 else stamp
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
		"optimal": optimal.keys(),
		"has_trail": _has_trail,
		"trail_extras": _trail_extras.duplicate(true),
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
				if daily_records.has(day) and daily_records[day].has("board"):
					daily_records[day].best_moves = r_best
				else:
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
	if not _write_blocked.is_empty():
		last_error = _write_blocked
		return last_error
	var raw := JSON.stringify(to_dict()) + "\n"
	last_error = _write_atomic(profile_path, raw)
	if last_error.is_empty():
		_last_contents = raw
	return last_error

static func _write_atomic(path: String, raw: String) -> String:
	var status := DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	if status != OK:
		return error_string(status)
	var temp := path + ".%d.tmp" % OS.get_process_id()
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return error_string(FileAccess.get_open_error())
	file.store_string(raw)
	file.flush()
	var write_error := file.get_error()
	file.close()
	if write_error != OK:
		return error_string(write_error)
	status = DirAccess.rename_absolute(temp, path)
	if status != OK:
		return error_string(status)
	return ""
