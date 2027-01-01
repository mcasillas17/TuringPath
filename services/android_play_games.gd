extends "res://services/platform_games.gd"

## Bridge to the Godot Android Plugin v2 singleton (`TuringAndroid`) with
## optional compatibility fallback for `GodotPlayGameServices`.

var _plugin: Object = null
var _plugin_name := ""
var _signed_in := false
var _initialized := false

func _init(injected_plugin: Object = null, injected_name: String = "") -> void:
	if injected_plugin != null:
		_plugin = injected_plugin
		_plugin_name = injected_name if not injected_name.is_empty() else "TuringAndroid"
	elif Engine.has_singleton("TuringAndroid"):
		_plugin = Engine.get_singleton("TuringAndroid")
		_plugin_name = "TuringAndroid"
	elif Engine.has_singleton("GodotPlayGameServices"):
		_plugin = Engine.get_singleton("GodotPlayGameServices")
		_plugin_name = "GodotPlayGameServices"
	if _plugin != null:
		_wire_signals()

func _wire_signals() -> void:
	if _plugin.has_signal("pgs_auth_changed"):
		_plugin.connect("pgs_auth_changed", _on_auth_changed)
	elif _plugin.has_signal("userAuthenticated"):
		_plugin.connect("userAuthenticated", _on_auth_changed)
	if _plugin.has_signal("pgs_server_auth_code"):
		_plugin.connect("pgs_server_auth_code", _on_server_auth_code)
	elif _plugin.has_signal("serverSideAccessRequested"):
		_plugin.connect("serverSideAccessRequested", func(code: String) -> void:
			_on_server_auth_code(code, "" if not code.is_empty() else "Empty auth code.")
		)
	if _plugin.has_signal("pgs_achievements_loaded"):
		_plugin.connect("pgs_achievements_loaded", _on_achievements_loaded)
	elif _plugin.has_signal("achievementsLoaded"):
		_plugin.connect("achievementsLoaded", _on_achievements_loaded)
	if _plugin.has_signal("google_id_token_result"):
		_plugin.connect("google_id_token_result", _on_google_id_token)

func provider_name() -> String:
	return "android"

func is_available() -> bool:
	return _plugin != null and _plugin.has_method("signIn") and _plugin.has_method("showAchievements")

func is_signed_in() -> bool:
	return _signed_in

func initialize() -> void:
	if _plugin == null or _initialized:
		return
	_initialized = true
	if _plugin.has_method("initialize"):
		_plugin.call("initialize")
	check_auth()

func check_auth() -> void:
	if _plugin == null:
		auth_changed.emit(false)
		return
	if _plugin.has_method("isAuthenticated"):
		_plugin.call("isAuthenticated")

func sign_in() -> void:
	if _plugin == null:
		auth_changed.emit(false)
		return
	if _plugin.has_method("signIn"):
		_plugin.call("signIn")

func unlock(provider_achievement_id: String) -> void:
	if _plugin == null or provider_achievement_id.is_empty():
		return
	if _plugin.has_method("unlockAchievement"):
		_plugin.call("unlockAchievement", provider_achievement_id)

func set_steps(provider_achievement_id: String, steps: int) -> void:
	if _plugin == null or provider_achievement_id.is_empty() or steps <= 0:
		return
	if _plugin.has_method("setAchievementSteps"):
		_plugin.call("setAchievementSteps", provider_achievement_id, steps)

func load_achievements(force_reload: bool = false) -> void:
	if _plugin == null:
		achievements_loaded.emit([])
		return
	if _plugin.has_method("loadAchievements"):
		_plugin.call("loadAchievements", force_reload)

func show_achievements_ui() -> void:
	if _plugin == null:
		return
	if not _signed_in:
		sign_in()
		return
	if _plugin.has_method("showAchievements"):
		_plugin.call("showAchievements")

func request_server_auth_code(web_client_id: String, force_refresh: bool = false) -> void:
	if _plugin == null or web_client_id.is_empty():
		server_auth_code_received.emit("", "Missing Google Web Client ID or Android plugin.")
		return
	if _plugin.has_method("requestServerSideAccess"):
		_plugin.call("requestServerSideAccess", web_client_id, force_refresh)
	else:
		server_auth_code_received.emit("", "Plugin does not expose requestServerSideAccess.")

func supports_google_id_token() -> bool:
	return _plugin != null and _plugin.has_method("signInWithGoogle") and _plugin.has_signal("google_id_token_result")

func request_google_id_token(web_client_id: String, hashed_nonce: String) -> void:
	if not supports_google_id_token() or web_client_id.is_empty():
		google_id_token_received.emit("", "Native Android Google Sign-In is not configured.")
		return
	_plugin.call("signInWithGoogle", web_client_id, hashed_nonce)

func supports_secure_storage() -> bool:
	return _plugin != null and _plugin.has_method("readSecret") and _plugin.has_method("writeSecret") and _plugin.has_method("deleteSecret")

func read_secret(key: String) -> String:
	if not supports_secure_storage() or key.is_empty():
		return ""
	return str(_plugin.call("readSecret", key))

func write_secret(key: String, value: String) -> bool:
	if not supports_secure_storage() or key.is_empty():
		return false
	return bool(_plugin.call("writeSecret", key, value))

func delete_secret(key: String) -> void:
	if _plugin != null and _plugin.has_method("deleteSecret") and not key.is_empty():
		_plugin.call("deleteSecret", key)

func _on_auth_changed(authenticated: bool) -> void:
	_signed_in = authenticated
	auth_changed.emit(authenticated)

func _on_server_auth_code(code: String, error: String) -> void:
	server_auth_code_received.emit(code, error)

func _on_achievements_loaded(payload_json: String) -> void:
	var parsed: Variant = JSON.parse_string(payload_json)
	if parsed is Array:
		achievements_loaded.emit(parsed)
	else:
		achievements_loaded.emit([])

func _on_google_id_token(id_token: String, error: String) -> void:
	google_id_token_received.emit(id_token, error)
