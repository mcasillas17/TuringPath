extends SceneTree

const Achievements := preload("res://core/achievements.gd")
const Designs := preload("res://core/designs.gd")
const Catalog := preload("res://core/catalog.gd")

var folder := "user://achievements-test-%d" % Time.get_ticks_usec()
var failures := 0

func _initialize() -> void:
	call_deferred("run_tests")

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL  ", label)

func complete_range(book: Designs, complete: Dictionary, start_idx: int, end_exclusive: int) -> void:
	for i in range(start_idx, end_exclusive):
		book.current = i
		book.record_completion()
		complete[i] = true
	book.award_bandana()

func run_tests() -> void:
	var roster_error := Achievements.validate_roster()
	check(roster_error.is_empty(), "Roster passes Play Games constraints: " + roster_error)

	var revealed := 0
	var total_pts := 0
	for entry: Dictionary in Achievements.ROSTER:
		if not bool(entry.hidden):
			revealed += 1
		total_pts += int(entry.points)
	check(revealed == 15, "15 revealed achievements (got %d)" % revealed)
	check(total_pts == 1075 and total_pts <= 2000, "Total points 1075 <= 2000 (got %d)" % total_pts)

	var book := Designs.new(folder)
	var profile := ConfigFile.new()
	var complete := {}

	var initial := Achievements.evaluate(book, profile, complete)
	check(initial.all_bandanas.steps == 0 and not initial.all_bandanas.unlocked, "New player starts at 0/15 bandanas")
	check(initial.first_walk.steps == 0 and not initial.first_walk.unlocked, "First walk starts locked")
	check(Achievements.diff_sync(initial, {}).is_empty(), "No GPGS API calls emitted for zero progress")

	# Walk 1 unlocks first_walk and increments whole_trail & all_places by 1.
	complete_range(book, complete, 0, 1)
	var after_one := Achievements.evaluate(book, profile, complete)
	check(after_one.first_walk.unlocked, "Walk 1 unlocks Hello, Turing")
	check(after_one.whole_trail.steps == 1, "Walk 1 sets whole_trail to 1")
	check(after_one.all_places.steps == 1, "Walk 1 sets all_places to 1")
	check(not after_one.first_bandana.unlocked, "Walk 1 does not unlock Park regular")

	var synced := {}
	var ops := Achievements.diff_sync(after_one, synced)
	check(ops.size() == 3, "Walk 1 produces exactly 3 ops (first_walk, all_places, whole_trail)")
	for op: Dictionary in ops:
		synced[op.id] = {"unlocked": op.unlocked, "steps": op.steps}
	check(Achievements.diff_sync(after_one, synced).is_empty(), "Re-evaluating same state emits zero duplicate ops")

	# Out-of-order win on Walk 121 (Xochimilco) unlocks mexico_bound without advancing bandana_progress.
	book.current = 120
	book.record_completion()
	complete[120] = true
	book.award_bandana()
	var after_mexico := Achievements.evaluate(book, profile, complete)
	check(after_mexico.mexico_bound.unlocked, "Walk 121 (Xochimilco) unlocks Southbound pup")
	check(after_mexico.all_places.steps == 2, "Two distinct places visited (home, xochimilco)")
	check(book.bandana_progress == 1 and not after_mexico.first_bandana.unlocked, "Out-of-order win does not advance bandana_progress")

	# Completing walks 2..10 closes the gap and unlocks first_bandana + 1/15 all_bandanas.
	complete_range(book, complete, 1, 10)
	var after_ten := Achievements.evaluate(book, profile, complete)
	check(book.bandana_progress == 10, "Consecutive wins reach 10")
	check(after_ten.first_bandana.unlocked, "Walks 1-10 unlock Park regular")
	check(after_ten.all_bandanas.steps == 1, "all_bandanas advances to 1/15 after Tennis Ball unlock")

	# Daily Walks & Stats
	profile.set_value("daily", "2026-12-25", 9)
	profile.set_value("stats", "balls", 25)
	profile.set_value("stats", "dig", 10)
	profile.set_value("stats", "pen", 10)
	profile.set_value("stats", "hoop", 25)
	var after_stats := Achievements.evaluate(book, profile, complete)
	check(after_stats.first_daily.unlocked and after_stats.daily_7.steps == 1, "First daily unlocks Morning walk and 1/7 Walking buddies")
	check(after_stats.fetch_25.unlocked and after_stats.dig_10.unlocked and after_stats.herd_10.unlocked and after_stats.agility_25.unlocked, "Stat achievements unlock at thresholds")

	for d in range(1, 7):
		profile.set_value("daily", "2026-12-%02d" % d, 8)
	check(Achievements.evaluate(book, profile, complete).daily_7.unlocked, "7 unique daily dates unlock Walking buddies")

	# Shortest paws (hidden): requires 5x5+ board AND turns == minimum.
	check(not Achievements.record_perfect_walk(profile, {"size": 4, "boards": [{"size": 4}]}, 5, 5), "4x4 board does not trigger shortest_paws")
	check(not Achievements.record_perfect_walk(profile, {"size": 5, "boards": [{"size": 5}]}, 8, 7), "Extra move does not trigger shortest_paws")
	check(Achievements.record_perfect_walk(profile, {"size": 5, "boards": [{"size": 5}]}, 7, 7), "Exact minimum on 5x5 triggers shortest_paws")
	check(Achievements.evaluate(book, profile, complete).shortest_paws.unlocked, "shortest_paws evaluates unlocked")

	# Subworld 1 (40), Tour 1 (200), Tour 2 (520), and Full Trail (840).
	complete_range(book, complete, 10, 40)
	check(Achievements.evaluate(book, profile, complete).home_and_park.unlocked, "Walks 1-40 unlock Across the footbridge")
	complete_range(book, complete, 40, 200)
	var after_t1 := Achievements.evaluate(book, profile, complete)
	check(after_t1.tour_one.unlocked, "Walks 1-200 unlock First walks (Tour 1)")
	check(after_t1.all_places.unlocked and after_t1.all_places.steps == Catalog.PLACES.size(), "Tour 1 visits all 16 places")
	complete_range(book, complete, 200, 520)
	check(Achievements.evaluate(book, profile, complete).tour_two.unlocked, "Walks 1-520 unlock Side by side (Tour 2)")
	complete_range(book, complete, 520, book.originals.size())
	var after_all := Achievements.evaluate(book, profile, complete)
	check(after_all.whole_trail.unlocked and after_all.whole_trail.steps == 840, "All 840 walks unlock Long way home")
	check(after_all.all_bandanas.unlocked and after_all.all_bandanas.steps == 15, "All 15 milestone bandanas unlock Best in show")

	# Retroactive diff from empty provider state emits exact unlock/set_steps ops for every achievement.
	var retro_ops := Achievements.diff_sync(after_all, {})
	check(retro_ops.size() == Achievements.ROSTER.size(), "Retroactive sync emits one op per earned achievement (%d)" % retro_ops.size())
	for op: Dictionary in retro_ops:
		if op.op == "set_steps":
			check(int(op.steps) > 0, "set_steps always > 0 for " + op.id)

	# Cleanup
	for file in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)
	print("Achievements checks: ", failures, " failures")
	quit(int(failures > 0))
