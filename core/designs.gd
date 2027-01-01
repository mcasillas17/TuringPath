@tool
extends RefCounted

const Catalog := preload("res://core/catalog.gd")
const Solver := preload("res://core/solver.gd")
const Rules := preload("res://core/rules.gd")
const Items := preload("res://core/items.gd")

const BANDANAS := {
	"home":"Red Heart", "park":"Tennis Ball", "snow":"Snowman",
	"redmond":"Evergreen", "kirkland":"Little Sail", "seattle":"Rain Cloud",
	"alki":"Sea Star", "orchard":"Honeycrisp", "xochimilco":"Water Lily",
	"san_angel":"Dahlia", "museo":"Jade Diamond", "ajusco":"Summit",
	"coyoacan":"Blue Butterfly", "marquesa":"Golden Paw",
	"bainbridge":"Island Ferry", "orcas":"Orca Tail"
}
const MILESTONES := {
	10:"park", 40:"redmond", 50:"kirkland", 55:"bainbridge", 60:"seattle",
	70:"alki", 76:"orcas", 80:"orchard", 100:"snow", 120:"xochimilco",
	135:"coyoacan", 145:"san_angel", 150:"museo", 160:"ajusco", 180:"marquesa"
}
# Bound sparse file names while leaving room for custom designs.
const MAX_LEVELS := 9999
var unlocked: Array[String] = ["home"]
var recent_bandanas: Array[String] = []
var bandana_progress := 0
var favorite := "auto"
var favorite_updated_at := 0
var wardrobe_error := ""
var progress_error := ""
var _wins := {}
var _optimal := {}
var _won_slots := {}

var current := 0
var answer: Dictionary
var originals: Array = Catalog.campaign()
var levels: Array = []
var saved: Array = []
var folder: String
var _draft_folder: String
var _readonly := false
var latest_draft := -1
var _errors := {}
var _seen := {}
var _win_keys := {}

func _init(path: String = "", readonly := false) -> void:
	_readonly = readonly
	folder = path
	if path.is_empty():
		folder = "res://levels/edits" if OS.has_feature("editor") else "user://edits"
	# A source checkout can be replaced on update. Keep recovery data outside it.
	_draft_folder = "user://edits" if path.is_empty() else path
	_load_progress()
	levels = originals.duplicate(false)
	if path.is_empty() and not OS.has_feature("editor"):
		_load_files("res://levels/edits",false)
	if folder != _draft_folder:
		_load_files(_draft_folder, false)
	_load_files(folder, false)
	saved = levels.duplicate(false)
	_advance_bandanas()
	_load_wardrobe()
	if not _readonly:
		_load_files(_draft_folder, true)
	select(maxi(0,latest_draft))

func _detach(slot: int) -> void:
	if _readonly or slot < 0 or slot >= levels.size():
		return
	var lvl: Variant = levels[slot]
	if (slot < originals.size() and is_same(lvl, originals[slot])) or (slot < saved.size() and is_same(lvl, saved[slot])):
		levels[slot] = lvl.duplicate(true)

func _invalidate_win_key(slot: int) -> void:
	_win_keys.erase([slot, false])
	_win_keys.erase([slot, true])

func _load_files(directory: String, drafts: bool) -> void:
	if not DirAccess.dir_exists_absolute(directory):
		return
	var prefix := "draft_" if drafts else "level_"
	var latest_time := -1.0
	for name in DirAccess.get_files_at(directory):
		if not name.begins_with(prefix) or not name.ends_with(".json"):
			continue
		var slot := name.trim_prefix(prefix).trim_suffix(".json").to_int()-1
		if slot < 0 or slot >= MAX_LEVELS or name != prefix + "%03d.json" % (slot+1):
			continue
		var path := directory.path_join(name)
		var raw := FileAccess.get_file_as_string(path)
		_seen[path] = raw
		var data := Catalog.decode(JSON.parse_string(raw),drafts)
		if data.is_empty() or (not drafts and Solver.campaign_answer(slot, data).minimum < 0):
			push_warning("Ignoring invalid puzzle " + path)
			continue
		var stamp := float(data.get("_edited_at",0.0))
		data.erase("_edited_at")
		while levels.size() <= slot:
			levels.append(fresh(levels.size()))
			if drafts:
				saved.append({})
		levels[slot] = data
		_invalidate_win_key(slot)
		if drafts and data != saved[slot] and stamp >= latest_time:
			latest_time = stamp
			latest_draft = slot

func active() -> Dictionary:
	_detach(current)
	return levels[current]

func select(index: int) -> void:
	current = clampi(index, 0, levels.size() - 1)
	analyze()

## Navigation is local to the workbench, independent of puzzle checkpoints.
func last_view() -> Dictionary:
	var path := _draft_folder.path_join("workbench.json")
	if not FileAccess.file_exists(path):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		return {}
	var data: Dictionary = json.data
	if not Catalog.whole(data.get("level")) or data.level < 1 or data.level > levels.size():
		return {}
	if data.get("mode") not in ["play", "editor"]:
		return {}
	return {"index": int(data.level) - 1, "editing": data.mode == "editor"}

func remember_view(editing: bool) -> void:
	var path := _draft_folder.path_join("workbench.json")
	var issue := _write(path, {"level": current + 1, "mode": "editor" if editing else "play"})
	if not issue.is_empty():
		push_warning("Could not remember the current level and mode. " + issue)

## Keep a win for each version of a puzzle. Scenery, names, and the order
## in which equivalent tiles were painted do not change the puzzle.
func _win_key(index: int, checkpoint := false) -> String:
	var level: Dictionary = saved[index] if checkpoint else levels[index]
	var same_saved := checkpoint or (index < saved.size() and is_same(level, saved[index]))
	var key := [index, same_saved]
	if _win_keys.has(key):
		return _win_keys[key]
	var boards: Array = level.boards.duplicate(true)
	for board: Dictionary in boards:
		board.balls.sort()
		board.blocked.sort()
		if board.get("size") == level["size"]:
			board.erase("size")
	var layout := JSON.stringify([level["size"],level.extra,boards])
	var digest := "%d:%s" % [index+1,layout.sha256_text()]
	_win_keys[key] = digest
	return digest

func completed(index: int) -> bool:
	# Skip layout copies and hashing for puzzles the player has never solved.
	return _won_slots.has(index) and _wins.has(_win_key(index))

func is_optimal(index: int) -> bool:
	return _won_slots.has(index) and _optimal.has(_win_key(index))

func _load_progress() -> void:
	var path := _draft_folder.path_join("progress.json")
	if not FileAccess.file_exists(path):
		return
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary or not json.data.get("completed") is Array:
		progress_error = "Couldn’t read saved progress."
		return
	for key: Variant in json.data.completed:
		if key is String:
			_wins[key] = true
			_won_slots[key.get_slice(":",0).to_int()-1] = true
	if json.data.get("optimal") is Array:
		for key: Variant in json.data.optimal:
			if key is String:
				_optimal[key] = true

func record_completion(turns := -1) -> void:
	var key := _win_key(current)
	var minimum: int = int(answer.get("minimum", -1))
	var optimal := turns > 0 and minimum > 0 and turns <= minimum
	if _wins.has(key) and (not optimal or _optimal.has(key)) and progress_error.is_empty():
		return
	# Merge wins from another playtest before replacing the local file.
	progress_error = ""
	_load_progress()
	_wins[key] = true
	_won_slots[current] = true
	if optimal:
		_optimal[key] = true
	var path := _draft_folder.path_join("progress.json")
	if not progress_error.is_empty():
		var backup := path + ".%d.bak" % Time.get_unix_time_from_system()
		if DirAccess.copy_absolute(path,backup) != OK:
			return
	progress_error = _write(path,{"completed":_wins.keys(),"optimal":_optimal.keys()})
	if not progress_error.is_empty():
		push_warning("Couldn’t save level progress. " + progress_error)

# Only consecutive wins on saved campaign layouts count. An old playtest
# may have several later wins waiting behind the same unfinished walk.
func _advance_bandanas() -> Array[String]:
	var earned: Array[String] = []
	while bandana_progress < originals.size() and _won_slots.has(bandana_progress):
		if not _wins.has(_win_key(bandana_progress,true)):
			break
		bandana_progress+=1
		if MILESTONES.has(bandana_progress):
			var style: String = MILESTONES[bandana_progress]
			unlocked.append(style)
			earned.append(style)
	return earned

# Old wardrobe files may list rewards from jumping ahead. The progress
# file owns the unlocks. Only restore a preference the player can wear.
func _load_wardrobe() -> void:
	var path := _draft_folder.path_join("wardrobe.json")
	if not FileAccess.file_exists(path):
		return
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		return
	var data: Dictionary = json.data
	var choice: Variant = data.get("favorite")
	if choice is String and (choice == "auto" or choice in unlocked):
		favorite = choice
	var stamp: Variant = data.get("favorite_updated_at")
	if Catalog.whole(stamp) and int(stamp) >= 0:
		favorite_updated_at = int(stamp)

func _save_wardrobe() -> void:
	var path := _draft_folder.path_join("wardrobe.json")
	var payload := {"unlocked": unlocked, "favorite": favorite}
	if favorite_updated_at > 0:
		payload["favorite_updated_at"] = favorite_updated_at
	wardrobe_error = _write(path, payload)
	if not wardrobe_error.is_empty():
		push_warning("Couldn’t save Turing’s bandanas. " + wardrobe_error)

func award_bandana() -> String:
	recent_bandanas = _advance_bandanas()
	if not recent_bandanas.is_empty():
		_save_wardrobe()
		return recent_bandanas.back()
	return ""

func choose_bandana(style: String) -> void:
	if style != "auto" and style not in unlocked:
		return
	favorite = style
	favorite_updated_at = int(Time.get_unix_time_from_system())
	_save_wardrobe()

func campaign_wins() -> Array[String]:
	var result: Array[String] = []
	for raw_key: Variant in _wins.keys():
		if not (raw_key is String):
			continue
		var key: String = raw_key
		var slot_str: String = key.get_slice(":", 0)
		if not slot_str.is_valid_int():
			continue
		var slot: int = slot_str.to_int()
		if slot >= 1 and slot <= originals.size():
			result.append(key)
	result.sort()
	return result

func recompute_bandanas() -> Array[String]:
	var before := unlocked.duplicate()
	bandana_progress = 0
	unlocked.assign(["home"])
	_advance_bandanas()
	if favorite != "auto" and favorite not in unlocked:
		favorite = "auto"
	var added: Array[String] = []
	for style: String in unlocked:
		if style not in before:
			added.append(style)
	if unlocked != before:
		_save_wardrobe()
	return added

func merge_completed(remote_keys: Array) -> Dictionary:
	progress_error = ""
	_load_progress()
	var added := 0
	for raw_item: Variant in remote_keys:
		if not (raw_item is String):
			continue
		var item: String = raw_item
		if item.get_slice_count(":") != 2:
			continue
		var slot_str: String = item.get_slice(":", 0)
		var digest: String = item.get_slice(":", 1)
		if not slot_str.is_valid_int() or str(slot_str.to_int()) != slot_str:
			continue
		var slot: int = slot_str.to_int()
		if slot < 1 or slot > originals.size() or digest.length() != 64 or not digest.is_valid_hex_number(false):
			continue
		if not _wins.has(item):
			_wins[item] = true
			_won_slots[slot - 1] = true
			added += 1
	if added > 0:
		var path := _draft_folder.path_join("progress.json")
		progress_error = _write(path, {"completed": _wins.keys()})
		if not progress_error.is_empty():
			push_warning("Couldn’t save merged progress. " + progress_error)
	var newly_unlocked := recompute_bandanas()
	return {
		"added": added,
		"newly_unlocked": newly_unlocked,
		"unlocked": unlocked.duplicate(),
		"bandana_progress": bandana_progress,
	}

func apply_merged_favorite(new_favorite: String, new_updated_at: int) -> void:
	var clean := new_favorite if (new_favorite == "auto" or new_favorite in unlocked) else "auto"
	var clean_time := maxi(0, new_updated_at)
	if clean != favorite or clean_time != favorite_updated_at:
		favorite = clean
		favorite_updated_at = clean_time
		_save_wardrobe()

func outfit_for(theme: String) -> String:
	if favorite in unlocked:
		return favorite
	return theme if theme in unlocked else "home"

func outfit(preview: bool) -> String:
	if preview and favorite=="auto":
		return active().place
	return outfit_for(active().place)

func analyze() -> void:
	answer = Solver.campaign_answer(current,active())

func _edited() -> void:
	_win_keys.erase([current, false])
	_sync_draft()
	analyze()

func dirty() -> bool:
	return levels[current] != saved[current]

static func empty_board(side: int) -> Dictionary:
	return {"start":side*(side-1), "goal":side-1, "blocked":[], "balls":[]}

static func fresh(index: int) -> Dictionary:
	return {"title":"Puzzle %02d" % (index+1), "size":4, "place":"home",
		"extra":2, "boards":[empty_board(4)]}

func create(template: Dictionary = {}) -> void:
	if levels.size() >= MAX_LEVELS:
		return
	levels.append(fresh(levels.size()) if template.is_empty() else template.duplicate(true))
	saved.append({})
	select(levels.size()-1)
	_sync_draft()

func adjust_extra(delta: int) -> void:
	active().extra = clampi(active().extra + delta, 1, 20)
	_edited()

func rename_level(new_title: String) -> void:
	active().title = new_title.strip_edges().left(32)
	_sync_draft()

func toggle_place() -> void:
	var places := Catalog.PLACES.keys()
	active().place = places[(places.find(active().place)+1)%places.size()]
	_sync_draft()

func add_floor() -> void:
	if active().boards.size() == 1:
		active().boards.append(empty_board(active()["size"]))
		_edited()

func remove_floor() -> void:
	if active().boards.size() == 2:
		active().boards.pop_back()
		_edited()

func paint(board_id: int, tile: int, brush: String) -> void:
	if board_id < 0 or board_id >= active().boards.size():
		return
	var side := Rules.side(active(),board_id)
	if tile < 0 or tile >= side*side:
		return
	var board: Dictionary = active().boards[board_id]
	if brush not in ["Start", "Goal", "Ball", "Block", "Erase"] and brush not in Rules.TOWER_PARTS and not Items.valid(brush):
		return
	if board.has("items"):
		if brush=="plate" and "plate" in board.items.values():
			board.items.erase(board.items.find_key("plate"))
		board.items.erase(tile)
		if board.items.is_empty():
			board.erase("items")
	board.balls.erase(tile)
	board.blocked.erase(tile)
	if board.has("tower"):
		var part: Variant = board.tower.find_key(tile)
		if part != null:
			board.tower.erase(part)
		if board.tower.is_empty():
			board.erase("tower")
	if board.start == tile:
		board.start = -1
	if board.goal == tile:
		board.goal = -1
	match brush:
		"Start": board.start = tile
		"Goal": board.goal = tile
		"Ball": board.balls.append(tile)
		"Block": board.blocked.append(tile)
		_:
			if brush in Rules.TOWER_PARTS:
				if not board.has("tower"):
					board.tower = {}
				board.tower[brush] = tile
			elif Items.valid(brush):
				if not board.has("items"):
					board.items = {}
				board.items[tile] = brush
	_edited()

## Exchange the two addresses in one edit. Keep the ball indices stable, as
## they identify the bits used by the solver. Equal contents are a no-op.
func swap_tiles(board_id: int, first: int, second: int) -> void:
	var level := active()
	if board_id < 0 or board_id >= level.boards.size() or first == second:
		return
	var side := Rules.side(level,board_id)
	var count := side*side
	if mini(first, second) < 0 or maxi(first, second) >= count:
		return
	var board: Dictionary = level.boards[board_id]
	var exchange := {first: second, second: first}
	if board.has("items"):
		var swapped := {}
		for tile: int in board.items:
			swapped[exchange.get(tile,tile)] = board.items[tile]
		board.items = swapped
	for key in ["start", "goal"]:
		if board[key] in exchange:
			board[key] = exchange[board[key]]
	if board.has("tower"):
		for key: String in board.tower:
			if board.tower[key] in exchange:
				board.tower[key] = exchange[board.tower[key]]
	for key in ["balls", "blocked"]:
		var cells: Array = board[key]
		if first in cells and second in cells:
			continue
		for i in cells.size():
			if cells[i] in exchange:
				cells[i] = exchange[cells[i]]
	_edited()

## Resize one board in the editor. Calling resize(n) still resizes both.
func resize(new_size: int, board_id := -1) -> void:
	var level := active()
	if new_size < 4 or new_size > 8 or board_id < -1 or board_id >= level.boards.size():
		return
	var sizes := []
	for i in level.boards.size():
		var old_size := Rules.side(level,i)
		var requested := new_size if board_id in [-1,i] else old_size
		sizes.append(requested)
		if requested == old_size:
			continue
		var board: Dictionary = level.boards[i]
		if board.has("items"):
			var moved_items := {}
			for tile: int in board.items:
				var moved := remap_cell(tile,old_size,new_size)
				if moved >= 0:
					moved_items[moved] = board.items[tile]
			if moved_items.is_empty():
				board.erase("items")
			else:
				board.items = moved_items
		for key in ["start", "goal"]:
			board[key] = remap_cell(board[key], old_size, new_size)
		if board.has("tower"):
			for key: String in board.tower.keys():
				var moved := remap_cell(board.tower[key],old_size,new_size)
				if moved < 0:
					board.tower.erase(key)
				else:
					board.tower[key] = moved
			if board.tower.is_empty():
				board.erase("tower")
		for key in ["balls", "blocked"]:
			var kept := []
			for cell: int in board[key]:
				var new_id := remap_cell(cell, old_size, new_size)
				if new_id >= 0:
					kept.append(new_id)
			board[key] = kept
	level["size"] = sizes[0]
	for i in sizes.size():
		if sizes[i] == sizes[0]:
			level.boards[i].erase("size")
		else:
			level.boards[i]["size"] = sizes[i]
	_edited()

static func remap_cell(id: int, from: int, to: int) -> int:
	var x := id % from
	var y := floori(float(id)/from)
	return -1 if id < 0 or x >= to or y >= to else x + y*to

func _path(directory: String, prefix: String) -> String:
	return directory.path_join("%s_%03d.json" % [prefix,current+1])

func _unchanged(path: String) -> bool:
	if FileAccess.file_exists(path):
		return _seen.get(path) == FileAccess.get_file_as_string(path)
	return not _seen.has(path)

func _write(path: String, data: Dictionary) -> String:
	var status := DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	if status != OK:
		return error_string(status)
	var temp := path + ".%d.tmp" % OS.get_process_id()
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return error_string(FileAccess.get_open_error())
	var raw := JSON.stringify(data,"  ") + "\n"
	file.store_string(raw)
	file.flush()
	var write_error := file.get_error()
	file.close()
	if write_error != OK:
		return error_string(write_error)
	status = DirAccess.rename_absolute(temp,path)
	if status != OK:
		return error_string(status)
	_seen[path] = raw
	return ""

func draft_error() -> String:
	return _errors.get(current,"")

func has_previous() -> bool:
	return FileAccess.file_exists(_path(_draft_folder,"previous"))

func restore_previous() -> String:
	if not has_previous():
		return "No previous save for this level."
	var path := _path(_draft_folder,"previous")
	var data := Catalog.decode(JSON.parse_string(FileAccess.get_file_as_string(path)))
	if data.is_empty():
		return "Couldn’t open the previous save."
	levels[current] = data
	_edited()
	return draft_error()

func _can_update() -> bool:
	return _unchanged(_path(_draft_folder,"draft")) and _unchanged(_path(folder,"level")) and _unchanged(_path(_draft_folder,"level"))

func _sync_draft() -> void:
	var draft := _path(_draft_folder,"draft")
	_errors.erase(current)
	if not _can_update():
		# Another editor has changed this slot. Preserve both versions.
		var copy := _path(_draft_folder,"conflict_%d" % OS.get_process_id())
		var issue := _write(copy,active())
		_errors[current] = "Another window edited this level. Copy saved." if issue.is_empty() else "Couldn’t save copy. " + issue
		return
	var issue := ""
	if dirty():
		var data := active().duplicate(true)
		data["_edited_at"] = Time.get_unix_time_from_system()
		issue = _write(draft,data)
	elif FileAccess.file_exists(draft):
		var result := DirAccess.remove_absolute(draft)
		if result == OK:
			_seen.erase(draft)
		else:
			issue = error_string(result)
	if not issue.is_empty():
		_errors[current] = "Draft not saved. " + issue

func save() -> String:
	if active().title.is_empty():
		return "Give the puzzle a name first."
	if answer.minimum < 0:
		return answer.reason
	var path := _path(folder,"level")
	if not _can_update():
		return "Level changed elsewhere. Reopen to review."
	if not saved[current].is_empty() and dirty():
		var backup_error := _write(_path(_draft_folder,"previous"),saved[current])
		if not backup_error.is_empty():
			return "Backup failed. " + backup_error
	var issue := _write(path,active())
	if not issue.is_empty():
		return "Save failed. " + issue
	if folder != _draft_folder:
		issue = _write(_path(_draft_folder,"level"),active())
		if not issue.is_empty():
			return "Level saved. Backup failed. " + issue
	saved[current] = active().duplicate(true)
	_invalidate_win_key(current)
	if current<bandana_progress:
		bandana_progress=0
		unlocked.assign(["home"])
		_advance_bandanas()
		if favorite not in unlocked:
			favorite="auto"
	_sync_draft()
	return draft_error()

func revert() -> void:
	if saved[current].is_empty():
		levels[current] = fresh(current)
	else:
		levels[current] = saved[current].duplicate(true)
	_edited()

func restore_original() -> void:
	levels[current] = originals[current].duplicate(true) if current < originals.size() else fresh(current)
	_edited()
