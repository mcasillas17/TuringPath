extends SceneTree

const Designs := preload("res://core/designs.gd")
const Player := preload("res://journey/player.gd")
const Sync := preload("res://core/sync_merge.gd")
const Legacy := preload("res://core/legacy_layouts.gd")
# SHA-256 of the newline-separated checkpoint keys from a clean 9e74148 build.
const PREVIOUS_DIGEST := "b284a789a3fff42934ead95fda914205c7bb3cfc157fd01a76967c19a93d937b"

var base := "user://migration-%d" % Time.get_ticks_usec()
var failures := 0

func _initialize() -> void:
	call_deferred("exercise")

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL  ", label)

func write(path: String, raw: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(raw)
	file.close()

func check_upgrade(folder: String) -> void:
	var original := Designs.new(folder)
	var previous := PackedStringArray()
	for i in original.originals.size():
		var key := original._win_key(i, true)
		var old: Variant = Legacy.UPGRADES.find_key(key)
		previous.append(key if old == null else old)
	check(Legacy.UPGRADES.size() == 149 and "\n".join(previous).sha256_text() == PREVIOUS_DIGEST, "Only known release pairs qualify")
	var old_progress := JSON.stringify({"completed": Array(previous), "optimal": [previous[0], previous[3]]})
	write(folder.path_join("progress.json"), old_progress)
	write(folder.path_join("wardrobe.json"), '{"favorite":"park","favorite_updated_at":456}')
	var migrated := Designs.new(folder)
	check(migrated.bandana_progress == 840 and migrated.unlocked.size() == 16, "The previous complete campaign keeps its whole frontier")
	check(migrated.favorite == "park" and migrated.favorite_updated_at == 456, "Favorite and its sync timestamp migrate")
	check(migrated.is_optimal(0) and not migrated.is_optimal(3), "Gold transfers only for an unchanged layout")
	check(migrated.save_repo.optimal.has(previous[3]), "Original layout still owns its Gold Paw")
	var path := migrated.save_repo.profile_path
	var raw := FileAccess.get_file_as_string(path)
	var cold := Designs.new(folder)
	check(cold.bandana_progress == 840 and FileAccess.get_file_as_string(path) == raw, "A second boot does not rewrite the upgrade")
	check(FileAccess.get_file_as_string(folder.path_join("progress.json")) == old_progress, "Migration leaves the original progress intact")

	var edited := base.path_join("edited")
	var level: Dictionary = original.originals[3].duplicate(true)
	level.extra += 1
	write(edited.path_join("level_004.json"), JSON.stringify(level))
	write(edited.path_join("progress.json"), JSON.stringify({"completed": [previous[3], "5:" + "a".repeat(64)]}))
	var custom := Designs.new(edited)
	check(not custom.completed(3) and not custom.completed(4), "Neither a custom checkpoint nor a fabricated hash gets upgrade credit")
	check(not custom.save_repo.has_win(original._win_key(3, true)), "An edited checkpoint cannot mint a shipped-layout win")
	custom.select(3)
	custom.record_completion()
	check(custom._win_key(3) not in custom.campaign_wins(), "An edited campaign slot is still local-only")
	var remote := Designs.new(base.path_join("remote"))
	remote.merge_completed([previous[3], custom._win_key(3)])
	check(remote.completed(3) and not remote.is_optimal(3) and not remote.save_repo.has_win(custom._win_key(3)), "A remote old release key upgrades without accepting an editor key")

func check_early_v2(folder: String) -> void:
	var seed := Designs.new(folder)
	var key := seed._win_key(0)
	var repo := seed.save_repo
	repo.record_win(0, key)
	repo.record_memory("home", 1, "home")
	repo.add_stats({"balls": 9})
	var trial := repo.to_dict()
	for field in ["optimal", "trail_extras", "has_trail"]:
		trial.erase(field)
	write(repo.profile_path, JSON.stringify(trial))
	write(folder.path_join("progress.json"), JSON.stringify({"completed": [key], "optimal": [key]}))
	var journal := ConfigFile.new()
	journal.set_value("stats", "balls", 2)
	journal.set_value("motion", "snappy", true)
	journal.save(folder.path_join("trail.cfg"))
	var upgraded := Designs.new(folder)
	var restored := ConfigFile.new()
	upgraded.save_repo.restore_trail(restored, upgraded.save_repo.trail_path)
	check(upgraded.is_optimal(0) and restored.get_value("motion", "snappy"), "An early v2 profile picks up missed legacy seals and settings")
	check(restored.get_value("stats", "balls") == 9 and restored.has_section_key("memories", "home"), "A partial old journal cannot lower v2 counters or discard memories")

func check_union(folder: String) -> void:
	var local := Designs.new(folder)
	local.record_completion(local.answer.minimum)
	var other := Designs.new(base.path_join("other"))
	other.select(1)
	other.record_completion(other.answer.minimum)
	var cfg := ConfigFile.new()
	var state := {}
	var remote := ConfigFile.new()
	remote.set_value("daily", "2026-12-30", 8)
	var a := Sync.build_local_snapshot(local, cfg, state)
	var b := Sync.build_local_snapshot(other, remote, {})
	check(not a.has("optimal"), "Local seals never leave this device")
	Sync.apply_merged_snapshot(local, cfg, state, Sync.merge(a, b))
	var restarted := Designs.new(folder)
	check(restarted.completed(0) and restarted.completed(1), "Both devices' wins survive the merge")
	check(restarted.is_optimal(0) and not restarted.is_optimal(1), "Only local Gold Paws survive a cold launch")
	check(restarted.save_repo.daily_records["2026-12-30"].best_moves == 8, "Remote journal changes reach disk before a UI refresh")
	var path := restarted.save_repo.profile_path
	write(path, "{broken")
	var recovered := Designs.new(folder)
	check(recovered.is_optimal(0) and recovered.completed(1), "The compatibility mirror recovers local seals and merged wins")
	var backup_found := false
	for name in DirAccess.get_files_at(folder):
		if name.begins_with("profile_v2.json.") and name.ends_with(".bak"):
			backup_found = FileAccess.get_file_as_string(folder.path_join(name)) == "{broken"
	check(backup_found, "Preserve damaged input before recovery")
	var newer := '{"schema_version":3,"future":"keep"}'
	write(path, newer)
	var protected := Designs.new(folder)
	check(not protected.save_repo.save().is_empty() and FileAccess.get_file_as_string(path) == newer, "An unknown newer profile cannot be overwritten")

func check_runtime(folder: String) -> void:
	var store := root.get_node("SaveStore")
	var service_repo: SaveRepository = store.use_isolated(folder)
	var app := Player.new()
	root.add_child(app)
	app.audio.enabled = false
	app.board.set_process(false)
	check(app.book.save_repo == service_repo and app.profile_path == folder.path_join("trail.cfg"), "Player uses the isolated autoload for all paths")
	app.start_level(0)
	while app.screen=="story":
		app.turn_story()
	for action: int in app.book.answer.route:
		app.board.take_off(action)
		app.board.advance_time(2.0)
	app.book.choose_bandana("home")
	app.profile.set_value("player", "name", "Turing")
	app.profile.set_value("player", "updated_at", 123)
	app.profile.set_value("replays", "0", 0)
	app.profile.set_value("achievements", "shortest_paws", true)
	app.profile.set_value("audio", "music", false)
	app.profile.set_value("motion", "snappy", true)
	app.daily_walk()
	while app.screen=="story":
		app.turn_story()
	var day := app.day
	var course := app.course.duplicate(true)
	var limit := app.limit
	var solution := app.Solver.solve(app.course)
	for action: int in solution.route:
		app.board.run.play_action(action)
	app.finish_walk()
	app.queue_free()
	await process_frame
	for name in ["progress.json", "wardrobe.json", "trail.cfg"]:
		DirAccess.remove_absolute(folder.path_join(name))
	store.use_isolated(folder)
	app = Player.new()
	root.add_child(app)
	var repo := app.book.save_repo
	check(app.route_index == 1 and app.book.is_optimal(0) and app.book.favorite == "home", "V2 alone restores progress, seals and wardrobe")
	check(app.author() == "Turing" and app.profile.get_value("player", "updated_at") == 123, "Identity and sync timestamp survive")
	check(app.snappy_pace and not app.music_enabled and app.profile.get_value("replays", "0") is int, "Settings and replay pins keep their types")
	check(app.profile.get_value("achievements", "shortest_paws") and app.profile.has_section_key("memory_times", "home"), "Journal-only fields persist")
	check(repo.daily_records[day].board == course and repo.daily_records[day].limit == limit, "Permanent Daily Walk board rehydrates integer tile keys")
	check(app.profile.get_value("daily", day) == solution.minimum, "Daily best returns to the journal")
	app.queue_free()
	await process_frame
	store.reset()

func exercise() -> void:
	check_upgrade(base.path_join("upgrade"))
	check_early_v2(base.path_join("trial"))
	check_union(base.path_join("merge"))
	await check_runtime(base.path_join("player"))
	for child in DirAccess.get_directories_at(base):
		var folder := base.path_join(child)
		for name in DirAccess.get_files_at(folder):
			DirAccess.remove_absolute(folder.path_join(name))
		DirAccess.remove_absolute(folder)
	DirAccess.remove_absolute(base)
	print("Profile migration checks, ", failures, " failures")
	quit(int(failures > 0))
