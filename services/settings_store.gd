extends Node

## Reactive device settings store (sound, ambient_motion, travel_motion, tabletop).
signal setting_changed(key: String, value: Variant)

var sound_enabled: bool = true:
	set(value):
		if sound_enabled != value:
			sound_enabled = value
			setting_changed.emit("sound", sound_enabled)

var ambient_motion: bool = true:
	set(value):
		if ambient_motion != value:
			ambient_motion = value
			setting_changed.emit("ambient", ambient_motion)

var travel_motion: bool = true:
	set(value):
		if travel_motion != value:
			travel_motion = value
			setting_changed.emit("travel", travel_motion)

var tabletop: bool = false:
	set(value):
		if tabletop != value:
			tabletop = value
			setting_changed.emit("fold", tabletop)

func apply_from_config(cfg: ConfigFile) -> void:
	sound_enabled = bool(cfg.get_value("audio", "effects", true))
	ambient_motion = bool(cfg.get_value("motion", "ambient", true))
	travel_motion = bool(cfg.get_value("motion", "travel", true))

func write_to_config(cfg: ConfigFile) -> void:
	cfg.set_value("audio", "effects", sound_enabled)
	cfg.set_value("motion", "ambient", ambient_motion)
	cfg.set_value("motion", "travel", travel_motion)

func reset() -> void:
	sound_enabled = true
	ambient_motion = true
	travel_motion = true
	tabletop = false
