class_name Antarmuka
extends CanvasLayer
# HUD, tombol sentuh, joystick, dan jendela dialog.

var joy := Vector2.ZERO
var joy_id := -1
var joy_from := Vector2.ZERO
var joy_base: Panel
var joy_knob: Panel
var money: Label
var status: Label
var sub: Label
var toast: Label
var fps: Label
var action: Button
var modal: Control
var title: Label
var body: Label
var list: VBoxContainer
var toast_time := 0.0
const EMAS := Color("#ffcf4d")

func style(c: Color, radius := 16, border := Color(0, 0, 0, 0)) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(10)
	if border.a > 0:
		s.set_border_width_all(3)
		s.border_color = border
	return s

func button(text: String, cb: Callable, size := 24, color := Color("#7a3b16")) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_stylebox_override("normal", style(color, 14, EMAS))
	b.add_theme_stylebox_override("hover", style(color.lightened(0.08), 14, EMAS))
	b.add_theme_stylebox_override("pressed", style(color.darkened(0.25), 14, EMAS))
	b.add_theme_stylebox_override("disabled", style(Color(0.3, 0.28, 0.26, 0.9), 14))
	b.pressed.connect(cb)
	return b

func label(size: int, color := Color.WHITE) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.1, 0.06, 0.03))
	l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func place(c: Control, preset: int, offset: Vector2, size: Vector2) -> Control:
	c.set_anchors_preset(preset)
	var ax := c.anchor_left
	var ay := c.anchor_top
	add_child(c)
	c.offset_left = offset.x - size.x * ax
	c.offset_top = offset.y - size.y * ay
	c.offset_right = c.offset_left + size.x
	c.offset_bottom = c.offset_top + size.y
	return c

func build(menus: Array, on_action: Callable) -> void:
	var card := Panel.new()
	card.add_theme_stylebox_override("panel", style(Color(0.16, 0.09, 0.04, 0.85), 18, EMAS))
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(card, Control.PRESET_TOP_LEFT, Vector2(14, 10), Vector2(410, 108))
	money = label(34, EMAS)
	place(money, Control.PRESET_TOP_LEFT, Vector2(30, 16), Vector2(390, 40))
	status = label(22)
	place(status, Control.PRESET_TOP_LEFT, Vector2(30, 60), Vector2(390, 30))
	sub = label(21, Color("#ffe9c4"))
	place(sub, Control.PRESET_TOP_LEFT, Vector2(30, 88), Vector2(600, 28))
	fps = label(18)
	place(fps, Control.PRESET_CENTER_BOTTOM, Vector2(0, -14), Vector2(120, 24))
	for i in menus.size():
		var b := button(menus[i][0], menus[i][1], 24)
		place(b, Control.PRESET_TOP_LEFT, Vector2(14, 134 + i * 62), Vector2(132, 54))
	action = button("", on_action, 26, Color("#b8561b"))
	place(action, Control.PRESET_BOTTOM_RIGHT, Vector2(-20, -24), Vector2(300, 96))
	action.visible = false
	toast = label(26)
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	place(toast, Control.PRESET_CENTER_TOP, Vector2(60, 126), Vector2(720, 90))
	joy_base = _circle(160, Color(1, 0.9, 0.7, 0.22))
	joy_knob = _circle(72, Color(1, 0.85, 0.5, 0.9))
	add_child(joy_base)
	add_child(joy_knob)
	_joy_show(Vector2(260, get_viewport().get_visible_rect().size.y - 130))
	_build_modal()

func _build_modal() -> void:
	modal = ColorRect.new()
	modal.color = Color(0, 0, 0, 0.45)
	modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(modal)
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", style(Color(0.2, 0.11, 0.05, 0.97), 24, EMAS))
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 190
	box.offset_right = -190
	box.offset_top = 24
	box.offset_bottom = -24
	modal.add_child(box)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	box.add_child(v)
	title = label(32, EMAS)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(title)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	list = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 10)
	scroll.add_child(list)
	modal.visible = false

# options: [tulisan, Callable, aktif?]
func dialog(head: String, text: String, options: Array) -> void:
	title.text = head
	for c in list.get_children():
		list.remove_child(c)
		c.queue_free()
	body = label(24)
	body.text = text
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_child(body)
	for o in options:
		var b := button(o[0], o[1], 24)
		b.custom_minimum_size = Vector2(0, 56)
		b.disabled = o.size() > 2 and not o[2]
		list.add_child(b)
	modal.visible = true
	joy = Vector2.ZERO
	joy_id = -1

func close() -> void:
	modal.visible = false

func say(text: String) -> void:
	toast.text = text
	toast_time = 4.0

func _process(dt: float) -> void:
	toast_time -= dt
	toast.visible = toast_time > 0 and not modal.visible

func _circle(d: float, c: Color) -> Panel:
	var p := Panel.new()
	p.size = Vector2(d, d)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", style(c, int(d / 2), EMAS))
	return p

func _joy_show(at: Vector2) -> void:
	joy_base.position = at - joy_base.size / 2
	joy_knob.position = at + joy * 55.0 - joy_knob.size / 2

func _unhandled_input(e: InputEvent) -> void:
	if modal.visible:
		return
	if e is InputEventScreenTouch:
		if e.pressed and joy_id < 0 and e.position.x < get_viewport().get_visible_rect().size.x * 0.5:
			joy_id = e.index
			joy_from = e.position
			joy = Vector2.ZERO
			_joy_show(joy_from)
		elif not e.pressed and e.index == joy_id:
			joy_id = -1
			joy = Vector2.ZERO
			_joy_show(joy_from)
	elif e is InputEventScreenDrag and e.index == joy_id:
		joy = ((e.position - joy_from) / 70.0).limit_length(1.0)
		_joy_show(joy_from)
