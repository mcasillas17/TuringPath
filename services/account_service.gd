extends Node

## Coordinates offline-first persistence, optional Supabase Auth + cloud sync,
## and platform game achievements (Google Play Games v2 / future Game Center).
## Zero credentials are hardcoded: supply values via `connected_play.json` or
## environment variables.

const Achievements := preload("res://core/achievements.gd")
const SyncMerge := preload("res://core/sync_merge.gd")
const Designs := preload("res://core/designs.gd")
const PlatformGames := preload("res://services/platform_games.gd")
const SupabaseClient := preload("res://services/supabase_client.gd")

const CONFIG_PATHS := ["user://connected_play.json", "res://connected_play.json"]
const SESSION_SECRET_KEY := "supabase_session_v1"
const DEFAULT_PRIVACY_URL := "https://turingpath.org/privacy"
const DEFAULT_DELETION_URL := "https://turingpath.org/account-deletion"
const RESUME_COOLDOWN_SEC := 30

signal state_changed
signal cloud_merged(result: Dictionary)
signal account_deleted(ok: bool, message: String)

var platform_games: RefCounted
var client: SupabaseClient
var sync_state_path := "user://sync_state.json"
var session_fallback_path := "user://account_session.json"
var ach_cache_path := "user://ach_sync.json"

var google_web_client_id := ""
var privacy_url := DEFAULT_PRIVACY_URL
var account_deletion_url := DEFAULT_DELETION_URL
var provider_achievement_ids: Dictionary = Achievements.default_provider_ids()

var user_id := ""
var user_email := ""
var auth_provider := ""
var _access_token := ""
var _refresh_token := ""
var _expires_at := 0
var _pending_nonce_raw := ""
var _pending_link_mode := false
var _pgs_bound_for_user := ""
var _last_resume_check := 0

var auth_in_flight := false
var sync_in_flight := false
var delete_in_flight := false
var last_sync_at := 0
var last_error := ""
var sync_state := {}

var _active_book: Designs = null
var _active_profile: ConfigFile = null
var _active_complete: Dictionary = {}

func _init(injected_games: RefCounted = null, injected_client: SupabaseClient = null) -> void:
	platform_games = injected_games if injected_games != null else PlatformGames.create_default()
	client = injected_client if injected_client != null else SupabaseClient.new()

func _ready() -> void:
	if client.get_parent() == null:
		add_child(client)
	_load_runtime_config()
	_load_sync_state()
	_load_session()
	platform_games.auth_changed.connect(_on_pgs_auth_changed)
	platform_games.achievements_loaded.connect(_on_pgs_achievements_loaded)
	platform_games.server_auth_code_received.connect(_on_pgs_server_auth_code)
	platform_games.google_id_token_received.connect(_on_google_id_token_received)

func _load_runtime_config() -> void:
	var cfg := {}
	for path: String in CONFIG_PATHS:
		if FileAccess.file_exists(path):
			var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
			if parsed is Dictionary:
				cfg = parsed
				break
	var url := str(cfg.get("supabase_url", OS.get_environment("TURING_SUPABASE_URL"))).strip_edges()
	var key := str(cfg.get("supabase_publishable_key", OS.get_environment("TURING_SUPABASE_PUBLISHABLE_KEY"))).strip_edges()
	client.configure(url, key)
	google_web_client_id = str(cfg.get("google_web_client_id", OS.get_environment("TURING_GOOGLE_WEB_CLIENT_ID"))).strip_edges()
	var priv := str(cfg.get("privacy_url", OS.get_environment("TURING_PRIVACY_URL"))).strip_edges()
	if priv.begins_with("https://"):
		privacy_url = priv
	var del_url := str(cfg.get("account_deletion_url", OS.get_environment("TURING_ACCOUNT_DELETION_URL"))).strip_edges()
	if del_url.begins_with("https://"):
		account_deletion_url = del_url
	var raw_ids: Variant = cfg.get("achievement_ids", {})
	if raw_ids is Dictionary:
		var ids_dict: Dictionary = raw_ids
		for provider_key: Variant in ids_dict:
			var pkey := str(provider_key)
			var table: Variant = ids_dict[provider_key]
			if table is Dictionary and provider_achievement_ids.has(pkey):
				var target_map: Dictionary = provider_achievement_ids[pkey]
				var src_map: Dictionary = table
				for ach_key: Variant in src_map:
					target_map[str(ach_key)] = str(src_map[ach_key])

func is_cloud_configured() -> bool:
	return client.is_configured()

func is_signed_in() -> bool:
	return not user_id.is_empty() and not _refresh_token.is_empty()

func has_platform_games() -> bool:
	return platform_games != null and platform_games.is_available()

func is_platform_games_signed_in() -> bool:
	return has_platform_games() and platform_games.is_signed_in()

func status_summary() -> String:
	if auth_in_flight:
		return "Signing in..."
	if delete_in_flight:
		return "Deleting account..."
	if sync_in_flight:
		return "Syncing..."
	if is_signed_in():
		var label := auth_provider.capitalize() if not auth_provider.is_empty() else "Cloud"
		return "Synced · " + label if last_sync_at > 0 else "Signed in · " + label
	return "Offline on this device"

func initialize_on_launch(book: Designs, profile: ConfigFile, complete: Dictionary) -> void:
	bind_game_state(book, profile, complete)
	if has_platform_games():
		platform_games.initialize()
	if is_signed_in() and is_cloud_configured():
		sync_now.call_deferred()

func bind_game_state(book: Designs, profile: ConfigFile, complete: Dictionary) -> void:
	_active_book = book
	_active_profile = profile
	_active_complete = complete

func notify_walk_completed(book: Designs, profile: ConfigFile, complete: Dictionary) -> void:
	bind_game_state(book, profile, complete)
	mark_dirty()
	sync_achievements(book, profile, complete)
	if is_signed_in() and is_cloud_configured() and not sync_in_flight:
		sync_now()

func mark_dirty() -> void:
	sync_state["dirty"] = true
	_save_sync_state()

func sync_achievements(book: Designs, profile: ConfigFile, complete: Dictionary) -> Array[Dictionary]:
	if book == null or profile == null:
		return []
	var evaluated := Achievements.evaluate(book, profile, complete)
	return platform_games.sync_evaluated(evaluated, provider_achievement_ids, ach_cache_path)

func show_platform_achievements() -> void:
	if has_platform_games():
		platform_games.show_achievements_ui()

func sign_in_platform_games() -> void:
	if has_platform_games():
		platform_games.sign_in()

func on_app_resumed(book: Designs, profile: ConfigFile, complete: Dictionary) -> void:
	bind_game_state(book, profile, complete)
	var now := int(Time.get_unix_time_from_system())
	if now - _last_resume_check < RESUME_COOLDOWN_SEC:
		return
	_last_resume_check = now
	if has_platform_games() and not platform_games.is_signed_in():
		platform_games.check_auth()
	if is_signed_in() and is_cloud_configured() and not sync_in_flight and not auth_in_flight:
		sync_now()

func sign_in_with_google(link_existing: bool = false) -> void:
	if auth_in_flight:
		return
	last_error = ""
	if not is_cloud_configured():
		last_error = "Cloud sign-in is not configured in this build."
		state_changed.emit()
		return
	if not platform_games.supports_google_id_token():
		last_error = "Native Google Sign-In requires the Android Gradle build."
		state_changed.emit()
		return
	if google_web_client_id.is_empty():
		last_error = "Google Web Client ID is not configured."
		state_changed.emit()
		return
	auth_in_flight = true
	_pending_link_mode = link_existing and is_signed_in()
	var nonce := SupabaseClient.generate_nonce_pair()
	_pending_nonce_raw = str(nonce.raw)
	state_changed.emit()
	platform_games.request_google_id_token(google_web_client_id, str(nonce.hashed))

func sign_in_with_apple_id_token(id_token: String, raw_nonce: String, link_existing: bool = false) -> void:
	if auth_in_flight or id_token.is_empty():
		return
	last_error = ""
	if not is_cloud_configured():
		last_error = "Cloud sign-in is not configured in this build."
		state_changed.emit()
		return
	auth_in_flight = true
	state_changed.emit()
	var link_jwt := ""
	if link_existing and is_signed_in():
		if await _ensure_fresh_access_token():
			link_jwt = _access_token
	var resp := await client.sign_in_with_id_token("apple", id_token, raw_nonce, "", link_jwt)
	_finish_auth_response(resp, "apple")

func sign_out() -> void:
	last_error = ""
	if not _access_token.is_empty() and is_cloud_configured():
		await client.sign_out(_access_token)
	_clear_session()
	state_changed.emit()

func sync_now() -> bool:
	if sync_in_flight or not is_signed_in() or not is_cloud_configured():
		return false
	if _active_book == null or _active_profile == null:
		return false
	sync_in_flight = true
	last_error = ""
	state_changed.emit()

	if not await _ensure_fresh_access_token():
		sync_in_flight = false
		state_changed.emit()
		return false

	var snapshot := SyncMerge.build_local_snapshot(_active_book, _active_profile, sync_state)
	_save_sync_state()
	var resp := await client.sync_player_state(_access_token, snapshot)
	sync_in_flight = false
	if not bool(resp.get("ok", false)):
		last_error = str(resp.get("error", "Cloud sync failed."))
		state_changed.emit()
		return false

	var remote_data: Variant = resp.get("data", {})
	if remote_data is Dictionary and not (remote_data as Dictionary).is_empty():
		var merged := SyncMerge.merge(snapshot, remote_data as Dictionary, _active_book.originals.size())
		var applied := SyncMerge.apply_merged_snapshot(_active_book, _active_profile, sync_state, merged)
		last_sync_at = int(Time.get_unix_time_from_system())
		sync_state["dirty"] = false
		sync_state["last_sync_at"] = last_sync_at
		_save_sync_state()
		cloud_merged.emit(applied)
		sync_achievements(_active_book, _active_profile, _active_complete)
	else:
		last_sync_at = int(Time.get_unix_time_from_system())
		sync_state["dirty"] = false
		sync_state["last_sync_at"] = last_sync_at
		_save_sync_state()
	_maybe_bind_pgs_player()
	state_changed.emit()
	return true

func delete_account(wipe_local: bool = false) -> void:
	if delete_in_flight or not is_signed_in() or not is_cloud_configured():
		return
	delete_in_flight = true
	last_error = ""
	state_changed.emit()

	if not await _ensure_fresh_access_token():
		delete_in_flight = false
		account_deleted.emit(false, last_error)
		state_changed.emit()
		return

	var resp := await client.invoke_function("delete-account", _access_token, {})
	delete_in_flight = false
	if not bool(resp.get("ok", false)):
		last_error = str(resp.get("error", "Could not delete account."))
		account_deleted.emit(false, last_error)
		state_changed.emit()
		return

	_clear_session()
	if wipe_local:
		_wipe_local_sync_files()
	account_deleted.emit(true, "Cloud account deleted.")
	state_changed.emit()

func _ensure_fresh_access_token() -> bool:
	var now := int(Time.get_unix_time_from_system())
	if not _access_token.is_empty() and _expires_at > now + 60:
		return true
	if _refresh_token.is_empty():
		last_error = "Please sign in again."
		return false
	var resp := await client.refresh_session(_refresh_token)
	if not bool(resp.get("ok", false)):
		last_error = str(resp.get("error", "Session expired. Please sign in again."))
		if int(resp.get("status", 0)) in [400, 401]:
			_clear_session()
		return false
	_apply_session_payload(resp.get("data", {}), auth_provider)
	return not _access_token.is_empty()

func _on_google_id_token_received(id_token: String, error: String) -> void:
	if id_token.is_empty():
		auth_in_flight = false
		_pending_nonce_raw = ""
		_pending_link_mode = false
		last_error = error if not error.is_empty() else "Sign-in cancelled."
		state_changed.emit()
		return
	var link_jwt := ""
	if _pending_link_mode and is_signed_in():
		if await _ensure_fresh_access_token():
			link_jwt = _access_token
	var nonce_raw := _pending_nonce_raw
	_pending_nonce_raw = ""
	_pending_link_mode = false
	var resp := await client.sign_in_with_id_token("google", id_token, nonce_raw, "", link_jwt)
	_finish_auth_response(resp, "google")

func _finish_auth_response(resp: Dictionary, provider: String) -> void:
	auth_in_flight = false
	if not bool(resp.get("ok", false)):
		last_error = str(resp.get("error", "Sign-in failed."))
		state_changed.emit()
		return
	_apply_session_payload(resp.get("data", {}), provider)
	last_error = ""
	state_changed.emit()
	sync_now()

func _apply_session_payload(data: Variant, fallback_provider: String) -> void:
	if not (data is Dictionary):
		return
	var payload: Dictionary = data
	_access_token = str(payload.get("access_token", _access_token))
	_refresh_token = str(payload.get("refresh_token", _refresh_token))
	var expires_in := int(payload.get("expires_in", 3600))
	_expires_at = int(payload.get("expires_at", int(Time.get_unix_time_from_system()) + expires_in))
	var user_obj: Variant = payload.get("user", {})
	if user_obj is Dictionary:
		var u: Dictionary = user_obj
		user_id = str(u.get("id", user_id))
		user_email = str(u.get("email", user_email))
		var meta: Variant = u.get("app_metadata", {})
		if meta is Dictionary:
			auth_provider = str((meta as Dictionary).get("provider", fallback_provider))
	if auth_provider.is_empty():
		auth_provider = fallback_provider
	_save_session()

func _on_pgs_auth_changed(authenticated: bool) -> void:
	if authenticated:
		platform_games.load_achievements(false)
		if _active_book != null and _active_profile != null:
			sync_achievements(_active_book, _active_profile, _active_complete)
		_maybe_bind_pgs_player()
	state_changed.emit()

func _on_pgs_achievements_loaded(items: Array) -> void:
	if not items.is_empty():
		platform_games.hydrate_from_provider(items, provider_achievement_ids, ach_cache_path)
	if _active_book != null and _active_profile != null:
		sync_achievements(_active_book, _active_profile, _active_complete)

func _maybe_bind_pgs_player() -> void:
	if not is_signed_in() or not is_platform_games_signed_in() or not is_cloud_configured():
		return
	if google_web_client_id.is_empty() or _pgs_bound_for_user == user_id:
		return
	platform_games.request_server_auth_code(google_web_client_id, false)

func _on_pgs_server_auth_code(auth_code: String, error: String) -> void:
	if auth_code.is_empty() or not error.is_empty() or not is_signed_in():
		return
	if not await _ensure_fresh_access_token():
		return
	var resp := await client.invoke_function("bind-pgs", _access_token, {"auth_code": auth_code})
	if bool(resp.get("ok", false)):
		_pgs_bound_for_user = user_id

func _load_sync_state() -> void:
	if FileAccess.file_exists(sync_state_path):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(sync_state_path))
		if parsed is Dictionary:
			sync_state = parsed
			last_sync_at = int(sync_state.get("last_sync_at", 0))
	SyncMerge.ensure_device_id(sync_state)

func _save_sync_state() -> void:
	_write_json_atomic(sync_state_path, sync_state)

func _load_session() -> void:
	var raw := ""
	if platform_games.supports_secure_storage():
		raw = platform_games.read_secret(SESSION_SECRET_KEY)
	elif FileAccess.file_exists(session_fallback_path):
		raw = FileAccess.get_file_as_string(session_fallback_path)
	if raw.is_empty():
		return
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		return
	var data: Dictionary = parsed
	user_id = str(data.get("user_id", ""))
	user_email = str(data.get("user_email", ""))
	auth_provider = str(data.get("auth_provider", ""))
	_refresh_token = str(data.get("refresh_token", ""))
	_access_token = str(data.get("access_token", ""))
	_expires_at = int(data.get("expires_at", 0))

func _save_session() -> void:
	var raw := JSON.stringify({
		"user_id": user_id,
		"user_email": user_email,
		"auth_provider": auth_provider,
		"refresh_token": _refresh_token,
		"access_token": _access_token,
		"expires_at": _expires_at,
	})
	if platform_games.supports_secure_storage():
		platform_games.write_secret(SESSION_SECRET_KEY, raw)
	else:
		_write_json_atomic(session_fallback_path, JSON.parse_string(raw))

func _clear_session() -> void:
	user_id = ""
	user_email = ""
	auth_provider = ""
	_access_token = ""
	_refresh_token = ""
	_expires_at = 0
	_pgs_bound_for_user = ""
	if platform_games.supports_secure_storage():
		platform_games.delete_secret(SESSION_SECRET_KEY)
	if FileAccess.file_exists(session_fallback_path):
		DirAccess.remove_absolute(session_fallback_path)

func _wipe_local_sync_files() -> void:
	for path: String in [sync_state_path, ach_cache_path]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	sync_state = {}
	last_sync_at = 0
	SyncMerge.ensure_device_id(sync_state)

static func _write_json_atomic(path: String, data: Dictionary) -> void:
	if DirAccess.make_dir_recursive_absolute(path.get_base_dir()) != OK:
		return
	var temp := path + ".%d.tmp" % OS.get_process_id()
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify(data, "  ") + "\n")
	file.flush()
	var err := file.get_error()
	file.close()
	if err == OK:
		DirAccess.rename_absolute(temp, path)
