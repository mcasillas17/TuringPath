extends "res://services/platform_games.gd"

## Sign in with Apple, Keychain and independently opted-in Game Center.
var _authorized := false
var _confirmed := {}
var _pending := {}
var _queued := {}
var _plugin: Object

func _init(plugin: Object) -> void:
	_plugin = plugin
	if supports_apple_id_token():
		_plugin.connect("apple_id_token_result", apple_id_token_received.emit)

	if is_available():
		_plugin.connect("games_ready", _on_games_ready)
		_plugin.connect("games_reported", _on_games_reported)

func provider_name() -> String:
	return "ios"

func is_available() -> bool:
	return _plugin != null and _plugin.has_signal("games_ready") and _plugin.has_signal("games_reported") and \
		_plugin.has_method("games_login") and _plugin.has_method("games_report") and \
		_plugin.has_method("games_show") and _plugin.has_method("games_active")

func is_signed_in() -> bool:
	return _authorized and _plugin.call("games_active")

func sign_in() -> void:
	if is_available():
		_plugin.call("games_login")

func check_auth() -> void:
	if _authorized and not is_signed_in():
		_on_games_ready(false, {})

func show_achievements_ui() -> void:
	if is_signed_in():
		_plugin.call("games_show")

func _on_games_ready(ok: bool, progress: Dictionary) -> void:
	_authorized = ok
	_confirmed = progress.duplicate() if ok else {}
	_pending.clear()
	_queued.clear()
	auth_changed.emit(is_signed_in())

# GameKit uses percentages and a single batch callback. Cache only acknowledged
# progress in memory for this player. Failed batches retry on the next sync.
func sync_evaluated(evaluated: Dictionary, provider_ids: Dictionary, _cache_path: String = "user://ach_sync.json") -> Array[Dictionary]:
	var changes: Array[Dictionary] = []
	if not is_signed_in():
		return changes
	var ids: Dictionary = provider_ids.get("ios", {})
	for op: Dictionary in Achievements.diff_sync(evaluated, {}):
		var key := str(ids.get(op.id, ""))
		if key.is_empty():
			continue
		var target := maxi(1, int(evaluated[op.id].target))
		var percent := clampf(100.0 * int(op.steps) / target, 0, 100)
		if percent <= maxf(_confirmed.get(key, 0), maxf(_pending.get(key, 0), _queued.get(key, 0))):
			continue
		_queued[key] = percent
		changes.append(op)
	_send_batch()
	return changes

func _send_batch() -> void:
	if _queued.is_empty() or not _pending.is_empty() or not is_signed_in():
		return
	_pending = _queued
	_queued = {}
	_plugin.call("games_report", _pending.duplicate())

func _on_games_reported(ok: bool) -> void:
	if ok and is_signed_in():
		_confirmed.merge(_pending, true)
	_pending.clear()
	_send_batch()

func supports_apple_id_token() -> bool:
	return _plugin != null and _plugin.has_method("sign_in") and _plugin.has_signal("apple_id_token_result")

func request_apple_id_token(hashed_nonce: String) -> void:
	_plugin.call("sign_in", hashed_nonce)

func supports_secure_storage() -> bool:
	return _plugin.has_method("read_secret") and _plugin.has_method("write_secret") and _plugin.has_method("delete_secret")

func read_secret(key: String) -> String:
	return _plugin.call("read_secret", key)

func write_secret(key: String, value: String) -> bool:
	return _plugin.call("write_secret", key, value)

func delete_secret(key: String) -> void:
	_plugin.call("delete_secret", key)
