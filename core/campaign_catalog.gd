@tool
class_name CampaignCatalog
extends RefCounted

## Read-only campaign repository shared across player launches without
## duplicating all 840 puzzle dictionaries multiple times at startup.
const Catalog := preload("res://core/catalog.gd")
const Solver := preload("res://core/solver.gd")

static var _originals_cache: Array = []

var originals: Array = []
var _chapters: Array[Dictionary] = []

static func shared() -> CampaignCatalog:
	if _originals_cache.is_empty():
		_originals_cache = Catalog.campaign()
	return CampaignCatalog.new(_originals_cache)

static func reset_shared() -> void:
	_originals_cache.clear()

func _init(levels: Array = []) -> void:
	originals = Catalog.campaign() if levels.is_empty() else levels
	_build_chapters()

func _build_chapters() -> void:
	_chapters.clear()
	for i in originals.size():
		var place: String = originals[i].place
		if _chapters.is_empty() or _chapters.back().place != place:
			_chapters.append({"place": place, "start": i, "last": i, "count": 0})
		_chapters.back().last = i

func size() -> int:
	return originals.size()

func level_at(index: int) -> Dictionary:
	return originals[index]

func chapter_templates() -> Array[Dictionary]:
	var copy: Array[Dictionary] = []
	for entry: Dictionary in _chapters:
		copy.append(entry.duplicate())
	return copy

func answer_for(index: int, level: Dictionary) -> Dictionary:
	return Solver.campaign_answer(index, level)

func editable_copy() -> Array:
	return originals.duplicate(true)
