class_name Antarmuka
extends CanvasLayer
# HUD, peta mini, dok menu, joystick, gerakan kamera, dan jendela dialog.

var joy = Vector2.ZERO
var joy_id = -1
var joy_from = Vector2.ZERO
var joy_base: Panel
var joy_knob: Panel
var jari = {}          # jari pengatur kamera
var geser = 0.0        # geseran putar yang belum dipakai
var cubit = 1.0        # faktor zoom yang belum dipakai
var tahan_putar = 0.0
var tahan_zoom = 0.0
var money: Label
var status: Label
var sub: Label
var bars = {}
var toast: Label
var toast_box: PanelContainer
var fps: Label
var action: Button
var modal: Control
var title: Label
var tutup: Button
var body: Label
var list: VBoxContainer
var scroll: ScrollContainer
var phone: Telepon
var peta: PetaMini
var toast_time = 0.0
var on_close: Callable
const EMAS := Color("#f2c14e")
const GELAP := Color(0.07, 0.075, 0.1, 0.88)

func style(c: Color, radius := 16, border := Color(0, 0, 0, 0), lebar := 2, isi := 10) -> StyleBoxFlat:
	var s = StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(isi)
	s.anti_aliasing = true
	if border.a > 0:
		s.set_border_width_all(lebar)
		s.border_color = border
	return s

func button(text: String, cb: Callable, size := 22, color := Color(0.15, 0.16, 0.21, 0.97), radius := 14, garis := Color(1, 1, 1, 0.12)) -> Button:
	var b = Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_color", Color("#f6f1e7"))
	b.add_theme_color_override("font_disabled_color", Color("#7d7a75"))
	b.add_theme_stylebox_override("normal", style(color, radius, garis))
	b.add_theme_stylebox_override("hover", style(color, radius, garis))
	b.add_theme_stylebox_override("pressed", style(color.lightened(0.18), radius, EMAS))
	b.add_theme_stylebox_override("disabled", style(Color(0.12, 0.12, 0.14, 0.8), radius))
	b.pressed.connect(cb)
	return b

func ikon(parent: Control, nama: String, pos: Vector2, size: float, c := Color.WHITE) -> Ikon:
	var i = Ikon.new(nama, c)
	i.position = pos
	i.size = Vector2(size, size)
	parent.add_child(i)
	return i

func bulat_ikon(nama: String, d: float, cb: Callable, color := GELAP, warna := Color.WHITE) -> Button:
	var b = button("", cb, 20, color, int(d / 2), Color(0.95, 0.76, 0.31, 0.7))
	b.custom_minimum_size = Vector2(d, d)
	b.size = Vector2(d, d)
	ikon(b, nama, Vector2(d, d) * 0.22, d * 0.56, warna)
	return b

func label(size: int, color := Color.WHITE, garis := 0) -> Label:
	var l = Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if garis > 0:
		l.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.03, 0.9))
		l.add_theme_constant_override("outline_size", garis)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func place(c: Control, preset: int, offset: Vector2, size: Vector2, parent: Node = null) -> Control:
	c.set_anchors_preset(preset)
	var ax = c.anchor_left
	var ay = c.anchor_top
	(parent if parent else self).add_child(c)
	c.offset_left = offset.x - size.x * ax
	c.offset_top = offset.y - size.y * ay
	c.offset_right = c.offset_left + size.x
	c.offset_bottom = c.offset_top + size.y
	return c

func build(menus: Array, on_action: Callable, game: Node) -> void:
	# kartu status
	var card = Panel.new()
	card.add_theme_stylebox_override("panel", style(GELAP, 18, Color(0.95, 0.76, 0.31, 0.55)))
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(card, Control.PRESET_TOP_LEFT, Vector2(14, 12), Vector2(380, 160))
	money = label(34, EMAS)
	place(money, Control.PRESET_TOP_LEFT, Vector2(30, 18), Vector2(350, 42))
	status = label(19, Color("#f6f1e7"))
	place(status, Control.PRESET_TOP_LEFT, Vector2(30, 62), Vector2(350, 24))
	sub = label(16, Color("#c9b98f"))
	place(sub, Control.PRESET_TOP_LEFT, Vector2(30, 86), Vector2(350, 22))
	var daftar = [["energi", "Energi", "#5fd17a"], ["nama", "Nama baik", "#f2c14e"], ["polisi", "Polisi", "#5aa7ff"], ["dosa", "Dosa", "#ff6b4d"]]
	for i in daftar.size():
		var d: Array = daftar[i]
		var at = Vector2(30 + (i % 2) * 178, 115 + (i / 2) * 26)
		var ic = Ikon.new(d[0], Color(d[2]))
		place(ic, Control.PRESET_TOP_LEFT, at, Vector2(20, 20))
		var bar = ProgressBar.new()
		bar.show_percentage = false
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.add_theme_stylebox_override("background", style(Color(1, 1, 1, 0.14), 5, Color(0, 0, 0, 0), 0, 0))
		bar.add_theme_stylebox_override("fill", style(Color(d[2]), 5, Color(0, 0, 0, 0), 0, 0))
		place(bar, Control.PRESET_TOP_LEFT, at + Vector2(26, 5), Vector2(96, 10))
		var angka = label(16)
		place(angka, Control.PRESET_TOP_LEFT, at + Vector2(128, -1), Vector2(40, 22))
		bars[d[0]] = [bar, angka]
	peta = PetaMini.new(game)
	place(peta, Control.PRESET_TOP_RIGHT, Vector2(-12, 10), peta.size)
	# tombol kamera
	var kamera = [["tambah", 0.0, -1.0], ["kurang", 0.0, 1.0], ["putar_kiri", -1.0, 0.0], ["putar_kanan", 1.0, 0.0]]
	for i in kamera.size():
		var k: Array = kamera[i]
		var b = bulat_ikon(k[0], 54, func(): pass)
		place(b, Control.PRESET_TOP_RIGHT, Vector2(-18 - (1 - i % 2) * 62, 214 + (i / 2) * 62), Vector2(54, 54))
		b.button_down.connect(func():
			tahan_putar = k[1]
			tahan_zoom = k[2])
		b.button_up.connect(func():
			tahan_putar = 0.0
			tahan_zoom = 0.0)
	# dok menu di bawah
	var dok = Panel.new()
	dok.add_theme_stylebox_override("panel", style(Color(0.07, 0.075, 0.1, 0.7), 26, Color(0.95, 0.76, 0.31, 0.4)))
	place(dok, Control.PRESET_CENTER_BOTTOM, Vector2(0, -8), Vector2(448, 90))
	for i in menus.size():
		var b = button("", menus[i][1], 14, Color(0, 0, 0, 0), 18, Color(0, 0, 0, 0))
		b.position = Vector2(9 + i * 86, 6)
		b.size = Vector2(84, 78)
		dok.add_child(b)
		ikon(b, menus[i][2], Vector2(23, 6), 38, EMAS)
		var l = label(16)
		l.text = menus[i][0]
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.position = Vector2(0, 50)
		l.size = Vector2(84, 22)
		b.add_child(l)
	action = button("", on_action, 23, Color("#c8641d"), 22, Color("#ffe2a0"))
	place(action, Control.PRESET_BOTTOM_RIGHT, Vector2(-18, -14), Vector2(270, 84))
	action.visible = false
	fps = label(14, Color("#d8d8d8"), 4)
	fps.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	place(fps, Control.PRESET_TOP_RIGHT, Vector2(-214, 14), Vector2(90, 20))
	toast_box = PanelContainer.new()
	toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_box.add_theme_stylebox_override("panel", style(GELAP, 14, EMAS, 2, 12))
	place(toast_box, Control.PRESET_CENTER_TOP, Vector2(56, 40), Vector2(560, 60))
	toast = label(21)
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	toast_box.add_child(toast)
	toast_box.visible = false
	joy_base = _circle(160, Color(1, 1, 1, 0.10))
	joy_knob = _circle(68, Color(0.95, 0.76, 0.31, 0.85))
	add_child(joy_base)
	add_child(joy_knob)
	_joy_show(Vector2(150, get_viewport().get_visible_rect().size.y - 130))
	_build_modal()
	phone = Telepon.new(self, game)
	add_child(phone)

func hud(uang: String, waktu: String, pangkat: String, nilai: Dictionary) -> void:
	money.text = uang
	status.text = waktu
	sub.text = pangkat
	for k in nilai:
		bars[k][0].value = nilai[k]
		bars[k][1].text = str(int(nilai[k]))

func _build_modal() -> void:
	modal = ColorRect.new()
	modal.color = Color(0.02, 0.02, 0.04, 0.6)
	modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(modal)
	var box = PanelContainer.new()
	box.add_theme_stylebox_override("panel", style(Color(0.09, 0.095, 0.13, 0.98), 26, EMAS, 2, 18))
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 230
	box.offset_right = -230
	box.offset_top = 26
	box.offset_bottom = -26
	modal.add_child(box)
	var v = VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	box.add_child(v)
	var kepala = HBoxContainer.new()
	v.add_child(kepala)
	title = label(30, EMAS)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	kepala.add_child(title)
	tutup = bulat_ikon("tutup", 46, func(): on_close.call())
	kepala.add_child(tutup)
	var garis = ColorRect.new()
	garis.color = Color(0.95, 0.76, 0.31, 0.35)
	garis.custom_minimum_size = Vector2(0, 2)
	v.add_child(garis)
	scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	list = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 9)
	scroll.add_child(list)
	modal.visible = false

# options: [tulisan, Callable, aktif?]
func dialog(head: String, text: String, options: Array) -> void:
	phone.visible = false
	title.text = head
	scroll.scroll_vertical = 0
	for c in list.get_children():
		list.remove_child(c)
		c.queue_free()
	body = label(22, Color("#e9e4da"))
	body.text = text
	body.visible = text != ""
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_child(body)
	var opsi = options.duplicate()
	tutup.visible = not opsi.is_empty() and opsi[-1][0] in ["Tutup", "Batal", "Kembali"]
	if tutup.visible:
		on_close = opsi.pop_back()[1]
	for o in opsi:
		var b = button(o[0], o[1], 21)
		b.custom_minimum_size = Vector2(0, 56)
		b.mouse_filter = Control.MOUSE_FILTER_PASS
		b.disabled = o.size() > 2 and not o[2]
		list.add_child(b)
	modal.visible = true
	lepas()

func lepas() -> void:
	joy = Vector2.ZERO
	joy_id = -1
	jari.clear()
	geser = 0.0
	cubit = 1.0
	tahan_putar = 0.0
	tahan_zoom = 0.0

func busy() -> bool:
	return modal.visible or phone.visible

func close() -> void:
	modal.visible = false
	phone.visible = false

func say(text: String) -> void:
	toast.text = text
	toast_time = 4.0

func _process(dt: float) -> void:
	toast_time -= dt
	toast_box.visible = toast_time > 0 and not busy()
	if not joy_id >= 0:
		_joy_show(Vector2(150, get_viewport().get_visible_rect().size.y - 130))

func _circle(d: float, c: Color) -> Panel:
	var p = Panel.new()
	p.size = Vector2(d, d)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", style(c, int(d / 2), Color(0.95, 0.76, 0.31, 0.7)))
	return p

func _joy_show(at: Vector2) -> void:
	joy_base.position = at - joy_base.size / 2
	joy_knob.position = at + joy * 55.0 - joy_knob.size / 2

# kiri layar: joystick. Sisi lain: geser untuk memutar, dua jari untuk zoom
func _unhandled_input(e: InputEvent) -> void:
	if busy():
		return
	if e is InputEventScreenTouch:
		if e.pressed:
			if joy_id < 0 and jari.is_empty() and e.position.x < get_viewport().get_visible_rect().size.x * 0.4:
				joy_id = e.index
				joy_from = e.position
				joy = Vector2.ZERO
				_joy_show(joy_from)
			else:
				jari[e.index] = e.position
		elif e.index == joy_id:
			joy_id = -1
			joy = Vector2.ZERO
		else:
			jari.erase(e.index)
	elif e is InputEventScreenDrag:
		if e.index == joy_id:
			joy = ((e.position - joy_from) / 70.0).limit_length(1.0)
			_joy_show(joy_from)
		elif jari.has(e.index):
			if jari.size() >= 2:
				var lain = Vector2.ZERO
				for k in jari:
					if k != e.index:
						lain = jari[k]
						break
				var lama: float = jari[e.index].distance_to(lain)
				var baru: float = e.position.distance_to(lain)
				if lama > 10 and baru > 10:
					cubit *= lama / baru
			else:
				geser += e.position.x - jari[e.index].x
			jari[e.index] = e.position
	elif e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			cubit *= 0.9
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			cubit *= 1.1
