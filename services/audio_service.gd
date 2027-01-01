extends Node

## Thin Autoload service wrapping FoleyAudio with AudioBusLayout routing.
const Foley := preload("res://journey/foley.gd")

var foley: FoleyAudio = null

func _ensure_foley() -> FoleyAudio:
	if not is_instance_valid(foley):
		foley = Foley.new()
		add_child(foley)
	return foley

func set_enabled(value: bool) -> void:
	_ensure_foley().enabled = value

func is_enabled() -> bool:
	return _ensure_foley().enabled

func play(event: String) -> void:
	_ensure_foley().play(event)

func override_for_test(custom_foley: FoleyAudio) -> void:
	bind_player(custom_foley)

func bind_player(custom_foley: FoleyAudio) -> void:
	if is_instance_valid(foley) and foley != custom_foley and foley.get_parent() == self:
		foley.queue_free()
	foley = custom_foley
	if foley != null and foley.get_parent() == null:
		add_child(foley)
