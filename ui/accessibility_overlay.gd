class_name AccessibilityOverlay
extends Control

## Exposes real Godot Control (Button) nodes with AccessKit accessibility_name,
## bounding rects, and activation signals mirroring JourneyPlayer's active hit
## targets across all 16 screens (for iOS VoiceOver, Android TalkBack, and
## macOS VoiceOver) without interfering with custom drag/swipe pointer gestures.
const LABELS := {
	"play": "Start or continue walking",
	"daily": "Daily Walk",
	"map": "Map",
	"scarf": "Bandanas",
	"book": "Journal",
	"settings": "Settings",
	"help": "Field guide",
	"back": "Back",
	"home": "Back",
	"done": "Done",
	"prev": "Previous",
	"next": "Next",
	"stay": "Stay",
	"exit": "Exit",
	"confirm": "Confirm",
	"show": "Destinations",
	"atlas": "Regional overview",
	"locate": "Recenter on Turing",
	"stamps": "Open stamp book",
	"fold_page": "Close stamp book",
	"playpin": "Play selected walk",
	"explore": "Explore selected place",
	"route": "Return to active campaign walk",
	"washington": "Washington map",
	"mexico": "México map",
	"area_prev": "Previous area",
	"area_next": "Next area",
	"again": "Restart walk",
	"sound": "Toggle sound effects",
	"quiet": "Toggle sound effects",
	"guide": "Field guide",
	"nextwalk": "Next walk",
	"leave": "Map",
	"postcard": "Postcard",
	"retry": "Replay",
	"download": "Save postcard image",
	"wear": "Wear unlocked bandana",
	"equip": "Wear bandana",
	"auto": "Match bandana to location",
	"unlock": "View trail",
	"switch": "Switch between Scrapbook and Keepsakes",
	"heart": "Edit trail profile",
	"save": "Save profile",
	"visit": "View walk on map",
	"turing": "Open Turing’s bandanas",
	"return": "Back",
	"skip": "Skip crossing",
	"land": "Skip travel",
	"power_dash": "Use Dash power",
	"power_diagonal": "Use Diagonal power",
	"power_bark": "Use Bark power"
}

var _pool: Array[Button] = []
var _callbacks: Dictionary = {}
var _used := 0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

static func describe_id(id: String) -> String:
	if LABELS.has(id):
		return LABELS[id]
	if id.begins_with("family_") and id.trim_prefix("family_").is_valid_int():
		return "Family walk %d" % (id.trim_prefix("family_").to_int()+1)
	if id.begins_with("dot"):
		return "Walk %d" % (id.trim_prefix("dot").to_int() + 1)
	if id.begins_with("level"):
		return "Stamp for walk %d" % (id.trim_prefix("level").to_int() + 1)
	if id.begins_with("place"):
		return "Destination %d" % (id.trim_prefix("place").to_int() + 1)
	if id.begins_with("dest"):
		return "Destination entry %d" % (id.trim_prefix("dest").to_int() + 1)
	if id.begins_with("tour"):
		return "Tour %d" % (id.trim_prefix("tour").to_int() + 1)
	return id.replace("_", " ").capitalize()

func sync_hits(hits: Array[Dictionary]) -> void:
	_used = 0
	for hit: Dictionary in hits:
		var id := str(hit.get("id", ""))
		if id.is_empty():
			continue
		var btn: Button
		if _used < _pool.size():
			btn = _pool[_used]
			var prev: Variant = _callbacks.get(btn)
			if prev is Callable and btn.pressed.is_connected(prev):
				btn.pressed.disconnect(prev)
		else:
			btn = Button.new()
			btn.flat = true
			btn.mouse_filter = Control.MOUSE_FILTER_IGNORE
			btn.focus_mode = Control.FOCUS_NONE
			btn.modulate.a = 0.0
			add_child(btn)
			_pool.append(btn)
		_used += 1
		var r: Rect2 = hit.get("surface", Rect2())
		btn.name = "A11y_" + id
		btn.set_meta(&"ui_id", id)
		btn.accessibility_name = describe_id(id)
		btn.accessibility_description = hit.get("description","")
		btn.position = r.position
		btn.size = r.size
		btn.disabled = false
		btn.visible = true
		var cb: Variant = hit.get("call")
		if cb is Callable:
			btn.pressed.connect(cb)
			_callbacks[btn] = cb
	for i in range(_used, _pool.size()):
		var unused := _pool[i]
		unused.visible = false
		unused.disabled = true
		unused.size = Vector2.ZERO
		unused.remove_meta(&"ui_id")

func active_count() -> int:
	return _used
