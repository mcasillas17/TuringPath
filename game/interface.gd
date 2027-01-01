@tool
class_name WorkbenchInterface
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

const SHARED_THEME := preload("res://theme/turing_theme.tres")

var plain := SystemFont.new()
var bold := SystemFont.new()
var ui := Control.new()
static var _style_cache: Dictionary = {}
var _panel_pool: Array[Panel] = []
var _label_pool: Array[Label] = []
var _button_pool: Array[Button] = []
var _option_pool: Array[OptionButton] = []
var _texture_pool: Array[TextureRect] = []
var _ephemeral: Array[Control] = []
var _button_callbacks: Dictionary = {}
var _option_callbacks: Dictionary = {}
var _panel_used := 0
var _label_used := 0
var _button_used := 0
var _option_used := 0
var _texture_used := 0
var _pooling := false
var _wipe_count := 0

func setup_fonts() -> void:
	for font: SystemFont in [plain,bold]:
		font.font_names = PackedStringArray(["Avenir Next", "Nunito", "Trebuchet MS", "DejaVu Sans"])
		font.oversampling = 2.0
	bold.font_weight = 760
	plain.font_weight = 450
	if ui.theme == null:
		ui.theme = SHARED_THEME

func skin(bg: Color, radius: int, stroke := Color.TRANSPARENT, border_w := 1, content_margin := -1) -> StyleBoxFlat:
	var key := [bg.to_rgba32(), radius, stroke.to_rgba32(), border_w, content_margin]
	if not _style_cache.has(key):
		var box := StyleBoxFlat.new()
		box.bg_color = bg
		box.set_corner_radius_all(radius)
		box.set_border_width_all(border_w if stroke.a > 0 else 0)
		box.border_color = stroke
		if content_margin >= 0:
			box.set_content_margin_all(content_margin)
		_style_cache[key] = box
	return _style_cache[key]

func begin_frame() -> void:
	_pooling = true
	_panel_used = 0
	_label_used = 0
	_button_used = 0
	_option_used = 0
	_texture_used = 0
	for node: Control in _ephemeral:
		if is_instance_valid(node):
			if node.get_parent() == ui:
				ui.remove_child(node)
			node.queue_free()
	_ephemeral.clear()

func end_frame() -> void:
	_pooling = false
	for i in range(_panel_used, _panel_pool.size()):
		_panel_pool[i].hide()
	for i in range(_label_used, _label_pool.size()):
		var l := _label_pool[i]
		l.hide()
		l.text = ""
	for i in range(_button_used, _button_pool.size()):
		var b := _button_pool[i]
		b.hide()
		b.disabled = true
		b.text = ""
		b.accessibility_name = ""
		b.size = Vector2.ZERO
	for i in range(_option_used, _option_pool.size()):
		var o := _option_pool[i]
		o.hide()
		o.disabled = true
		o.text = ""
		o.size = Vector2.ZERO
	for i in range(_texture_used, _texture_pool.size()):
		_texture_pool[i].hide()

func place(node: Control, r: Rect2) -> void:
	if node.get_parent() != ui:
		ui.add_child(node)
	else:
		ui.move_child(node, -1)
	if _pooling and not node.has_meta(&"pooled_control") and not node.has_meta(&"persistent_control"):
		_ephemeral.append(node)
	node.show()
	node.position = r.position.round()
	node.size = r.size.round()

func surface(r: Rect2, bg: Color, radius := 10, stroke := Color.TRANSPARENT) -> void:
	var block: Panel
	if _pooling and _panel_used < _panel_pool.size():
		block = _panel_pool[_panel_used]
	else:
		block = Panel.new()
		block.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if _pooling:
			block.set_meta(&"pooled_control", true)
			_panel_pool.append(block)
	if _pooling:
		_panel_used += 1
	block.add_theme_stylebox_override("panel",skin(bg,radius,stroke))
	place(block,r)

func caption(value: String, r: Rect2, pts := 15, ink := TEAL, heavy := false, aligned := HORIZONTAL_ALIGNMENT_LEFT, wrap := false) -> Label:
	var label: Label
	if _pooling and _label_used < _label_pool.size():
		label = _label_pool[_label_used]
	else:
		label = Label.new()
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.clip_text = true
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if _pooling:
			label.set_meta(&"pooled_control", true)
			_label_pool.append(label)
	if _pooling:
		_label_used += 1
	label.add_theme_font_override("font",bold if heavy else plain)
	label.add_theme_font_size_override("font_size",pts)
	label.add_theme_color_override("font_color",ink)
	label.horizontal_alignment = aligned
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	if wrap:
		label.add_theme_constant_override("line_spacing",0)
	label.text = value
	place(label,r)
	return label

func texture_icon(texture: Texture2D, r: Rect2) -> void:
	var pic: TextureRect
	if _pooling and _texture_used < _texture_pool.size():
		pic = _texture_pool[_texture_used]
	else:
		pic = TextureRect.new()
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if _pooling:
			pic.set_meta(&"pooled_control", true)
			_texture_pool.append(pic)
	if _pooling:
		_texture_used += 1
	pic.texture = texture
	place(pic,r)

func dress(b: Button, bg: Color, fg: Color, pts: int) -> void:
	b.clip_text = true
	b.add_theme_font_override("font",bold)
	b.add_theme_font_size_override("font_size",pts)
	for mode: String in ["normal","hover","pressed","disabled","focus","hover_pressed"]:
		var style: StyleBoxFlat
		if mode == "focus":
			style = skin(Color.TRANSPARENT,9,Color("#67b9b1"),2,2)
		else:
			var color := bg
			if mode.begins_with("hover"):
				color = bg.lerp(GOLD,0.17)
			if mode == "pressed":
				color = bg.darkened(0.12)
			if mode == "disabled":
				color = bg.lerp(PAGE,0.58)
			style = skin(color,9,LINE if bg == MILK else Color.TRANSPARENT,1,2)
		b.add_theme_stylebox_override(mode,style)
	for key in ["font_color","font_hover_color","font_pressed_color","font_hover_pressed_color","font_focus_color"]:
		b.add_theme_color_override(key,fg)
	b.add_theme_color_override("font_disabled_color",Color("#5b7168"))
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

func action(title: String, r: Rect2, callback: Callable, bg := MILK, fg := TEAL, pts := 15) -> Button:
	var b: Button
	if _pooling and _button_used < _button_pool.size():
		b = _button_pool[_button_used]
		var prev: Variant = _button_callbacks.get(b)
		if prev is Callable and b.pressed.is_connected(prev):
			b.pressed.disconnect(prev)
	else:
		b = Button.new()
		if _pooling:
			b.set_meta(&"pooled_control", true)
			_button_pool.append(b)
	if _pooling:
		_button_used += 1
	b.disabled = false
	b.icon = null
	b.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.expand_icon = false
	b.accessibility_name = ""
	b.tooltip_text = ""
	b.texture_filter = CanvasItem.TEXTURE_FILTER_PARENT_NODE
	dress(b,bg,fg,pts)
	b.text = title
	b.pressed.connect(callback)
	_button_callbacks[b] = callback
	place(b,r)
	return b

func picker(items: PackedStringArray, index: int, r: Rect2, callback: Callable, bg := MILK, fg := TEAL, short_title := "") -> void:
	var b: OptionButton
	if _pooling and _option_used < _option_pool.size():
		b = _option_pool[_option_used]
		var prev: Variant = _option_callbacks.get(b)
		if prev is Callable and b.item_selected.is_connected(prev):
			b.item_selected.disconnect(prev)
		b.clear()
	else:
		b = OptionButton.new()
		b.fit_to_longest_item = false
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		var popup := b.get_popup()
		popup.add_theme_font_override("font",bold)
		popup.add_theme_font_size_override("font_size",16)
		popup.add_theme_color_override("font_color",TEAL)
		popup.add_theme_color_override("font_hover_color",TEAL)
		popup.add_theme_constant_override("v_separation",21)
		popup.add_theme_constant_override("h_separation",8)
		popup.add_theme_stylebox_override("panel",skin(MILK,10,GREEN,1,8))
		popup.add_theme_stylebox_override("hover",skin(GOLD,7))
		popup.max_size = Vector2i(520,500)
		b.add_theme_icon_override("arrow",preload("res://art/arrow.svg"))
		if _pooling:
			b.set_meta(&"pooled_control", true)
			_option_pool.append(b)
	if _pooling:
		_option_used += 1
	b.disabled = false
	dress(b,bg,fg,14)
	for title in items:
		b.add_item(title)
	b.select(index)
	if not short_title.is_empty():
		b.text = short_title
	b.item_selected.connect(callback)
	_option_callbacks[b] = callback
	place(b,r)

func wipe() -> void:
	_wipe_count += 1
	_panel_pool.clear()
	_label_pool.clear()
	_button_pool.clear()
	_option_pool.clear()
	_texture_pool.clear()
	_ephemeral.clear()
	_button_callbacks.clear()
	_option_callbacks.clear()
	for widget in ui.get_children():
		ui.remove_child(widget)
		widget.queue_free()
