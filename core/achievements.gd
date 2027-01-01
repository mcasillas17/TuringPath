@tool
extends RefCounted

const Catalog := preload("res://core/catalog.gd")
const Designs := preload("res://core/designs.gd")
const Rules := preload("res://core/rules.gd")

const MAX_TOTAL_POINTS := 2000
const MIN_REVEALED_COUNT := 10
const MIN_POINTS := 5
const MAX_POINTS := 200
const MIN_INCREMENTAL_STEPS := 2
const MAX_INCREMENTAL_STEPS := 10000

const ROSTER: Array[Dictionary] = [
	{
		"id": "first_walk",
		"name": "Hello, Turing",
		"description": "Take your first walk.",
		"incremental": false,
		"target": 1,
		"hidden": false,
		"points": 15,
	},
	{
		"id": "first_bandana",
		"name": "Park regular",
		"description": "Finish walks 1-10 to earn the Tennis Ball bandana.",
		"incremental": false,
		"target": 10,
		"hidden": false,
		"points": 25,
	},
	{
		"id": "first_daily",
		"name": "Morning walk",
		"description": "Complete your first Daily Walk.",
		"incremental": false,
		"target": 1,
		"hidden": false,
		"points": 25,
	},
	{
		"id": "fetch_25",
		"name": "Fetch fanatic",
		"description": "Fetch 25 balls across your walks.",
		"incremental": true,
		"target": 25,
		"hidden": false,
		"points": 30,
	},
	{
		"id": "home_and_park",
		"name": "Across the footbridge",
		"description": "Complete every walk in Home & Park (walks 1-40).",
		"incremental": false,
		"target": 40,
		"hidden": false,
		"points": 40,
	},
	{
		"id": "dig_10",
		"name": "Treasure nose",
		"description": "Dig up 10 bones.",
		"incremental": true,
		"target": 10,
		"hidden": false,
		"points": 40,
	},
	{
		"id": "herd_10",
		"name": "Shepherd at heart",
		"description": "Guide 10 sheep home.",
		"incremental": true,
		"target": 10,
		"hidden": false,
		"points": 40,
	},
	{
		"id": "agility_25",
		"name": "Agility star",
		"description": "Jump through 25 agility hoops.",
		"incremental": true,
		"target": 25,
		"hidden": false,
		"points": 40,
	},
	{
		"id": "daily_7",
		"name": "Walking buddies",
		"description": "Solve 7 Daily Walks.",
		"incremental": true,
		"target": 7,
		"hidden": false,
		"points": 60,
	},
	{
		"id": "mexico_bound",
		"name": "Southbound pup",
		"description": "Complete your first walk in Mexico.",
		"incremental": false,
		"target": 1,
		"hidden": false,
		"points": 50,
	},
	{
		"id": "tour_one",
		"name": "First walks",
		"description": "Complete Tour 1 across all seven subworlds (walks 1-200).",
		"incremental": false,
		"target": 200,
		"hidden": false,
		"points": 100,
	},
	{
		"id": "all_places",
		"name": "World traveler",
		"description": "Visit all 16 illustrated locations.",
		"incremental": true,
		"target": 16,
		"hidden": false,
		"points": 100,
	},
	{
		"id": "tour_two",
		"name": "Side by side",
		"description": "Complete Tour 2 (walks 1-520).",
		"incremental": false,
		"target": 520,
		"hidden": false,
		"points": 125,
	},
	{
		"id": "all_bandanas",
		"name": "Best in show",
		"description": "Unlock all 15 milestone bandanas.",
		"incremental": true,
		"target": 15,
		"hidden": false,
		"points": 135,
	},
	{
		"id": "whole_trail",
		"name": "Long way home",
		"description": "Walk the entire 840-puzzle trail.",
		"incremental": true,
		"target": 840,
		"hidden": false,
		"points": 200,
	},
	{
		"id": "shortest_paws",
		"name": "Shortest paws",
		"description": "Finish a 5x5 or larger campaign walk in the fewest possible moves.",
		"incremental": false,
		"target": 1,
		"hidden": true,
		"points": 50,
	},
]

static func by_id(internal_id: String) -> Dictionary:
	for entry: Dictionary in ROSTER:
		if entry.id == internal_id:
			return entry
	return {}

static func default_provider_ids() -> Dictionary:
	var android := {}
	var ios := {}
	for entry: Dictionary in ROSTER:
		var key: String = entry.id
		android[key] = ""
		ios[key] = "org.turingpath.ach." + key
	return {"android": android, "ios": ios}

static func max_board_size(level: Dictionary) -> int:
	var largest := int(level.get("size", 0))
	for i in level.get("boards", []).size():
		largest = maxi(largest, Rules.side(level, i))
	return largest

static func record_perfect_walk(profile: ConfigFile, level: Dictionary, turns: int, minimum: int) -> bool:
	if minimum <= 0 or turns != minimum or max_board_size(level) < 5:
		return false
	if bool(profile.get_value("achievements", "shortest_paws", false)):
		return false
	profile.set_value("achievements", "shortest_paws", true)
	return true

static func evaluate(book: Designs, profile: ConfigFile, complete: Dictionary) -> Dictionary:
	var originals_count := book.originals.size()
	var campaign_done := 0
	var places_visited := {}
	var mexico_done := false
	for idx_variant: Variant in complete:
		if not (idx_variant is int):
			continue
		var idx: int = idx_variant
		if idx < 0 or idx >= originals_count:
			continue
		campaign_done += 1
		var place: String = book.originals[idx].place
		places_visited[place] = true
		if place in Catalog.MEXICO:
			mexico_done = true

	var daily_days := profile.get_section_keys("daily").size() if profile.has_section("daily") else 0
	var balls := maxi(0, int(profile.get_value("stats", "balls", 0)))
	var dig := maxi(0, int(profile.get_value("stats", "dig", 0)))
	var pen := maxi(0, int(profile.get_value("stats", "pen", 0)))
	var hoop := maxi(0, int(profile.get_value("stats", "hoop", 0)))
	var unlocked_milestones := maxi(0, book.unlocked.size() - 1)
	var consecutive := maxi(0, book.bandana_progress)
	var perfect_walk := bool(profile.get_value("achievements", "shortest_paws", false))

	var progress_by_id := {
		"first_walk": mini(campaign_done, 1),
		"first_bandana": mini(consecutive, 10),
		"first_daily": mini(daily_days, 1),
		"fetch_25": balls,
		"home_and_park": mini(consecutive, 40),
		"dig_10": dig,
		"herd_10": pen,
		"agility_25": hoop,
		"daily_7": daily_days,
		"mexico_bound": 1 if mexico_done else 0,
		"tour_one": mini(consecutive, 200),
		"all_places": places_visited.size(),
		"tour_two": mini(consecutive, 520),
		"all_bandanas": unlocked_milestones,
		"whole_trail": campaign_done,
		"shortest_paws": 1 if perfect_walk else 0,
	}

	var result := {}
	for entry: Dictionary in ROSTER:
		var id: String = entry.id
		var target: int = entry.target
		var raw_steps: int = progress_by_id.get(id, 0)
		var steps := clampi(raw_steps, 0, target)
		result[id] = {
			"id": id,
			"name": entry.name,
			"description": entry.description,
			"incremental": entry.incremental,
			"hidden": entry.hidden,
			"points": entry.points,
			"steps": steps,
			"target": target,
			"unlocked": steps >= target,
		}
	return result

## Produce only forward-moving provider operations above the local high-water
## mark. Guarantees setSteps is never called with <= 0 and avoids duplicate API
## quota spend on unchanged state.
static func diff_sync(evaluated: Dictionary, synced_state: Dictionary) -> Array[Dictionary]:
	var ops: Array[Dictionary] = []
	for entry: Dictionary in ROSTER:
		var id: String = entry.id
		if not evaluated.has(id):
			continue
		var current: Dictionary = evaluated[id]
		var prev: Dictionary = synced_state.get(id, {})
		var prev_unlocked := bool(prev.get("unlocked", false))
		var prev_steps := int(prev.get("steps", 0))
		if bool(current.incremental):
			var steps: int = clampi(int(current.steps), 0, int(current.target))
			if steps > 0 and steps > prev_steps:
				ops.append({
					"id": id,
					"op": "set_steps",
					"steps": steps,
					"unlocked": bool(current.unlocked),
				})
		else:
			if bool(current.unlocked) and not prev_unlocked:
				ops.append({
					"id": id,
					"op": "unlock",
					"steps": int(current.target),
					"unlocked": true,
				})
	return ops

static func validate_roster() -> String:
	var seen_ids := {}
	var seen_names := {}
	var total_points := 0
	var revealed_count := 0
	for entry: Dictionary in ROSTER:
		var id: String = entry.get("id", "")
		var label: String = entry.get("name", "")
		var pts: int = entry.get("points", 0)
		var target: int = entry.get("target", 0)
		var incremental: bool = bool(entry.get("incremental", false))
		if id.is_empty() or seen_ids.has(id):
			return "Duplicate or empty achievement id: " + id
		if label.is_empty() or seen_names.has(label):
			return "Duplicate or empty achievement name: " + label
		if pts < MIN_POINTS or pts > MAX_POINTS or pts % 5 != 0:
			return "Invalid points for %s: %d" % [id, pts]
		if incremental and (target < MIN_INCREMENTAL_STEPS or target > MAX_INCREMENTAL_STEPS):
			return "Invalid incremental target for %s: %d" % [id, target]
		if not bool(entry.get("hidden", false)):
			revealed_count += 1
		seen_ids[id] = true
		seen_names[label] = true
		total_points += pts
	if total_points > MAX_TOTAL_POINTS:
		return "Total points %d exceed Play Games cap %d" % [total_points, MAX_TOTAL_POINTS]
	if revealed_count < MIN_REVEALED_COUNT:
		return "Revealed achievements %d below baseline %d" % [revealed_count, MIN_REVEALED_COUNT]
	return ""
