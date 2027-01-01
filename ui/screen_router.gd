class_name ScreenRouter
extends Control

## Modular SceneTree screen & modal router with Tween transitions supporting
## deterministic custom_step(delta) advancement in automated tests.
signal screen_changed(from_id: String, to_id: String)
signal modal_pushed(modal_id: String)
signal modal_popped(modal_id: String)

var _factories: Dictionary[String, PackedScene] = {}
var _active_id := ""
var _active_node: Control = null
var _modal_stack: Array[Dictionary] = []
var _transition_tween: Tween = null
var ambient_motion := true

## The illustrated views share one persistent canvas. Navigate without
## rebuilding its board, input focus or in-progress travel animations.
func mount_canvas(canvas: Control, initial: String) -> void:
	assert(_active_node == null)
	_active_node = canvas
	_active_id = initial
	add_child(canvas)

func navigate_canvas(id: String) -> void:
	if id == _active_id:
		return
	var previous := _active_id
	clear_modals()
	_active_id = id
	screen_changed.emit(previous, id)

func register_screen(id: String, scene: PackedScene) -> void:
	_factories[id] = scene

func active_screen_id() -> String:
	return _active_id

func active_screen() -> Control:
	return _active_node

func modal_count() -> int:
	return _modal_stack.size()

func goto(id: String, animate := true) -> Control:
	if not _factories.has(id):
		push_error("ScreenRouter: unknown screen '%s'" % id)
		return null
	var prev := _active_id
	clear_modals()
	if _active_node != null and is_instance_valid(_active_node):
		remove_child(_active_node)
		_active_node.queue_free()
		_active_node = null
	var next := _factories[id].instantiate() as Control
	next.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(next)
	_active_id = id
	_active_node = next
	_start_entrance(next, animate and ambient_motion)
	screen_changed.emit(prev, id)
	return next

func push_modal(id: String, animate := true) -> Control:
	if not _factories.has(id):
		push_error("ScreenRouter: unknown modal '%s'" % id)
		return null
	var modal := _factories[id].instantiate() as Control
	modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(modal)
	_modal_stack.append({"id": id, "node": modal})
	_start_entrance(modal, animate and ambient_motion)
	modal_pushed.emit(id)
	return modal

func pop_modal() -> void:
	if _modal_stack.is_empty():
		return
	var top: Dictionary = _modal_stack.pop_back()
	var node: Control = top.node
	if is_instance_valid(node):
		remove_child(node)
		node.queue_free()
	modal_popped.emit(str(top.id))

func clear_modals() -> void:
	while not _modal_stack.is_empty():
		pop_modal()

func _start_entrance(target: Control, animate: bool) -> void:
	if _transition_tween != null and _transition_tween.is_valid():
		_transition_tween.kill()
	if not animate:
		target.modulate.a = 1.0
		return
	target.modulate.a = 0.0
	_transition_tween = create_tween()
	_transition_tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_transition_tween.tween_property(target, "modulate:a", 1.0, 0.18)

func step_transition(delta: float) -> void:
	if _transition_tween != null and _transition_tween.is_valid():
		_transition_tween.custom_step(delta)
