@tool
class_name TuringThemeBuilder
extends RefCounted

## Builds the shared Turing Path Godot Theme with semantic StyleBoxFlat
## variations matching the warm enamel, wood, parchment, and gold palette.
const TEAL := Color("#164941")
const GREEN := Color("#166556")
const MILK := Color("#fffcf1")
const PAGE := Color("#f9f6e9")
const SUB := Color("#436459")
const MUTED := Color("#e4ecdd")
const LINE := Color("#ccd8c7")
const GOLD := Color("#ffce68")
const RUST := Color("#934821")
const SPRUCE := Color("#103e3b")
const PARCHMENT := Color("#fff4d7")
const NIGHT := Color("#282132")
const PLUM := Color("#502d38")
const WHITE := Color("#fffae9")
const LEATHER := Color("#87402d")
const FOCUS_RING := Color("#67b9b1")

static func make_box(bg: Color, radius: int, stroke := Color.TRANSPARENT, border_w := 1, bottom_shadow := 0, margin := 4) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.set_corner_radius_all(radius)
	if stroke.a > 0.0:
		box.set_border_width_all(border_w)
		box.border_color = stroke
	if bottom_shadow > 0:
		box.border_width_bottom = maxi(box.border_width_bottom, bottom_shadow)
		box.border_color = stroke if stroke.a > 0.0 else bg.darkened(0.24)
	box.set_content_margin_all(margin)
	return box

static func _register_button_variation(theme: Theme, type_name: StringName, bg: Color, fg: Color, radius := 9, border := Color.TRANSPARENT) -> void:
	if type_name != &"Button" and type_name != &"OptionButton":
		theme.set_type_variation(type_name, &"Button")
	var normal := make_box(bg, radius, border, 1 if border.a > 0.0 else 0, 2, 6)
	var hover := make_box(bg.lerp(GOLD, 0.17), radius, border, 1 if border.a > 0.0 else 0, 2, 6)
	var pressed := make_box(bg.darkened(0.12), radius, border, 1 if border.a > 0.0 else 0, 1, 6)
	var disabled := make_box(bg.lerp(PAGE, 0.58), radius, border, 1 if border.a > 0.0 else 0, 0, 6)
	var focus := make_box(Color.TRANSPARENT, radius, FOCUS_RING, 2, 0, 6)
	theme.set_stylebox(&"normal", type_name, normal)
	theme.set_stylebox(&"hover", type_name, hover)
	theme.set_stylebox(&"pressed", type_name, pressed)
	theme.set_stylebox(&"hover_pressed", type_name, pressed)
	theme.set_stylebox(&"disabled", type_name, disabled)
	theme.set_stylebox(&"focus", type_name, focus)
	for key: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_hover_pressed_color", &"font_focus_color"]:
		theme.set_color(key, type_name, fg)
	theme.set_color(&"font_disabled_color", type_name, Color("#5b7168"))

static func build() -> Theme:
	var theme := Theme.new()
	var title_font: Font = load("res://art/type/Jersey10-Regular.ttf") as Font
	var body_font: Font = load("res://art/type/Nunito-SemiBold.ttf") as Font
	if body_font != null:
		theme.default_font = body_font
	theme.default_font_size = 16

	# Base Button + semantic variations
	_register_button_variation(theme, &"Button", MILK, TEAL, 9, LINE)
	_register_button_variation(theme, &"PrimaryButton", GOLD, PLUM, 10, Color("#db802f"))
	_register_button_variation(theme, &"ActionButton", GREEN, MILK, 9, Color.TRANSPARENT)
	_register_button_variation(theme, &"MutedButton", MUTED, TEAL, 9, Color.TRANSPARENT)
	_register_button_variation(theme, &"DangerButton", RUST, MILK, 9, Color.TRANSPARENT)

	# Panels & semantic plaque variations
	theme.set_stylebox(&"panel", &"Panel", make_box(MILK, 12, LINE, 1, 0, 8))
	theme.set_stylebox(&"panel", &"PanelContainer", make_box(MILK, 12, LINE, 1, 0, 10))
	theme.set_type_variation(&"ParchmentPlaque", &"PanelContainer")
	theme.set_stylebox(&"panel", &"ParchmentPlaque", make_box(PARCHMENT, 10, NIGHT, 2, 4, 12))
	theme.set_type_variation(&"WoodSign", &"PanelContainer")
	theme.set_stylebox(&"panel", &"WoodSign", make_box(SPRUCE, 10, Color("#e0a254"), 3, 4, 10))
	theme.set_type_variation(&"LeatherBar", &"PanelContainer")
	theme.set_stylebox(&"panel", &"LeatherBar", make_box(LEATHER, 8, Color("#49262c"), 2, 3, 8))

	# Labels & typography variations
	theme.set_color(&"font_color", &"Label", TEAL)
	theme.set_type_variation(&"HeadingLabel", &"Label")
	if title_font != null:
		theme.set_font(&"font", &"HeadingLabel", title_font)
	theme.set_font_size(&"font_size", &"HeadingLabel", 34)
	theme.set_color(&"font_color", &"HeadingLabel", WHITE)
	theme.set_type_variation(&"CaptionLabel", &"Label")
	theme.set_color(&"font_color", &"CaptionLabel", SUB)
	theme.set_font_size(&"font_size", &"CaptionLabel", 15)

	# LineEdit
	var field_normal := make_box(MILK, 8, LINE, 1, 0, 6)
	field_normal.content_margin_left = 11
	field_normal.content_margin_right = 10
	theme.set_stylebox(&"normal", &"LineEdit", field_normal)
	theme.set_stylebox(&"focus", &"LineEdit", make_box(MILK, 8, GREEN, 2, 0, 6))
	theme.set_color(&"font_color", &"LineEdit", TEAL)
	theme.set_color(&"font_placeholder_color", &"LineEdit", SUB)
	theme.set_color(&"caret_color", &"LineEdit", GREEN)
	theme.set_color(&"selection_color", &"LineEdit", GREEN)
	theme.set_color(&"font_selected_color", &"LineEdit", WHITE)

	# OptionButton & PopupMenu
	_register_button_variation(theme, &"OptionButton", MILK, TEAL, 9, LINE)
	var popup_box := make_box(MILK, 10, GREEN, 1, 0, 8)
	theme.set_stylebox(&"panel", &"PopupMenu", popup_box)
	theme.set_stylebox(&"hover", &"PopupMenu", make_box(GOLD, 7, Color.TRANSPARENT, 0, 0, 4))
	theme.set_color(&"font_color", &"PopupMenu", TEAL)
	theme.set_color(&"font_hover_color", &"PopupMenu", TEAL)
	theme.set_constant(&"v_separation", &"PopupMenu", 18)
	theme.set_constant(&"h_separation", &"PopupMenu", 8)

	# RichTextLabel
	theme.set_color(&"default_color", &"RichTextLabel", TEAL)
	return theme
