@tool
extends EditorPlugin

var tab: Control

func _enter_tree() -> void:
	tab = preload("res://game/workbench.gd").new()
	tab.editing = true
	tab.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	EditorInterface.get_editor_main_screen().add_child(tab)
	_make_visible(false)

func _exit_tree() -> void:
	if is_instance_valid(tab):
		tab.queue_free()

func _has_main_screen() -> bool:
	return true

func _get_plugin_name() -> String:
	return "Turing Path"

func _make_visible(visible: bool) -> void:
	if is_instance_valid(tab):
		tab.visible = visible

func _get_plugin_icon() -> Texture2D:
	return EditorInterface.get_base_control().get_theme_icon("Grid", "EditorIcons")
