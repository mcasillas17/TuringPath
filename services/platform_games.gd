extends RefCounted

const Achievements := preload("res://core/achievements.gd")

signal auth_changed(signed_in: bool)
signal server_auth_code_received(auth_code: String, error: String)
signal achievements_loaded(items: Array)
signal apple_id_token_received(id_token: String, code: String, error: String)
signal google_id_token_received(id_token: String, error: String)

func provider_name() -> String:
	return "none"

func is_available() -> bool:
	return false

func is_signed_in() -> bool:
	return false

func initialize() -> void:
	pass

func check_auth() -> void:
	auth_changed.emit(false)

func sign_in() -> void:
	auth_changed.emit(false)

func unlock(_provider_achievement_id: String) -> void:
	pass

func set_steps(_provider_achievement_id: String, _steps: int) -> void:
	pass

func load_achievements(_force_reload: bool = false) -> void:
	achievements_loaded.emit([])

func show_achievements_ui() -> void:
	pass

func request_server_auth_code(_web_client_id: String, _force_refresh: bool = false) -> void:
	server_auth_code_received.emit("", "Platform Games Services unavailable.")

func supports_google_id_token() -> bool:
	return false

func request_google_id_token(_web_client_id: String, _hashed_nonce: String) -> void:
	google_id_token_received.emit("", "Native Google Sign-In unavailable on this platform.")

func supports_apple_id_token() -> bool:
	return false

func request_apple_id_token(_hashed_nonce: String) -> void:
	apple_id_token_received.emit("", "", "Sign in with Apple unavailable.")

func supports_secure_storage() -> bool:
	return false

func read_secret(_key: String) -> String:
	return ""

func write_secret(_key: String, _value: String) -> bool:
	return false

func delete_secret(_key: String) -> void:
	pass

static func create_default() -> RefCounted:
	var AndroidBackend := load("res://services/android_play_games.gd")
	var NullBackend := load("res://services/null_platform_games.gd")
	if OS.get_name() == "Android" and (Engine.has_singleton("TuringAndroid") or Engine.has_singleton("GodotPlayGameServices")):
		return AndroidBackend.new()
	if OS.get_name() == "iOS" and Engine.has_singleton("TuringApple"):
		var AppleBackend := load("res://services/apple_sign_in.gd")
		return AppleBackend.new(Engine.get_singleton("TuringApple"))
	return NullBackend.new()

static func load_sync_cache(cache_path: String) -> Dictionary:
	if not FileAccess.file_exists(cache_path):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(cache_path)) != OK or not (json.data is Dictionary):
		return {}
	return json.data

static func save_sync_cache(cache_path: String, data: Dictionary) -> void:
	var status := DirAccess.make_dir_recursive_absolute(cache_path.get_base_dir())
	if status != OK:
		return
	var temp := cache_path + ".%d.tmp" % OS.get_process_id()
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify(data, "  ") + "\n")
	file.flush()
	var err := file.get_error()
	file.close()
	if err == OK:
		DirAccess.rename_absolute(temp, cache_path)

## Hydrate high-water-mark cache from existing provider achievements (e.g. on a
## fresh install) so already-earned steps are not re-submitted redundantly.
func hydrate_from_provider(provider_items: Array, provider_ids: Dictionary, cache_path: String = "user://ach_sync.json") -> void:
	var pname := provider_name()
	if pname == "none":
		return
	var mapping: Dictionary = provider_ids.get(pname, {})
	if mapping.is_empty():
		return
	var reverse := {}
	for internal_id: Variant in mapping:
		var ext_id: String = str(mapping[internal_id])
		if not ext_id.is_empty():
			reverse[ext_id] = str(internal_id)
	var cache := load_sync_cache(cache_path)
	var bucket: Dictionary = cache.get(pname, {})
	var changed := false
	for raw_item: Variant in provider_items:
		if not (raw_item is Dictionary):
			continue
		var item: Dictionary = raw_item
		var ext_id := str(item.get("achievement_id", item.get("id", "")))
		if not reverse.has(ext_id):
			continue
		var internal_id: String = reverse[ext_id]
		var prev: Dictionary = bucket.get(internal_id, {})
		var unlocked := bool(item.get("unlocked", false)) or int(item.get("state", -1)) == 0
		var steps := maxi(int(prev.get("steps", 0)), maxi(0, int(item.get("current_steps", item.get("steps", 0)))))
		var next_unlocked := bool(prev.get("unlocked", false)) or unlocked
		if steps != int(prev.get("steps", 0)) or next_unlocked != bool(prev.get("unlocked", false)):
			bucket[internal_id] = {"unlocked": next_unlocked, "steps": steps}
			changed = true
	if changed:
		cache[pname] = bucket
		save_sync_cache(cache_path, cache)

## Reconcile evaluated achievements against the provider using monotonic
## unlock/set_steps calls gated by the local high-water-mark cache.
func sync_evaluated(evaluated: Dictionary, provider_ids: Dictionary, cache_path: String = "user://ach_sync.json") -> Array[Dictionary]:
	var dispatched: Array[Dictionary] = []
	if not is_available() or not is_signed_in():
		return dispatched
	var pname := provider_name()
	var mapping: Dictionary = provider_ids.get(pname, {})
	if mapping.is_empty():
		return dispatched
	var cache := load_sync_cache(cache_path)
	var bucket: Dictionary = cache.get(pname, {})
	var ops := Achievements.diff_sync(evaluated, bucket)
	var dirty := false
	for op: Dictionary in ops:
		var internal_id: String = str(op.id)
		var ext_id: String = str(mapping.get(internal_id, ""))
		if ext_id.is_empty():
			continue
		if str(op.op) == "set_steps":
			var steps := int(op.steps)
			if steps > 0:
				set_steps(ext_id, steps)
				bucket[internal_id] = {"unlocked": bool(op.unlocked), "steps": steps}
				dispatched.append(op)
				dirty = true
		elif str(op.op) == "unlock":
			unlock(ext_id)
			bucket[internal_id] = {"unlocked": true, "steps": int(op.steps)}
			dispatched.append(op)
			dirty = true
	if dirty:
		cache[pname] = bucket
		save_sync_cache(cache_path, cache)
	return dispatched
