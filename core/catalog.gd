@tool
class_name PuzzleCatalog
extends RefCounted

const Rules := preload("res://core/rules.gd")

const PLACES := {
	"home":"Home in Redmond", "park":"Marymoor Park", "snow":"Cascade Pass",
	"redmond":"Downtown Redmond", "kirkland":"Kirkland", "seattle":"Downtown Seattle",
	"alki":"Alki Beach", "orchard":"Washington Orchards", "xochimilco":"Xochimilco",
	"san_angel":"San Ángel", "museo":"Museo de Antropología", "ajusco":"Ajusco", "marquesa":"La Marquesa",
	"coyoacan":"Coyoacán", "bainbridge":"Bainbridge Island", "orcas":"Orcas Island"
}
const MEXICO := ["xochimilco","san_angel","museo","ajusco","marquesa","coyoacan"]

static func campaign() -> Array:
	var book := opening()
	if FileAccess.file_exists("res://levels/journey.json"):
		book.append_array(read_levels("res://levels/journey.json"))
	return book

static func opening() -> Array:
	return read_levels("res://levels/opening.json")

static func read_levels(path: String) -> Array:
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	var result := []
	for entry: Dictionary in raw:
		result.append(decode(entry))
	return result

## Godot parses every JSON number as a float. Restore integral tile indices.
static func decode(value: Variant, draft := false) -> Dictionary:
	if not value is Dictionary or not value.get("title") is String or value.get("place") not in PLACES:
		return {}
	if not value.get("boards") is Array:
		return {}
	for key in ["size", "extra"]:
		if not whole(value.get(key)):
			return {}
		value[key] = int(value[key])
	for board: Variant in value.boards:
		if not board is Dictionary:
			return {}
		if board.has("size"):
			if not whole(board["size"]):
				return {}
			board["size"] = int(board["size"])
		if board.has("items"):
			if not board.items is Dictionary:
				return {}
			var decoded := {}
			for key: Variant in board.items:
				var number := str(key)
				if not number.is_valid_int() or str(number.to_int()) != number:
					return {}
				decoded[number.to_int()] = board.items[key]
			board.items = decoded
		for key in ["start", "goal"]:
			if not whole(board.get(key)):
				return {}
			board[key] = int(board[key])
		if board.has("tower"):
			if not board.tower is Dictionary:
				return {}
			for key: Variant in board.tower:
				if not whole(board.tower[key]):
					return {}
				board.tower[key] = int(board.tower[key])
		for key in ["balls", "blocked"]:
			if not board.get(key) is Array:
				return {}
			for i in board[key].size():
				if not whole(board[key][i]):
					return {}
				board[key][i] = int(board[key][i])
	return value if Rules.problem(value,draft).is_empty() else {}

static func whole(v: Variant) -> bool:
	return (v is float or v is int) and v == int(v)
