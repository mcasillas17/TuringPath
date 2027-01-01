class_name SettingsScreen
extends Control

## Standalone Control/Container Settings screen built on res://theme/turing_theme.tres
## with full native AccessKit accessibility semantics and SettingsStore sync.
signal closed
signal setting_toggled(key: String, enabled: bool)

@onready var sound_toggle: CheckButton = %SoundToggle
@onready var ambient_toggle: CheckButton = %AmbientToggle
@onready var travel_toggle: CheckButton = %TravelToggle
@onready var tabletop_toggle: CheckButton = %TabletopToggle
@onready var done_button: Button = %DoneButton
@onready var back_button: Button = %BackButton

func _ready() -> void:
	sound_toggle.set_meta(&"ui_id", "sound")
	ambient_toggle.set_meta(&"ui_id", "ambient")
	travel_toggle.set_meta(&"ui_id", "travel")
	tabletop_toggle.set_meta(&"ui_id", "fold")
	done_button.set_meta(&"ui_id", "done")
	back_button.set_meta(&"ui_id", "back")

	sound_toggle.toggled.connect(func(v: bool) -> void: _on_toggle("sound", v))
	ambient_toggle.toggled.connect(func(v: bool) -> void: _on_toggle("ambient", v))
	travel_toggle.toggled.connect(func(v: bool) -> void: _on_toggle("travel", v))
	tabletop_toggle.toggled.connect(func(v: bool) -> void: _on_toggle("fold", v))
	done_button.pressed.connect(func() -> void: closed.emit())
	back_button.pressed.connect(func() -> void: closed.emit())

func bind_values(sound: bool, ambient: bool, travel: bool, fold: bool) -> void:
	sound_toggle.set_pressed_no_signal(sound)
	ambient_toggle.set_pressed_no_signal(ambient)
	travel_toggle.set_pressed_no_signal(travel)
	tabletop_toggle.set_pressed_no_signal(fold)

func _on_toggle(key: String, value: bool) -> void:
	var store: Node = get_node_or_null("/root/SettingsStore") if is_inside_tree() else null
	if store != null:
		match key:
			"sound": store.set("sound_enabled", value)
			"ambient": store.set("ambient_motion", value)
			"travel": store.set("travel_motion", value)
			"fold": store.set("tabletop", value)
	setting_toggled.emit(key, value)
