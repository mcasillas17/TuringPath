@tool
class_name WalkHudPresenter
extends RefCounted

## Shared gameplay HUD presentation logic (counters, objective labels, exit
## descriptions) used by both Workbench Play mode and Journey Walk views.
const Rules := preload("res://core/rules.gd")
const Items := preload("res://core/items.gd")

static func objective_counts(field: Dictionary) -> Dictionary:
	var kinds: Array = field.get("items", {}).values()
	return {
		"balls": field.balls.size(),
		"dig": kinds.count("dig"),
		"pen": kinds.count("pen"),
		"hoop": kinds.count("hoop")
	}

static func exit_kind(course: Dictionary, floor_id: int) -> String:
	if floor_id + 1 < course.boards.size():
		return "lift" if course.place == "home" else "sign"
	if not course.boards[floor_id].balls.is_empty() and not course.boards[floor_id].has("race"):
		return "basket"
	return "exit" if course.place == "home" else "flag"

static func objective_tags(field: Dictionary) -> PackedStringArray:
	var initial: Array = field.get("items", {}).values()
	var objectives := PackedStringArray()
	if field.has("tower"):
		objectives.append("Ring tower")
	if not field.balls.is_empty():
		objectives.append("Fetch")
	if "pen" in initial:
		objectives.append("Herd")
	if "dig" in initial:
		objectives.append("Dig")
	if "hoop" in initial:
		objectives.append("Agility")
	if objectives.is_empty():
		objectives.append("Find your way")
	return objectives

static func metric_counters(level: Dictionary, run: Rules) -> Array:
	var floor_data: Dictionary = level.boards[run.state.x]
	var initial: Array = floor_data.get("items", {}).values()
	var kinds := run.items.values()
	var remaining := run.limit - run.turns
	var counters := [[str(remaining), "Moves left"]]
	if floor_data.has("tower"):
		counters.append(["%d / 3" % run.stacked(), "Stacked"])
	if not floor_data.balls.is_empty():
		counters.append([str(run.remaining()), "Balls left"])
	if "dig" in initial:
		counters.append([str(kinds.count("dig")), "Mounds"])
	if "hoop" in initial:
		counters.append([str(kinds.count("hoop")), "Hoops"])
	if "pen" in initial:
		counters.append([str(kinds.count("pen")), "Pens left"])
	if counters.size() == 1:
		var n := Rules.side(level, run.state.x)
		var lift: bool = level.boards.size() == 2
		counters.append(["%d / 2" % (run.state.x + 1), "Board"] if lift else ["%d × %d" % [n, n], "Grid"])
	return counters
