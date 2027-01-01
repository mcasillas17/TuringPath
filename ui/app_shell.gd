class_name AppShell
extends Control

## Modular SceneTree application shell composing AdaptiveSplitContainer,
## ScreenRouter, and shared Theme for standalone Godot Control screens.
const SHARED_THEME := preload("res://theme/turing_theme.tres")
const SettingsScene := preload("res://ui/screens/settings_screen.tscn")
const ConfirmScene := preload("res://ui/screens/confirm_dialog.tscn")

var split: AdaptiveSplitContainer = null
var router: ScreenRouter = null

func _ready() -> void:
	theme = SHARED_THEME
	split = get_node_or_null("AdaptiveSplit") as AdaptiveSplitContainer
	router = get_node_or_null("ScreenRouter") as ScreenRouter
	if router != null:
		router.register_screen("settings", SettingsScene)
		router.register_screen("confirm", ConfirmScene)

func apply_safe_layout(frame: Rect2, cutouts: Array = [], tabletop := false) -> void:
	if split == null:
		return
	split.tabletop = tabletop
	split.apply_panes(frame, cutouts)
