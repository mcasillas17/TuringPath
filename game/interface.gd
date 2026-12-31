@tool
extends Control

const TEAL := Color("#164941")
const GREEN := Color("#166556")
const MOSS := Color("#c8e9b2")
const MILK := Color("#fffcf1")
const PAGE := Color("#f9f6e9")
const SUB := Color("#436459")
const MUTED := Color("#e4ecdd")
const LINE := Color("#ccd8c7")
const GOLD := Color("#ffce68")
const RUST := Color("#934821")
const SAND := Color("#ffedc7")

var plain := SystemFont.new()
var bold := SystemFont.new()
var ui := Control.new()

func setup_fonts() -> void:
	for font: SystemFont in [plain,bold]:
		font.font_names = PackedStringArray(["Avenir Next", "Nunito", "Trebuchet MS", "DejaVu Sans"])
		font.oversampling = 2.0
	bold.font_weight = 760
	plain.font_weight = 450

func skin(bg: Color, radius: int, stroke := Color.TRANSPARENT) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.set_corner_radius_all(radius)
	box.set_border_width_all(1 if stroke.a > 0 else 0)
	box.border_color = stroke
	return box

func place(node: Control, r: Rect2) -> void:
	ui.add_child(node)
	node.position = r.position.round()
	node.size = r.size.round()

func surface(r: Rect2, bg: Color, radius := 10, stroke := Color.TRANSPARENT) -> void:
	var block := Panel.new()
	block.add_theme_stylebox_override("panel",skin(bg,radius,stroke))
	block.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(block,r)

func caption(value: String, r: Rect2, pts := 15, ink := TEAL, heavy := false, aligned := HORIZONTAL_ALIGNMENT_LEFT, wrap := false) -> Label:
	var label := Label.new()
	label.add_theme_font_override("font",bold if heavy else plain)
	label.add_theme_font_size_override("font_size",pts)
	label.add_theme_color_override("font_color",ink)
	label.horizontal_alignment = aligned
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.clip_text = true
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_constant_override("line_spacing",0)
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.text = value
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(label,r)
	return label

func texture_icon(texture: Texture2D, r: Rect2) -> void:
	var pic := TextureRect.new()
	pic.texture = texture
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(pic,r)

func dress(b: Button, bg: Color, fg: Color, pts: int) -> void:
	b.clip_text = true
	b.add_theme_font_override("font",bold)
	b.add_theme_font_size_override("font_size",pts)
	for mode: String in ["normal","hover","pressed","disabled","focus","hover_pressed"]:
		var color := bg
		if mode.begins_with("hover"):
			color = bg.lerp(GOLD,0.17)
		if mode == "pressed":
			color = bg.darkened(0.12)
		if mode == "disabled":
			color = bg.lerp(PAGE,0.58)
		var style := skin(color,9,LINE if bg == MILK else Color.TRANSPARENT)
		if mode == "focus":
			style = skin(Color.TRANSPARENT,9,Color("#67b9b1"))
			style.set_border_width_all(2)
		style.set_content_margin_all(2)
		b.add_theme_stylebox_override(mode,style)
	for key in ["font_color","font_hover_color","font_pressed_color","font_hover_pressed_color","font_focus_color"]:
		b.add_theme_color_override(key,fg)
	b.add_theme_color_override("font_disabled_color",Color("#5b7168"))
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

func action(title: String, r: Rect2, callback: Callable, bg := MILK, fg := TEAL, pts := 15) -> Button:
	var b := Button.new()
	dress(b,bg,fg,pts)
	b.text = title
	b.pressed.connect(callback)
	place(b,r)
	return b

func picker(items: PackedStringArray, index: int, r: Rect2, callback: Callable, bg := MILK, fg := TEAL, short_title := "") -> void:
	var b := OptionButton.new()
	b.fit_to_longest_item = false
	dress(b,bg,fg,14)
	for title in items:
		b.add_item(title)
	b.select(index)
	if not short_title.is_empty():
		b.text = short_title
	b.item_selected.connect(callback)
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	var popup := b.get_popup()
	popup.add_theme_font_override("font",bold)
	popup.add_theme_font_size_override("font_size",16)
	popup.add_theme_color_override("font_color",TEAL)
	popup.add_theme_color_override("font_hover_color",TEAL)
	popup.add_theme_constant_override("v_separation",21)
	popup.add_theme_constant_override("h_separation",8)
	var sheet := skin(MILK,10,GREEN)
	sheet.set_content_margin_all(8)
	popup.add_theme_stylebox_override("panel",sheet)
	popup.add_theme_stylebox_override("hover",skin(GOLD,7))
	popup.max_size = Vector2i(520,500)
	b.add_theme_icon_override("arrow",preload("res://art/arrow.svg"))
	place(b,r)

func wipe() -> void:
	for widget in ui.get_children():
		ui.remove_child(widget)
		widget.queue_free()
