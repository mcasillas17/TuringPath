extends SceneTree
## Disposable game profile and fake transports only. Never contacts a provider.
const Apple := preload("res://services/apple_sign_in.gd")
const Account := preload("res://services/account_service.gd")
const Platform := preload("res://services/platform_games.gd")
const Client := preload("res://services/supabase_client.gd")
const Main := preload("res://game/main.gd")
const Player := preload("res://journey/player.gd")
const Designs := preload("res://core/designs.gd")

class ApplePlugin extends Node:
	signal games_ready(ok: bool, progress: Dictionary)
	signal games_reported(ok: bool)
	var active := false
	var batches := []
	var showed := false
	func games_login() -> void:
		active = true
		games_ready.emit(true, {"fetch": 16.0})
	func games_active() -> bool:
		return active
	func games_report(percentages: Dictionary) -> void:
		batches.append(percentages)
	func games_show() -> void:
		showed = true
	func answer(ok: bool) -> void:
		games_reported.emit(ok)

	signal apple_id_token_result(token: String, code: String, error: String)
	var saved := ""
	func sign_in(nonce: String) -> void:
		apple_id_token_result.emit("token",nonce,"")

	func write_secret(_key: String, value: String) -> bool:
		saved=value
		return true

	func read_secret(_key: String) -> String:
		return saved

	func delete_secret(_key: String) -> void:
		saved=""

class Native extends Platform:
	var secrets := {}
	var nonce := ""
	var secure := true
	var write_ok := true

	func supports_google_id_token() -> bool:
		return true

	func supports_apple_id_token() -> bool:
		return true

	func request_google_id_token(_id: String, hashed: String) -> void:
		nonce = hashed
		google_id_token_received.emit("google-token", "")

	func request_apple_id_token(hashed: String) -> void:
		nonce = hashed
		apple_id_token_received.emit("apple-token", "single-use", "")

	func supports_secure_storage() -> bool:
		return secure

	func write_secret(key: String, value: String) -> bool:
		if write_ok:
			secrets[key] = value
		return write_ok

	func read_secret(key: String) -> String:
		return secrets.get(key, "")

	func delete_secret(key: String) -> void:
		secrets.erase(key)

class Cloud extends Client:
	var uploads := 0
	var refreshes := 0
	var registrations := 0
	var revoked := 0
	var nonce := ""
	var deletion_ok := false
	var registration_ok := false
	var invalid_reply := false
	var id := "first"
	var profile: ConfigFile

	func _request_json(_method: HTTPClient.Method, path: String, body: Dictionary = {}, _jwt: String = "") -> Dictionary:
		if path.contains("grant_type="):
			if path.ends_with("grant_type=refresh_token"):
				refreshes+=1
			nonce = body.get("nonce", "")
			return {"ok":true,"data":{"user":{"id":id},"access_token":"access","refresh_token":"rotating"}}
		if path.ends_with("register-apple"):
			if body.get("code")=="single-use" and _jwt=="access":
				registrations+=1
			return {"ok":true,"data":{"registered":registration_ok}}
		if path.ends_with("delete-account"):
			return {"ok":true,"data":{"deleted":deletion_ok}}
		if path.ends_with("logout?scope=local"):
			revoked+=1
			return {"ok":true}
		if path.ends_with("sync_player_state"):
			uploads+=1
			if invalid_reply:
				return {"ok":true,"data":{"player":42}}
			if uploads==1:
				# A replay completes while the first HTTP request is in flight.
				await get_tree().process_frame
				profile.set_value("stats","balls",3)
			var snapshot: Dictionary = body.payload.duplicate(true)
			snapshot.daily["2026-12-25"]=7
			return {"ok":true,"data":snapshot}
		return {"ok":false}

var failed := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failed+=1
		printerr("FAIL ",message)

func _initialize() -> void:
	run.call_deferred()

func has_hit(player: Player, id: String) -> bool:
	return player.hits.any(func(hit: Dictionary) -> bool: return hit.id==id)

func activate(player: Player, id: String) -> void:
	for hit: Dictionary in player.hits:
		if hit.id==id:
			hit.call.call()
			return
	check(false, "Missing button "+id)

func cleanup(folder: String) -> void:
	for name in DirAccess.get_directories_at(folder):
		cleanup(folder.path_join(name))
	for name in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(name))
	DirAccess.remove_absolute(folder)

func run() -> void:
	var plugin := ApplePlugin.new()
	var bridge := Apple.new(plugin)
	var received := []
	bridge.apple_id_token_received.connect(func(token: String, code: String, error: String) -> void:
		received.append([token,code,error])
	)
	bridge.request_apple_id_token("hashed")
	check(received==[["token","hashed",""]],"Apple plugin forwards the credential result")
	check(bridge.supports_secure_storage() and bridge.write_secret("k","value") and bridge.read_secret("k")=="value","Apple plugin storage bridge")
	bridge.delete_secret("k")
	check(bridge.read_secret("k").is_empty(),"Apple plugin deletion bridge")
	var ids := {"ios": {"fetch_25":"fetch", "first_walk":"welcome"}}
	var stats := {"fetch_25":{"steps":5,"target":25,"incremental":true,"unlocked":false},
		"first_walk":{"steps":1,"target":1,"incremental":false,"unlocked":true}}
	bridge.initialize()
	check(not bridge.is_signed_in() and bridge.sync_evaluated(stats, ids).is_empty(), "No automatic Game Center login or reporting")
	bridge.sign_in()
	bridge.show_achievements_ui()
	check(plugin.showed and bridge.is_signed_in(), "Game Center dashboard after explicit login")
	bridge.sync_evaluated(stats, ids)
	check(plugin.batches == [{"fetch":20.0,"welcome":100.0}], "Game Center incremental and standard awards")
	plugin.answer(false)
	bridge.sync_evaluated(stats, ids)
	check(plugin.batches.size() == 2, "Game Center retries unconfirmed submissions")
	stats.fetch_25.steps = 6
	bridge.sync_evaluated(stats, ids)
	plugin.answer(true)
	check(plugin.batches.back() == {"fetch":24.0}, "Progress during submission is sent once")
	plugin.answer(true)
	check(bridge.sync_evaluated(stats, ids).is_empty(), "No duplicate Game Center reports")
	plugin.active = false
	bridge.check_auth()
	check(not bridge.is_signed_in(), "Game Center account change needs explicit login")
	plugin.free()
	var folder := "user://connected-test-%d" % Time.get_ticks_usec()
	var app := Main.new()
	var native := Native.new()
	var cloud := Cloud.new()
	var account := Account.new(native,cloud)
	account.sync_state_path = folder.path_join("sync.json")
	account.session_fallback_path = folder.path_join("legacy.json")
	account.ach_cache_path = folder.path_join("ach.json")
	var player := Player.new()
	player.book = Designs.new(folder)
	player.profile_path = folder.path_join("trail.cfg")
	app.account=account
	app.player=player
	app.size=Vector2(390,844)
	root.add_child(app)
	player.audio.enabled=false
	cloud.profile=player.profile
	cloud.configure("","")
	player.goto("account")
	await process_frame
	await process_frame
	check(not has_hit(player,"signin_google") and not has_hit(player,"signin_apple"), "Offline actions are hidden")
	activate(player,"privacy_policy")
	check(player.screen=="privacy","Privacy works without DNS")
	player.system_back()
	check(player.screen=="account","Privacy returns to account")
	account.google_web_client_id="123-test.apps.googleusercontent.com"
	account.apple_sign_in=true
	for pair: Array in [["http://cloud.example","sb_publishable_fixture_not_a_real_key"],["https://cloud.example","sb_secret_fake"],["https://cloud.example","sb_publishable_REPLACE_ME"]]:
		cloud.configure(pair[0],pair[1])
		check(not account.can_sign_in_google() and not account.can_sign_in_apple(),"Rejected insecure or placeholder config")
	cloud.configure("https://cloud.example","sb_publishable_fixture_not_a_real_key")
	native.secure=false
	check(not account.can_sign_in_google() and not account.can_sign_in_apple(),"No plaintext credential fallback")
	native.secure=true
	player.queue_redraw()
	await process_frame
	await process_frame
	check(has_hit(player,"signin_apple"),"Apple sign-in available when configured")
	native.write_ok=false
	account.sign_in_with_google()
	check(not account.is_signed_in() and cloud.revoked==1,"Secure write error fails closed")
	native.write_ok=true
	activate(player,"signin_google")
	check(cloud.nonce.sha256_text()==native.nonce,"Native and server nonces match")
	check(account.sync_in_flight,"Initial sync starts on sign-in")
	account.sign_out()
	check(account.is_signed_in(),"No account changes during sync")
	await process_frame
	await process_frame
	await process_frame
	check(cloud.uploads==2 and player.profile.get_value("stats","balls",0)==3,"Concurrent local changes survive and upload once")
	check(player.profile.get_value("daily","2026-12-25",0)==7,"Remote daily merged")
	check(not native.secrets.is_empty() and not FileAccess.file_exists(account.session_fallback_path),"Only secure storage used")
	cloud.invalid_reply=true
	check(not await account.sync_now() and account.sync_state.dirty,"Malformed response leaves sync pending")
	cloud.invalid_reply=false
	var leftover := native.secrets.duplicate()
	await account.sign_out()
	check(native.secrets.is_empty(),"Sign-out clears secure session")
	native.secrets = leftover
	account._load_session()
	check(not account.is_signed_in(),"Orphaned Keychain credentials cannot restore a signed-out session")
	native.google_id_token_received.emit("stale","")
	check(not account.is_signed_in(),"Late callbacks ignored")
	cloud.id="second"
	account.sign_in_with_google()
	check(cloud.uploads==3 and account.last_error.contains("different account"),"Other accounts cannot import this journal")
	await account.sign_out()
	cloud.id="first"
	account.sign_in_with_apple()
	check(not account.is_signed_in() and cloud.registrations==1,"Apple registration failure cannot sync")
	cloud.registration_ok=true
	account.sign_in_with_apple()
	check(account.is_signed_in() and cloud.registrations==2,"Apple code registered before sync")
	account._expires_at = 0
	await account.delete_account()
	check(cloud.refreshes==1,"Expired access token refreshed before account operation")
	check(account.is_signed_in(),"Unconfirmed deletion preserves session")
	cloud.deletion_ok=true
	await account.delete_account()
	check(not account.is_signed_in() and native.secrets.is_empty() and not account.sync_state.has("owner"),"Deletion clears session and owner")
	check(player.profile.get_value("stats","balls",0)==3,"Deletion keeps local progress")
	app.queue_free()
	await process_frame
	cleanup(folder)
	print("Connected Play checks: ",failed," failures")
	quit(int(failed>0))
