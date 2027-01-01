extends Node

## Coordinates offline-first persistence, optional Supabase Auth + cloud sync,
## and platform game achievements (Google Play Games v2 / Game Center).
## Zero credentials are hardcoded: supply values via `connected_play.json` or
## environment variables.

const Achievements := preload("res://core/achievements.gd")
const SyncMerge := preload("res://core/sync_merge.gd")
const Designs := preload("res://core/designs.gd")
const PlatformGames := preload("res://services/platform_games.gd")
const SupabaseClient := preload("res://services/supabase_client.gd")

const CONFIG_PATH := "res://connected_play.json"
const SESSION_SECRET_KEY := "supabase_session_v2"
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
var privacy_url := ""
var account_deletion_url := ""
var apple_sign_in := false
var provider_achievement_ids: Dictionary = Achievements.default_provider_ids()

var user_id := ""
var user_email := ""
var auth_provider := ""
var _access_token := ""
var _refresh_token := ""
var _expires_at := 0
var _pending_nonce_raw := ""
var _pending_provider := ""
var _pgs_pending_user := ""
var _pgs_bound_for_user := ""
var _sync_state_valid := true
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
	platform_games.apple_id_token_received.connect(_on_apple_id_token_received)

func _load_runtime_config() -> void:
	# A writable per-user configuration must never redirect credentials.
	var cfg := {}
	if FileAccess.file_exists(CONFIG_PATH):
		var json := JSON.new()
		if json.parse(FileAccess.get_file_as_string(CONFIG_PATH)) != OK or not (json.data is Dictionary):
			return
		cfg = json.data
	apple_sign_in = cfg.get("apple_sign_in", false) == true
	var url := str(cfg.get("supabase_url", OS.get_environment("TURING_SUPABASE_URL"))).strip_edges()
	var key := str(cfg.get("supabase_publishable_key", OS.get_environment("TURING_SUPABASE_PUBLISHABLE_KEY"))).strip_edges()
	client.configure(url, key)
	google_web_client_id = str(cfg.get("google_web_client_id", OS.get_environment("TURING_GOOGLE_WEB_CLIENT_ID"))).strip_edges()
	var priv := str(cfg.get("privacy_url", OS.get_environment("TURING_PRIVACY_URL"))).strip_edges()
	if SupabaseClient.is_https_url(priv):
		privacy_url = priv
	var del_url := str(cfg.get("account_deletion_url", OS.get_environment("TURING_ACCOUNT_DELETION_URL"))).strip_edges()
	if SupabaseClient.is_https_url(del_url):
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
					if target_map.has(ach_key) and src_map[ach_key] is String:
						target_map[ach_key] = src_map[ach_key].strip_edges()

func is_cloud_configured() -> bool:
	return _sync_state_valid and client.is_configured()

func can_sign_in_google() -> bool:
	return is_cloud_configured() and platform_games.supports_google_id_token() and \
		platform_games.supports_secure_storage() and \
		RegEx.create_from_string("^[0-9]+-[a-zA-Z0-9_-]+[.]apps[.]googleusercontent[.]com$").search(google_web_client_id) != null

func can_sign_in_apple() -> bool:
	return apple_sign_in and is_cloud_configured() and platform_games.supports_apple_id_token() and platform_games.supports_secure_storage()

func is_busy() -> bool:
	return auth_in_flight or sync_in_flight or delete_in_flight

func is_signed_in() -> bool:
	return not user_id.is_empty() and not _refresh_token.is_empty()

func platform_games_name() -> String:
	return "Game Center" if platform_games.provider_name() == "ios" else "Play Games"

func has_platform_games() -> bool:
	if platform_games == null or not platform_games.is_available():
		return false
	for value: String in provider_achievement_ids.get(platform_games.provider_name(), {}).values():
		if not value.is_empty():
			return true
	return false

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
		if not last_error.is_empty() or bool(sync_state.get("dirty", false)):
			return "Sync pending · " + label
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
	if book == null or profile == null or not is_platform_games_signed_in():
		return []
	var evaluated := Achievements.evaluate(book, profile, complete)
	return platform_games.sync_evaluated(evaluated, provider_achievement_ids, ach_cache_path)

func show_platform_achievements() -> void:
	if is_platform_games_signed_in():
		platform_games.show_achievements_ui()
	else:
		sign_in_platform_games()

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

func sign_in_with_google() -> void:
	if can_sign_in_google():
		_begin_sign_in("google")

func sign_in_with_apple() -> void:
	if can_sign_in_apple():
		_begin_sign_in("apple")

func _begin_sign_in(provider: String) -> void:
	if is_busy() or is_signed_in():
		return
	auth_in_flight = true
	last_error = ""
	_pending_provider = provider
	var nonce := SupabaseClient.generate_nonce_pair()
	_pending_nonce_raw = nonce.raw
	state_changed.emit()
	if provider == "apple":
		platform_games.request_apple_id_token(nonce.hashed)
	else:
		platform_games.request_google_id_token(google_web_client_id, nonce.hashed)

func _on_google_id_token_received(token: String, error: String) -> void:
	_complete_sign_in("google", token, "", error)

func _on_apple_id_token_received(token: String, code: String, error: String) -> void:
	_complete_sign_in("apple", token, code, error)

func _complete_sign_in(provider: String, token: String, code: String, error: String) -> void:
	# Ignore duplicate, out-of-order or unsolicited native callbacks.
	if not auth_in_flight or provider != _pending_provider or _pending_nonce_raw.is_empty():
		return
	var raw_nonce := _pending_nonce_raw
	_pending_nonce_raw = ""
	_pending_provider = ""
	if not error.is_empty() or token.is_empty() or (provider == "apple" and code.is_empty()):
		_auth_failed("Sign-in cancelled or unavailable.")
		return
	var response := await client.sign_in_with_id_token(provider, token, raw_nonce)
	if not response.get("ok", false) or not _valid_session(response.get("data")):
		_auth_failed("Sign-in failed. Please try again.")
		return
	var data: Dictionary = response.data
	if provider == "apple":
		# The single-use code belongs on the server. Never save it on device.
		var stored := await client.invoke_function("register-apple", data.access_token, {"code": code})
		if not _function_succeeded(stored, "registered"):
			await client.sign_out(data.access_token)
			_auth_failed("Apple setup failed. Please sign in again.")
			return
	if not _apply_session_payload(data, provider):
		await client.sign_out(data.access_token)
		_auth_failed("Could not store your session securely.")
		return
	auth_in_flight = false
	state_changed.emit()
	sync_now()

func _auth_failed(message: String) -> void:
	auth_in_flight = false
	last_error = message
	state_changed.emit()

static func _function_succeeded(response: Dictionary, field: String) -> bool:
	var data: Variant = response.get("data")
	return response.get("ok", false) == true and data is Dictionary and data.get(field) == true

func sign_out() -> void:
	if is_busy() or not is_signed_in():
		return
	var old_token := _access_token
	_clear_session()
	last_error = ""
	state_changed.emit()
	if not old_token.is_empty() and is_cloud_configured():
		await client.sign_out(old_token)

func _owner_key() -> String:
	return (client.supabase_url + "/" + user_id).sha256_text()

func sync_now() -> bool:
	if is_busy() or not is_signed_in() or not is_cloud_configured():
		return false
	if _active_book == null or _active_profile == null:
		return false
	# A single local journal may only auto-sync with its original account.
	var owner := _owner_key()
	if sync_state.get("owner", owner) != owner:
		last_error = "This save belongs to a different account."
		state_changed.emit()
		return false
	sync_in_flight = true
	last_error = ""
	state_changed.emit()
	if not await _ensure_fresh_access_token():
		return _sync_failed(last_error)
	var snapshot := SyncMerge.build_local_snapshot(_active_book, _active_profile, sync_state)
	sync_state["owner"] = owner
	sync_state["dirty"] = true
	if not _save_sync_state():
		return _sync_failed("Could not save sync details on this device.")
	var response := await client.sync_player_state(_access_token, snapshot)
	if not response.get("ok", false):
		if response.get("status") == 401:
			_expires_at = 0
		return _sync_failed("Could not sync. Your save stays here.")
	var remote: Variant = response.get("data")
	if not SupabaseClient.is_snapshot(remote):
		return _sync_failed("Cloud data could not be read.")
	# A walk or profile edit can finish while the network request is pending.
	# Re-read the local state and queue a second upload if it changed.
	var latest := SyncMerge.build_local_snapshot(_active_book, _active_profile, sync_state)
	var changed := latest != snapshot
	var merged := SyncMerge.merge(latest, remote, _active_book.originals.size())
	var applied := SyncMerge.apply_merged_snapshot(_active_book, _active_profile, sync_state, merged)
	cloud_merged.emit(applied)
	if not _active_book.progress_error.is_empty():
		return _sync_failed("Could not save cloud progress here.")
	sync_state["dirty"] = changed
	sync_state["last_sync_at"] = int(Time.get_unix_time_from_system())
	if not _save_sync_state():
		return _sync_failed("Could not save sync details on this device.")
	last_sync_at = sync_state.last_sync_at
	sync_in_flight = false
	sync_achievements(_active_book, _active_profile, _active_complete)
	_maybe_bind_pgs_player()
	state_changed.emit()
	if changed:
		sync_now.call_deferred()
	return true

func _sync_failed(message: String) -> bool:
	last_error = message
	sync_in_flight = false
	sync_state["dirty"] = true
	state_changed.emit()
	return false

func delete_account(wipe_local: bool = false) -> void:
	if is_busy() or not is_signed_in() or not is_cloud_configured():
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
	if not _function_succeeded(resp, "deleted"):
		last_error = "Sign in with Apple again before deleting." if resp.get("status") == 409 else "Deletion failed. Please try again."
		account_deleted.emit(false, last_error)
		state_changed.emit()
		return

	if sync_state.get("owner") == _owner_key():
		sync_state.erase("owner")
		sync_state.erase("last_sync_at")
		_save_sync_state()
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
		last_error = "Could not refresh your session."
		if int(resp.get("status", 0)) in [400, 401]:
			_clear_session()
		return false
	var data: Variant = resp.get("data")
	if not _valid_session(data) or data.user.id != user_id or not _apply_session_payload(data, auth_provider):
		_clear_session()
		last_error = "Please sign in again."
		return false
	return true

static func _valid_session(data: Variant) -> bool:
	if not data is Dictionary or not data.get("user") is Dictionary:
		return false
	for token: Variant in [data.get("access_token"), data.get("refresh_token"), data.user.get("id")]:
		if not token is String or token.is_empty() or token.contains("\n") or token.contains("\r"):
			return false
	return data.get("expires_in", 3600) is float or data.get("expires_in", 3600) is int

func _apply_session_payload(data: Dictionary, provider: String) -> bool:
	# Persist only the rotating refresh token. Revalidate it after launch.
	var marker := SyncMerge.generate_uuid_v4()
	var raw := JSON.stringify({
		"marker": marker, "project": client.supabase_url, "user_id": data.user.id,
		"provider": provider, "refresh_token": data.refresh_token,
	})
	if not platform_games.supports_secure_storage() or not platform_games.write_secret(SESSION_SECRET_KEY, raw):
		return false
	# Match the secure item to this installation. An orphaned Keychain item
	# after uninstall or a failed secure deletion cannot restore a session.
	sync_state["session_marker"] = marker
	if not _save_sync_state():
		platform_games.delete_secret(SESSION_SECRET_KEY)
		sync_state.erase("session_marker")
		return false
	_access_token = data.access_token
	_refresh_token = data.refresh_token
	_expires_at = int(Time.get_unix_time_from_system()) + int(data.get("expires_in", 3600))
	user_id = data.user.id
	user_email = data.user.email if data.user.get("email") is String else ""
	auth_provider = provider
	last_sync_at = int(sync_state.get("last_sync_at", 0)) if sync_state.get("owner") == _owner_key() else 0
	return true

func _on_pgs_auth_changed(authenticated: bool) -> void:
	if authenticated:
		# The Play Games profile can change outside the app. Rebuild the
		# local cache from the current provider on every authentication.
		if FileAccess.file_exists(ach_cache_path):
			DirAccess.remove_absolute(ach_cache_path)
		platform_games.load_achievements(false)
		if _active_book != null and _active_profile != null:
			sync_achievements(_active_book, _active_profile, _active_complete)
		_maybe_bind_pgs_player()
	state_changed.emit()

func _on_pgs_achievements_loaded(items: Array) -> void:
	if not items.is_empty() and is_platform_games_signed_in():
		platform_games.hydrate_from_provider(items, provider_achievement_ids, ach_cache_path)
	if _active_book != null and _active_profile != null:
		sync_achievements(_active_book, _active_profile, _active_complete)

func _maybe_bind_pgs_player() -> void:
	if not is_signed_in() or not is_platform_games_signed_in() or not is_cloud_configured():
		return
	if is_busy() or not can_sign_in_google() or _pgs_bound_for_user == user_id or not _pgs_pending_user.is_empty() or sync_state.get("owner") != _owner_key():
		return
	_pgs_pending_user = user_id
	platform_games.request_server_auth_code(google_web_client_id, false)

func _on_pgs_server_auth_code(auth_code: String, error: String) -> void:
	var pending := _pgs_pending_user
	_pgs_pending_user = ""
	if pending.is_empty() or pending != user_id or auth_code.is_empty() or not error.is_empty() or not is_signed_in():
		return
	if _access_token.is_empty() or _expires_at <= int(Time.get_unix_time_from_system()) + 60:
		return
	var resp := await client.invoke_function("bind-pgs", _access_token, {"auth_code": auth_code})
	if _function_succeeded(resp, "pgs_bound") and user_id == pending:
		_pgs_bound_for_user = pending

func _load_sync_state() -> void:
	if FileAccess.file_exists(sync_state_path):
		var json := JSON.new()
		if json.parse(FileAccess.get_file_as_string(sync_state_path)) != OK or not json.data is Dictionary or not _valid_sync_state(json.data):
			_sync_state_valid = false
			last_error = "Sync details unavailable. Play offline."
			return
		sync_state = json.data
	SyncMerge.ensure_device_id(sync_state)

static func _valid_sync_state(data: Dictionary) -> bool:
	if not data.get("device_id") is String or data.device_id.is_empty():
		return false
	if not data.get("device_stats", {}) is Dictionary or not data.get("last_stat_totals", {}) is Dictionary:
		return false
	var buckets: Array = data.get("device_stats", {}).values()
	buckets.append(data.get("last_stat_totals", {}))
	for bucket: Variant in buckets:
		if not bucket is Dictionary:
			return false
		for n: Variant in bucket.values():
			if not SupabaseClient._nonnegative(n):
				return false
	return SupabaseClient._nonnegative(data.get("last_sync_at", 0))

func _save_sync_state() -> bool:
	return _sync_state_valid and _write_json_atomic(sync_state_path, sync_state)

func _load_session() -> void:
	# Never read or create the obsolete plaintext fallback.
	if FileAccess.file_exists(session_fallback_path):
		DirAccess.remove_absolute(session_fallback_path)
	if not is_cloud_configured() or not platform_games.supports_secure_storage():
		return
	platform_games.delete_secret("supabase_session_v1")
	var raw: String = platform_games.read_secret(SESSION_SECRET_KEY)
	var json := JSON.new()
	if raw.is_empty() or json.parse(raw) != OK or not json.data is Dictionary:
		return
	var data: Dictionary = json.data
	if not sync_state.has("session_marker") or data.get("marker") != sync_state.session_marker:
		return
	if data.get("project") != client.supabase_url:
		return
	if not ((data.get("provider") == "apple" and can_sign_in_apple()) or (data.get("provider") == "google" and can_sign_in_google())):
		return
	if not data.get("user_id") is String or not data.get("refresh_token") is String:
		return
	user_id = data.user_id
	auth_provider = data.provider
	_refresh_token = data.refresh_token

func _clear_session() -> void:
	user_id = ""
	user_email = ""
	auth_provider = ""
	_access_token = ""
	_refresh_token = ""
	_expires_at = 0
	_pgs_bound_for_user = ""
	sync_state.erase("session_marker")
	_save_sync_state()
	last_sync_at = 0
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

static func _write_json_atomic(path: String, data: Dictionary) -> bool:
	if DirAccess.make_dir_recursive_absolute(path.get_base_dir()) != OK:
		return false
	var temp := path + ".%d.tmp" % OS.get_process_id()
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(data, "  ") + "\n")
	file.flush()
	var err := file.get_error()
	file.close()
	return err == OK and DirAccess.rename_absolute(temp, path) == OK
