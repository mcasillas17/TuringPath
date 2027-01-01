extends SceneTree

const SyncMerge := preload("res://core/sync_merge.gd")
const Achievements := preload("res://core/achievements.gd")
const Designs := preload("res://core/designs.gd")
const Main := preload("res://game/main.gd")
const Player := preload("res://journey/player.gd")
const AndroidPlayGames := preload("res://services/android_play_games.gd")
const SupabaseClient := preload("res://services/supabase_client.gd")
const AccountService := preload("res://services/account_service.gd")

class MockAndroidPlugin extends Node:
	signal pgs_auth_changed(signed_in: bool)
	signal pgs_server_auth_code(code: String, error: String)
	signal pgs_achievements_loaded(payload_json: String)
	signal google_id_token_result(id_token: String, error: String)

	var initialized := false
	var unlocked_ids: Array[String] = []
	var steps_calls: Array[Dictionary] = []
	var showed_ui := false
	var secrets := {}

	func initialize() -> void:
		initialized = true

	func isAuthenticated() -> void:
		pgs_auth_changed.emit(true)

	func signIn() -> void:
		pgs_auth_changed.emit(true)

	func unlockAchievement(id: String) -> void:
		unlocked_ids.append(id)

	func setAchievementSteps(id: String, num_steps: int) -> void:
		steps_calls.append({"id": id, "steps": num_steps})

	func loadAchievements(_force: bool) -> void:
		pgs_achievements_loaded.emit("[]")

	func showAchievements() -> void:
		showed_ui = true

	func requestServerSideAccess(_client_id: String, _force: bool) -> void:
		pgs_server_auth_code.emit("mock-auth-code", "")

	func signInWithGoogle(_client_id: String, _nonce: String) -> void:
		google_id_token_result.emit("mock-id-token", "")

	func readSecret(key: String) -> String:
		return str(secrets.get(key, ""))

	func writeSecret(key: String, value: String) -> bool:
		secrets[key] = value
		return true

	func deleteSecret(key: String) -> void:
		secrets.erase(key)

var root_folder := "user://sync-merge-test-%d" % Time.get_ticks_usec()
var failures := 0

func _initialize() -> void:
	call_deferred("run_tests")

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL  ", label)

func cleanup_dir(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	for file in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(file))
	DirAccess.remove_absolute(path)

func run_tests() -> void:
	var dir_a := root_folder.path_join("dev_a")
	var dir_b := root_folder.path_join("dev_b")
	var dir_c := root_folder.path_join("dev_c")

	# Device A plays walks 1..6 offline, creates a custom draft >840, plays Daily & replays.
	var book_a := Designs.new(dir_a)
	var prof_a := ConfigFile.new()
	var sync_a := {"device_id": "11111111-1111-4111-8111-111111111111"}
	for i in range(0, 6):
		book_a.current = i
		book_a.record_completion()
	# Add custom puzzle slot >840 and solve it locally (must NEVER sync).
	book_a.create()
	book_a.record_completion()
	# Add an unfinished draft on slot 0 (must NEVER sync).
	book_a.select(0)
	book_a.rename_level("Local Draft")

	prof_a.set_value("daily", "2026-12-30", 11)
	prof_a.set_value("daily", "2026-12-31", 9)
	prof_a.set_value("discoveries", "home", 1)
	prof_a.set_value("discoveries", "park", 2)
	prof_a.set_value("memories", "home", {"walk": 1, "style": "home", "recorded_at": 1700000100})
	prof_a.set_value("stats", "balls", 12)
	prof_a.set_value("stats", "dig", 3)
	prof_a.set_value("stats", "pen", 2)
	prof_a.set_value("stats", "hoop", 4)
	prof_a.set_value("player", "name", "Miguel")
	prof_a.set_value("player", "portrait", "snow") # locked portrait preserved!
	prof_a.set_value("player", "updated_at", 1700000500)
	prof_a.set_value("walk", "last", 3)
	prof_a.set_value("walk", "playing", true)
	prof_a.set_value("walk", "updated_at", 1700000600)
	prof_a.set_value("audio", "effects", false)
	prof_a.set_value("motion", "ambient", false)

	# Device B plays walks 7..10 offline (out-of-order relative to A) plus a better Daily score.
	var book_b := Designs.new(dir_b)
	var prof_b := ConfigFile.new()
	var sync_b := {"device_id": "22222222-2222-4222-8222-222222222222"}
	for i in range(6, 10):
		book_b.current = i
		book_b.record_completion()
	prof_b.set_value("daily", "2026-12-30", 8)
	prof_b.set_value("discoveries", "home", 2)
	prof_b.set_value("memories", "home", {"walk": 2, "style": "park", "recorded_at": 1700000200})
	prof_b.set_value("memories", "park", {"walk": 11, "style": "park", "recorded_at": 1700000300})
	prof_b.set_value("stats", "balls", 7)
	prof_b.set_value("stats", "dig", 4)
	prof_b.set_value("stats", "pen", 1)
	prof_b.set_value("stats", "hoop", 5)
	prof_b.set_value("player", "name", "OldName")
	prof_b.set_value("player", "portrait", "home")
	prof_b.set_value("player", "updated_at", 1700000400)
	prof_b.set_value("walk", "last", 9)
	prof_b.set_value("walk", "playing", false)
	prof_b.set_value("walk", "updated_at", 1700000500)
	prof_b.set_value("achievements", "shortest_paws", true)

	# Device C for associativity test
	var book_c := Designs.new(dir_c)
	var prof_c := ConfigFile.new()
	var sync_c := {"device_id": "33333333-3333-4333-8333-333333333333"}
	book_c.current = 10
	book_c.record_completion()
	prof_c.set_value("daily", "2026-12-30", 10)
	prof_c.set_value("stats", "balls", 5)
	prof_c.set_value("walk", "last", 10)
	prof_c.set_value("walk", "playing", true)
	prof_c.set_value("walk", "updated_at", 1700000700)

	var snap_a := SyncMerge.build_local_snapshot(book_a, prof_a, sync_a)
	var snap_b := SyncMerge.build_local_snapshot(book_b, prof_b, sync_b)
	var snap_c := SyncMerge.build_local_snapshot(book_c, prof_c, sync_c)

	# Draft & custom slot >840 exclusion check
	check(snap_a.completed.size() == 6, "Custom slot >840 excluded from sync snapshot (got %d)" % snap_a.completed.size())
	check(SyncMerge.is_campaign_win_key(snap_a.completed[0], 840), "Valid SHA-256 campaign key recognized")
	check(not SyncMerge.is_campaign_win_key("841:" + "a".repeat(64), 840), "Slot 841 rejected")
	check(not SyncMerge.is_campaign_win_key("1:nothex", 840), "Invalid digest rejected")

	# Algebraic CRDT properties: commutativity, idempotence, associativity
	var ab := SyncMerge.merge(snap_a, snap_b)
	var ba := SyncMerge.merge(snap_b, snap_a)
	check(JSON.stringify(ab) == JSON.stringify(ba), "Merge is commutative: merge(A, B) == merge(B, A)")
	var aa := SyncMerge.merge(snap_a, snap_a)
	check(JSON.stringify(aa) == JSON.stringify(snap_a), "Merge is idempotent: merge(A, A) == A")
	var ab_c := SyncMerge.merge(ab, snap_c)
	var a_bc := SyncMerge.merge(snap_a, SyncMerge.merge(snap_b, snap_c))
	check(JSON.stringify(ab_c) == JSON.stringify(a_bc), "Merge is associative: merge(merge(A, B), C) == merge(A, merge(B, C))")

	# Field-by-field merge assertions
	check(ab.completed.size() == 10, "Completed layouts union yields 10 walks")
	check(int(ab.daily["2026-12-30"]) == 8, "Daily Walk takes minimum moves (8 vs 11)")
	check(int(ab.daily["2026-12-31"]) == 9, "Disjoint Daily Walk date preserved")
	check(int(ab.discoveries["home"]) == 2 and int(ab.discoveries["park"]) == 2, "Discoveries take max stage")
	check(int(ab.memories["home"].walk) == 1 and ab.memories["home"].style == "home", "Memories keep first-recorded visit")
	check(ab.memories.has("park"), "Disjoint memory preserved")
	var totals := SyncMerge.total_stats(ab.device_stats)
	check(totals.balls == 19 and totals.dig == 7 and totals.pen == 3 and totals.hoop == 9, "Per-device G-Counter sums cleanly across A and B")
	check(ab.player.name == "Miguel" and ab.player.portrait == "snow", "Player LWW picks newer update and preserves locked portrait")
	check(ab.route.last == 3 and ab.route.playing == true, "Route atomic LWW tuple picks newer {last, playing}")
	check(ab.achievements.shortest_paws == true, "Boolean achievement flag merges via OR")

	# Apply merged snapshot to Device A: closing walks 1..10 unlocks Tennis Ball bandana automatically!
	var res_a := SyncMerge.apply_merged_snapshot(book_a, prof_a, sync_a, ab)
	check(res_a.added == 4, "Device A gained 4 new campaign wins")
	check(book_a.bandana_progress == 10 and "park" in book_a.unlocked, "Consecutive wins 1..10 derive Tennis Ball bandana on Device A")
	check(prof_a.get_value("player", "portrait") == "snow", "Locked portrait stays saved in trail.cfg until earned")
	check(int(prof_a.get_value("stats", "balls", 0)) == 19, "Merged stats written to trail.cfg")
	check(prof_a.get_value("audio", "effects") == false and prof_a.get_value("motion", "ambient") == false, "Local audio & motion settings untouched by sync")

	# Subsequent offline win on Device A adds +3 balls -> syncing again yields 22 (ZERO double-counting!)
	prof_a.set_value("stats", "balls", 22)
	var snap_a2 := SyncMerge.build_local_snapshot(book_a, prof_a, sync_a)
	var merged2 := SyncMerge.merge(snap_a2, ab)
	var totals2 := SyncMerge.total_stats(merged2.device_stats)
	check(totals2.balls == 22, "Repeated sync adds only +3 delta with zero double-counting (got %d)" % totals2.balls)
	# Syncing unchanged state again keeps 22
	SyncMerge.apply_merged_snapshot(book_a, prof_a, sync_a, merged2)
	var snap_a3 := SyncMerge.build_local_snapshot(book_a, prof_a, sync_a)
	var merged3 := SyncMerge.merge(snap_a3, merged2)
	check(SyncMerge.total_stats(merged3.device_stats).balls == 22, "Idempotent repeated sync keeps 22 balls")

	# Verify Player.load_route() properly sanitizes merged [walk].playing replay bookmark!
	var player := Player.new()
	player.book = Designs.new(dir_a)
	player.profile_path = dir_a.path_join("trail.cfg")
	prof_a.save(player.profile_path)
	root.add_child(player)
	check(player.route_index == 10, "Player recomputes route_index=10 from merged progress.json")
	check(player.selected == 3, "Player restores unlocked replay bookmark last=3 when playing=true")
	check(player.portrait_index() == 0, "Locked portrait 'snow' visually falls back to Red Heart while preserved in config")
	player.queue_free()
	await process_frame

	# Verify 2026 Supabase API key header rule: sb_publishable_* on apikey ONLY, never Authorization.
	var anon_headers := SupabaseClient.build_headers("sb_publishable_demo_key")
	check("apikey: sb_publishable_demo_key" in anon_headers, "Publishable key placed on apikey header")
	var has_auth := false
	for h: String in anon_headers:
		if h.begins_with("Authorization:"):
			has_auth = true
	check(not has_auth, "Publishable key NEVER placed on Authorization header")
	var jwt_headers := SupabaseClient.build_headers("sb_publishable_demo_key", "eyJ.user.jwt")
	check("Authorization: Bearer eyJ.user.jwt" in jwt_headers, "User JWT placed on Authorization Bearer header")
	var pkce := SupabaseClient.generate_pkce_pair()
	check(str(pkce.verifier).length() >= 40 and str(pkce.challenge).length() >= 40 and str(pkce.verifier) != str(pkce.challenge), "PKCE S256 verifier/challenge generated")

	# Verify AndroidPlayGames retroactive sync, high-water-mark deduplication, and secure secret storage.
	var mock_plugin := MockAndroidPlugin.new()
	root.add_child(mock_plugin)
	var games := AndroidPlayGames.new(mock_plugin, "TuringAndroid")
	var ach_cache := root_folder.path_join("ach_sync.json")
	var provider_ids := {
		"android": {
			"first_walk": "CgkI_first_walk",
			"first_bandana": "CgkI_first_bandana",
			"whole_trail": "CgkI_whole_trail",
			"all_bandanas": "CgkI_all_bandanas",
		}
	}
	games.initialize()
	check(mock_plugin.initialized and games.is_signed_in(), "AndroidPlayGames initializes and reflects auth")
	var complete_map := {}
	for i in range(0, 10):
		complete_map[i] = true
	var evaluated := Achievements.evaluate(book_a, prof_a, complete_map)
	var first_dispatch := games.sync_evaluated(evaluated, provider_ids, ach_cache)
	check(first_dispatch.size() == 4, "Retroactive Android sync dispatches 4 configured achievements (got %d)" % first_dispatch.size())
	check("CgkI_first_walk" in mock_plugin.unlocked_ids and "CgkI_first_bandana" in mock_plugin.unlocked_ids, "Standard achievements call unlockAchievement")
	var second_dispatch := games.sync_evaluated(evaluated, provider_ids, ach_cache)
	check(second_dispatch.is_empty(), "High-water-mark cache suppresses duplicate Play Games API calls")
	check(games.write_secret("k", "secret-val") and games.read_secret("k") == "secret-val", "Secure secret storage round-trips through Android plugin")
	games.delete_secret("k")
	check(games.read_secret("k").is_empty(), "Secure secret deleted cleanly")

	# Verify Account & Delete Confirm screens survive Android FOCUS_OUT / PAUSED and navigate via system_back.
	var shell := Main.new()
	var ui_player := Player.new()
	var acct := AccountService.new(games)
	acct.sync_state_path = root_folder.path_join("sync_state.json")
	acct.session_fallback_path = root_folder.path_join("session.json")
	acct.ach_cache_path = ach_cache
	ui_player.book = Designs.new(dir_a)
	ui_player.profile_path = dir_a.path_join("trail.cfg")
	shell.player = ui_player
	shell.account = acct
	shell.size = Vector2(390, 844)
	root.add_child(shell)
	ui_player.audio.enabled = false
	ui_player.board.set_process(false)
	ui_player.goto("account")
	shell.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	shell.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(ui_player.screen == "account", "Account screen survives Android PAUSED/FOCUS_OUT during auth sheets")
	ui_player.goto("delete_confirm")
	shell.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	check(ui_player.screen == "delete_confirm", "Delete confirmation survives PAUSED")
	shell.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(ui_player.screen == "account", "Android Back from delete_confirm returns to account")
	shell.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(ui_player.screen == "settings", "Android Back from account returns to settings")
	shell.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(ui_player.screen == "title", "Android Back from settings returns to title")

	# Verify zero overlapping artwork and in-bounds tap targets on account, delete_confirm, and Keepsakes + Play Games across all 7 form factors.
	var shapes := [
		[Vector2i(390, 844), false],
		[Vector2i(320, 568), false],
		[Vector2i(844, 390), false],
		[Vector2i(768, 1024), false],
		[Vector2i(1024, 768), false],
		[Vector2i(713, 817), false],
		[Vector2i(400, 840), true],
	]
	for signed_in_mode: bool in [false, true]:
		acct.user_id = "u-1" if signed_in_mode else ""
		acct._refresh_token = "rt-1" if signed_in_mode else ""
		acct.user_email = "turing@example.com" if signed_in_mode else ""
		for item: Array in shapes:
			var shape: Vector2i = item[0]
			var is_tabletop: bool = item[1]
			shell.size = Vector2(shape)
			ui_player.tabletop = is_tabletop
			shell.fit_screen()
			for scr: String in ["account", "delete_confirm", "album"]:
				if scr == "album":
					ui_player.album()
					ui_player.medals = true
				else:
					ui_player.goto(scr)
				ui_player.queue_redraw()
				await process_frame
				var tf := ui_player.get_global_transform()
				var bounds := Rect2(Vector2.ZERO, Vector2(shape)).grow(1.0)
				var placed: Array[Rect2] = []
				for hit: Dictionary in ui_player.hits:
					var rect: Rect2 = tf * hit.surface
					var target: Rect2 = tf * hit.rect
					check(bounds.encloses(rect), "Hit %s off screen on %s %s" % [hit.id, scr, shape])
					check(minf(target.size.x, target.size.y) >= 47.9, "Hit %s undersized on %s %s" % [hit.id, scr, shape])
					for other: Rect2 in placed:
						var ov := other.intersection(rect)
						check(minf(ov.size.x, ov.size.y) < 3.0, "Overlap on %s %s (%s)" % [scr, shape, hit.id])
					placed.append(rect)

	shell.queue_free()
	mock_plugin.queue_free()
	await process_frame

	cleanup_dir(dir_a)
	cleanup_dir(dir_b)
	cleanup_dir(dir_c)
	cleanup_dir(root_folder)
	print("Sync merge checks: ", failures, " failures")
	quit(int(failures > 0))
