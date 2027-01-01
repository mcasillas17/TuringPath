@tool
class_name AdaptiveSplitContainer
extends Control

## Real Control container wrapping AdaptiveLayout.panes() for phones, tablets,
## and foldable devices (including display cutouts and tabletop posture).
const Layout := preload("res://journey/layout.gd")

signal layout_changed(is_spread: bool)

var primary_pane: Control = null
var secondary_pane: Control = null
var is_spread := false
var tabletop := false

func _ready() -> void:
	primary_pane = get_node_or_null("PrimaryPane") as Control
	if primary_pane == null:
		primary_pane = Control.new()
		primary_pane.name = "PrimaryPane"
		add_child(primary_pane)
	secondary_pane = get_node_or_null("SecondaryPane") as Control
	if secondary_pane == null:
		secondary_pane = Control.new()
		secondary_pane.name = "SecondaryPane"
		add_child(secondary_pane)
	resized.connect(reflow)

func apply_panes(frame: Rect2, cutouts: Array = []) -> void:
	var pages := Layout.panes(frame, cutouts, tabletop and frame.size.y > frame.size.x)
	is_spread = pages.size() > 1
	if primary_pane != null:
		primary_pane.position = pages[0].position
		primary_pane.size = pages[0].size
		primary_pane.visible = true
	if secondary_pane != null:
		secondary_pane.visible = is_spread
		if is_spread:
			secondary_pane.position = pages[1].position
			secondary_pane.size = pages[1].size
	layout_changed.emit(is_spread)

func reflow() -> void:
	if size.x < 1.0 or size.y < 1.0:
		return
	apply_panes(Rect2(Vector2.ZERO, size), [])
