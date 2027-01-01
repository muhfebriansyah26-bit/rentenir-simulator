class_name Antarmuka
extends CanvasLayer
# HUD bergaya game kampung, peta mini, joystick, gerakan kamera, dan jendela dialog.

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
var kerja: Kerja
var peta: PetaMini
var toast_time = 0.0
var on_close: Callable
const EMAS := Color("#f2c14e")
const GELAP := Color(0.07, 0.075, 0.1, 0.88)
const COKLAT := Color("#4a2a17")
const KREM := Color("#fff4da")
const HIJAU := Color("#4fae32")
const JUDUL := preload("res://font/judul.woff2")
var game_ref: Node
var aksi_ikon: TextureRect
var aksi_teks: Label
var lv: Label
var lv_bar: ProgressBar
var lencana = {}
var tombol_kamera: Array = []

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

# tombol timbul: sisi bawah lebih gelap, turun saat ditekan
func button(text: String, cb: Callable, size := 22, color := Color("#4fae32"), radius := 16, garis := Color("#4a2a17")) -> Button:
	var b = Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.add_theme_font_override("font", JUDUL)
	b.add_theme_font_size_override("font_size", size)
	for w in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(w, Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color("#f1ead9"))
	if color.a > 0.9:
		b.add_theme_color_override("font_outline_color", COKLAT)
		b.add_theme_constant_override("outline_size", 5)
	var timbul = func(c: Color, turun: int) -> StyleBoxFlat:
		var s_ = style(c, radius, garis, 3)
		if c.a > 0.9:
			s_.border_width_bottom = 7 - turun
			s_.content_margin_top = 8 + turun
		return s_
	b.add_theme_stylebox_override("normal", timbul.call(color, 0))
	b.add_theme_stylebox_override("hover", timbul.call(color, 0))
	b.add_theme_stylebox_override("pressed", timbul.call(color.darkened(0.12), 3))
	b.add_theme_stylebox_override("disabled", timbul.call(Color(0.62, 0.59, 0.53, color.a), 0))
	b.pressed.connect(cb)
	return b

func gambar(parent: Node, nama: String, pos: Vector2, d: float) -> TextureRect:
	var t = TextureRect.new()
	t.texture = load("res://ui/%s.png" % nama)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.position = pos
	t.size = Vector2(d, d)
	parent.add_child(t)
	return t

func judul(size: int, color := Color.WHITE, garis := 7) -> Label:
	var l = label(size, color)
	l.add_theme_font_override("font", JUDUL)
	l.add_theme_color_override("font_outline_color", COKLAT)
	l.add_theme_constant_override("outline_size", garis)
	return l

# pil krem berbingkai coklat
func pil(preset: int, pos: Vector2, ukuran: Vector2, cb = null) -> Control:
	var p: Control
	var gaya = style(KREM, int(ukuran.y / 2), COKLAT, 3)
	gaya.border_width_bottom = 5
	gaya.shadow_color = Color(0, 0, 0, 0.25)
	gaya.shadow_size = 4
	if cb == null:
		p = Panel.new()
		p.add_theme_stylebox_override("panel", gaya)
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	else:
		var b = Button.new()
		b.focus_mode = Control.FOCUS_NONE
		for n in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(n, gaya)
		b.pressed.connect(cb)
		p = b
	place(p, preset, pos, ukuran)
	return p

func polos(cb: Callable) -> Button:
	var b = Button.new()
	b.focus_mode = Control.FOCUS_NONE
	for n in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(n, StyleBoxEmpty.new())
	b.pressed.connect(cb)
	b.button_down.connect(func(): b.modulate = Color(0.82, 0.82, 0.82))
	b.button_up.connect(func(): b.modulate = Color.WHITE)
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

func build(on_action: Callable, game: Node) -> void:
	game_ref = game
	# uang
	var p = pil(Control.PRESET_TOP_LEFT, Vector2(52, 16), Vector2(262, 52))
	gambar(self, "uang", Vector2(10, 4), 78)
	money = judul(27, COKLAT, 0)
	money.position = Vector2(42, 8)
	money.size = Vector2(160, 34)
	money.clip_text = true
	p.add_child(money)
	var tambah = polos(func(): phone.bank())
	place(tambah, Control.PRESET_TOP_LEFT, Vector2(258, 14), Vector2(56, 56))
	gambar(tambah, "tambah", Vector2(4, 4), 48)
	# level
	var pl = pil(Control.PRESET_TOP_LEFT, Vector2(52, 78), Vector2(232, 48), func(): game._menu_misi())
	gambar(self, "bintang", Vector2(14, 66), 72)
	lv = judul(23, COKLAT, 0)
	lv.position = Vector2(40, 8)
	lv.size = Vector2(72, 30)
	pl.add_child(lv)
	lv_bar = ProgressBar.new()
	lv_bar.show_percentage = false
	lv_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lv_bar.add_theme_stylebox_override("background", style(Color("#6b5a42"), 8, COKLAT, 2, 0))
	lv_bar.add_theme_stylebox_override("fill", style(Color("#8fd22f"), 8, COKLAT, 2, 0))
	lv_bar.position = Vector2(112, 15)
	lv_bar.size = Vector2(104, 18)
	pl.add_child(lv_bar)
	# hari, jam, cuaca, dan tiga angka penting
	var tengah = pil(Control.PRESET_CENTER_TOP, Vector2(-34, 12), Vector2(318, 62))
	status = judul(20, COKLAT, 0)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.position = Vector2(0, 5)
	status.size = Vector2(318, 26)
	tengah.add_child(status)
	var daftar = [["nama", "bintang"], ["polisi", "polisi"], ["dosa", "dosa"]]
	for i in 3:
		gambar(tengah, daftar[i][1], Vector2(52 + i * 82, 31), 24)
		var angka = judul(18, COKLAT, 0)
		angka.position = Vector2(80 + i * 82, 32)
		angka.size = Vector2(44, 24)
		tengah.add_child(angka)
		bars[daftar[i][0]] = angka
	# energi dan pengaturan
	var pe = pil(Control.PRESET_TOP_RIGHT, Vector2(-94, 16), Vector2(210, 52))
	var petir = gambar(pe, "petir", Vector2(-22, -10), 70)
	var energi = judul(25, COKLAT, 0)
	energi.position = Vector2(48, 9)
	energi.size = Vector2(104, 32)
	energi.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pe.add_child(energi)
	bars["energi"] = energi
	var isi_energi = polos(func(): phone.makan())
	place(isi_energi, Control.PRESET_TOP_RIGHT, Vector2(-92, 14), Vector2(56, 56))
	gambar(isi_energi, "tambah", Vector2(4, 4), 48)
	var gir = button("", func(): game._menu_utama(), 20, Color("#2f8be0"))
	place(gir, Control.PRESET_TOP_RIGHT, Vector2(-14, 10), Vector2(68, 68))
	gambar(gir, "gir", Vector2(9, 7), 50)
	# peta mini di bawah energi
	peta = PetaMini.new(game)
	place(peta, Control.PRESET_TOP_RIGHT, Vector2(-10, 86), peta.size)
	# deretan tombol kiri
	var kiri = [["Quest", "quest", func(): game._menu_misi()], ["Toko", "toko", func(): game._menu_toko()], ["Hadiah", "hadiah", func(): game._hadiah()],
		["HP", "hp", func(): game._menu_hp()], ["Gudang", "gudang", func(): game._menu_gudang()]]
	for i in kiri.size():
		var b = polos(kiri[i][2])
		place(b, Control.PRESET_TOP_LEFT, Vector2(14, 138 + i * 86), Vector2(86, 86))
		gambar(b, kiri[i][1], Vector2(10, 0), 66)
		var l = judul(21, Color.WHITE, 9)
		l.text = kiri[i][0]
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.position = Vector2(-2, 56)
		l.size = Vector2(90, 28)
		b.add_child(l)
		var merah = Panel.new()
		merah.mouse_filter = Control.MOUSE_FILTER_IGNORE
		merah.add_theme_stylebox_override("panel", style(Color("#e8302a"), 15, Color.WHITE, 3, 0))
		merah.position = Vector2(60, -4)
		merah.size = Vector2(30, 30)
		merah.visible = false
		var seru = judul(19, Color.WHITE, 0)
		seru.text = "!"
		seru.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		seru.size = Vector2(30, 30)
		seru.position = Vector2(0, 2)
		merah.add_child(seru)
		b.add_child(merah)
		lencana[kiri[i][1]] = merah
	# tombol besar kanan bawah
	action = button("", on_action, 20, Color("#ffbe1e"), 26)
	place(action, Control.PRESET_BOTTOM_RIGHT, Vector2(-16, -14), Vector2(184, 156))
	aksi_ikon = gambar(action, "bangun", Vector2(43, 4), 98)
	aksi_teks = judul(23, Color.WHITE, 9)
	aksi_teks.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	aksi_teks.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	aksi_teks.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	aksi_teks.add_theme_constant_override("line_spacing", -6)
	aksi_teks.position = Vector2(4, 96)
	aksi_teks.size = Vector2(176, 52)
	action.add_child(aksi_teks)
	action.visible = false
	# tombol kamera (bisa dimunculkan dari pengaturan; biasanya cukup geser dan cubit)
	var kamera = [["tambah", 0.0, -1.0], ["kurang", 0.0, 1.0], ["putar_kiri", -1.0, 0.0], ["putar_kanan", 1.0, 0.0]]
	for i in kamera.size():
		var k: Array = kamera[i]
		var b = bulat_ikon(k[0], 50, func(): pass)
		place(b, Control.PRESET_TOP_RIGHT, Vector2(-18 - (1 - i % 2) * 56, 244 + (i / 2) * 56), Vector2(50, 50))
		b.visible = false
		tombol_kamera.append(b)
		b.button_down.connect(func():
			tahan_putar = k[1]
			tahan_zoom = k[2])
		b.button_up.connect(func():
			tahan_putar = 0.0
			tahan_zoom = 0.0)
	fps = label(15, Color.WHITE, 5)
	fps.visible = false
	place(fps, Control.PRESET_CENTER_BOTTOM, Vector2(0, -8), Vector2(90, 20))
	toast_box = PanelContainer.new()
	toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_box.add_theme_stylebox_override("panel", style(KREM, 18, COKLAT, 3, 12))
	place(toast_box, Control.PRESET_CENTER_TOP, Vector2(-34, 84), Vector2(520, 56))
	toast = judul(21, COKLAT, 0)
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	toast_box.add_child(toast)
	toast_box.visible = false
	joy_base = _circle(150, Color(1, 1, 1, 0.16))
	joy_knob = _circle(64, Color(1, 0.96, 0.85, 0.75))
	add_child(joy_base)
	add_child(joy_knob)
	_joy_show(_joy_awal())
	_build_modal()
	phone = Telepon.new(self, game)
	add_child(phone)
	kerja = Kerja.new(self, game)
	add_child(kerja)

func _joy_awal() -> Vector2:
	return Vector2(222, get_viewport().get_visible_rect().size.y - 108)

func hud(d: Dictionary) -> void:
	money.text = d.uang
	status.text = d.waktu
	lv.text = "Lv. %d" % d.level
	lv_bar.value = d.maju
	bars.energi.text = "%d/100" % int(d.energi)
	for k in ["nama", "polisi", "dosa"]:
		bars[k].text = str(int(d[k]))
	lencana.quest.visible = d.quest
	lencana.hadiah.visible = d.hadiah
	lencana.gudang.visible = false

func set_aksi(nama: String, teks: String) -> void:
	aksi_ikon.texture = load("res://ui/%s.png" % nama)
	aksi_teks.text = teks
	aksi_teks.add_theme_font_size_override("font_size", 18 if "\n" in teks or teks.length() > 14 else 24)

func _build_modal() -> void:
	modal = ColorRect.new()
	modal.color = Color(0.1, 0.06, 0.02, 0.55)
	modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(modal)
	var box = PanelContainer.new()
	var gaya = style(KREM, 28, COKLAT, 5, 14)
	gaya.border_width_bottom = 10
	gaya.shadow_color = Color(0, 0, 0, 0.4)
	gaya.shadow_size = 14
	box.add_theme_stylebox_override("panel", gaya)
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 230
	box.offset_right = -230
	box.offset_top = 22
	box.offset_bottom = -22
	modal.add_child(box)
	var v = VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	box.add_child(v)
	var pita = PanelContainer.new()
	var gp = style(Color("#e2662c"), 18, COKLAT, 3, 6)
	gp.border_width_bottom = 6
	gp.content_margin_left = 20
	pita.add_theme_stylebox_override("panel", gp)
	v.add_child(pita)
	var kepala = HBoxContainer.new()
	pita.add_child(kepala)
	title = judul(29, Color.WHITE, 8)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	kepala.add_child(title)
	tutup = bulat_ikon("tutup", 46, func(): on_close.call(), Color("#e0362c"))
	kepala.add_child(tutup)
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
	body = label(21, COKLAT)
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
		b.custom_minimum_size = Vector2(0, 58)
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
	return modal.visible or phone.visible or kerja.visible

func close() -> void:
	kerja.visible = false
	modal.visible = false
	phone.visible = false

func say(text: String) -> void:
	toast.text = text
	toast_time = 4.0

func _process(dt: float) -> void:
	toast_time -= dt
	toast_box.visible = toast_time > 0 and not busy()
	if not joy_id >= 0:
		_joy_show(_joy_awal())

func _circle(d: float, c: Color) -> Panel:
	var p = Panel.new()
	p.size = Vector2(d, d)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", style(c, int(d / 2), Color(1, 1, 1, 0.55)))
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
