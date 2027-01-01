class_name Kerja
extends Control
# Kerja sampingan berupa permainan kecil. Upah sebanding dengan hasil.

var ui: Antarmuka
var game: Node
var judul: Label
var info: Label
var arena: Control
var tombol_x: Button
var waktu_bar: ProgressBar

var id = ""
var benar = 0
var total = 1
var ronde = 0
var waktu = 0.0
var batas = 0.0
var jeda = 0.0
var selesai = false

# kembalian
var jawaban = 0
# karung
var jarum: ColorRect
var zona: ColorRect
var posisi = 0.0
var arah = 1.0
# ronda
var urutan: Array = []
var diketuk = 0
var putar = -1
var tombol_ronda: Array = []

func _init(u: Antarmuka, g: Node) -> void:
	ui = u
	game = g
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var redup = ColorRect.new()
	redup.color = Color(0.1, 0.06, 0.02, 0.6)
	redup.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(redup)
	var kotak = Panel.new()
	var gaya = ui.style(ui.KREM, 28, ui.COKLAT, 5)
	gaya.border_width_bottom = 10
	kotak.add_theme_stylebox_override("panel", gaya)
	ui.place(kotak, Control.PRESET_CENTER, Vector2.ZERO, Vector2(780, 536), self)
	var pita = Panel.new()
	pita.add_theme_stylebox_override("panel", ui.style(Color("#e2662c"), 18, ui.COKLAT, 3))
	pita.position = Vector2(18, 16)
	pita.size = Vector2(744, 58)
	kotak.add_child(pita)
	judul = ui.judul(28, Color.WHITE, 8)
	judul.position = Vector2(20, 10)
	judul.size = Vector2(640, 40)
	pita.add_child(judul)
	tombol_x = ui.bulat_ikon("tutup", 46, func(): akhiri(), Color("#e0362c"))
	tombol_x.position = Vector2(690, 6)
	pita.add_child(tombol_x)
	info = ui.judul(22, ui.COKLAT, 0)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.position = Vector2(30, 82)
	info.size = Vector2(720, 60)
	kotak.add_child(info)
	waktu_bar = ProgressBar.new()
	waktu_bar.show_percentage = false
	waktu_bar.max_value = 1.0
	waktu_bar.step = 0.001
	waktu_bar.add_theme_stylebox_override("background", ui.style(Color("#d9c9a3"), 7, ui.COKLAT, 2, 0))
	waktu_bar.add_theme_stylebox_override("fill", ui.style(Color("#ff9d1e"), 7, ui.COKLAT, 2, 0))
	waktu_bar.position = Vector2(90, 146)
	waktu_bar.size = Vector2(600, 16)
	kotak.add_child(waktu_bar)
	arena = Control.new()
	arena.position = Vector2(30, 174)
	arena.size = Vector2(720, 340)
	kotak.add_child(arena)

func _bersih() -> void:
	for c in arena.get_children():
		arena.remove_child(c)
		c.queue_free()

func _tombol(teks: String, pos: Vector2, ukuran: Vector2, cb: Callable, warna := Color("#4fae32"), huruf := 28) -> Button:
	var b = ui.button(teks, cb, huruf, warna, 18)
	b.position = pos
	b.size = ukuran
	arena.add_child(b)
	return b

func _kotak(pos: Vector2, ukuran: Vector2, warna: Color, radius := 8, induk: Control = null) -> Panel:
	var p = Panel.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", ui.style(warna, radius, ui.COKLAT, 3, 0))
	p.position = pos
	p.size = ukuran
	(induk if induk else arena).add_child(p)
	return p

func mulai(kerja_id: String) -> void:
	id = kerja_id
	benar = 0
	ronde = 0
	selesai = false
	jeda = 0.0
	ui.modal.visible = false
	ui.phone.visible = false
	ui.lepas()
	visible = true
	tombol_x.visible = true
	judul.text = game.G.job(id).n
	total = {"kembalian": 5, "karung": 6, "cuci": 14, "ronda": 5}[id]
	_ronde_baru()

func _ronde_baru() -> void:
	_bersih()
	waktu = 0.0
	batas = 0.0
	match id:
		"kembalian": _soal()
		"karung": _karung()
		"cuci": _cuci()
		"ronda": _ronda()
	waktu_bar.visible = batas > 0

# ---------- 1. hitung kembalian ----------
func _soal() -> void:
	var harga: int = (randi() % 37 + 4) * 500
	var bayar = 0
	for u in [5000, 10000, 20000, 50000]:
		if u > harga:
			bayar = u
			break
	jawaban = bayar - harga
	var pilihan = [jawaban]
	while pilihan.size() < 3:
		var x: int = jawaban + [-2000, -1000, -500, 500, 1000, 2000][randi() % 6]
		if x > 0 and not x in pilihan:
			pilihan.append(x)
	pilihan.shuffle()
	batas = 12.0
	info.text = "Pembeli %d dari %d. Hitung kembaliannya!" % [ronde + 1, total]
	var nota = _kotak(Vector2(160, 4), Vector2(400, 130), Color("#ffffff"), 14)
	var t = ui.judul(28, ui.COKLAT, 0)
	t.text = "Belanja:  %s\nUangnya:  %s" % [_rupiah(harga), _rupiah(bayar)]
	t.position = Vector2(60, 24)
	nota.add_child(t)
	for i in 3:
		var nilai: int = pilihan[i]
		_tombol(_rupiah(nilai), Vector2(20 + i * 235, 180), Vector2(210, 110), func(): _jawab(nilai))

func _rupiah(v: int) -> String:
	var t = str(v)
	if t.length() > 3:
		t = t.left(t.length() - 3) + "." + t.right(3)
	return "Rp" + t

func _jawab(nilai: int) -> void:
	if jeda > 0 or selesai:
		return
	var tepat = nilai == jawaban
	if tepat:
		benar += 1
	game._play("uang" if tepat else "ketuk")
	info.text = "Benar!" if tepat else "Salah, kembaliannya " + _rupiah(jawaban)
	_lanjut()

# ---------- 2. angkat karung ----------
func _karung() -> void:
	info.text = "Karung %d dari %d. Tekan ANGKAT saat garis ada di kotak hijau!" % [ronde + 1, total]
	_kotak(Vector2(60, 40), Vector2(600, 56), Color("#e9d9b4"), 12)
	var lebar: float = 150.0 - ronde * 14.0
	var x = randf_range(40, 560 - lebar)
	zona = ColorRect.new()
	zona.color = Color("#5fc23a")
	zona.position = Vector2(60 + x, 44)
	zona.size = Vector2(lebar, 48)
	arena.add_child(zona)
	jarum = ColorRect.new()
	jarum.color = Color("#c0261c")
	jarum.position = Vector2(60, 30)
	jarum.size = Vector2(10, 76)
	arena.add_child(jarum)
	posisi = 0.0
	arah = 1.0
	for i in total:
		_kotak(Vector2(160 + i * 70, 120), Vector2(52, 58), Color("#d2a86a") if i < benar else Color("#efe6d0"), 14)
	_tombol("ANGKAT!", Vector2(210, 205), Vector2(300, 120), _angkat, Color("#ffbe1e"), 40)

func _angkat() -> void:
	if jeda > 0 or selesai:
		return
	var tengah: float = jarum.position.x + 5
	var tepat = tengah >= zona.position.x and tengah <= zona.position.x + zona.size.x
	if tepat:
		benar += 1
	game._play("uang" if tepat else "ketuk")
	info.text = "Mantap, karungnya terangkat!" if tepat else "Meleset, karungnya jatuh."
	_lanjut()

# ---------- 3. cuci motor ----------
func _cuci() -> void:
	batas = 12.0
	info.text = "Gosok semua noda lumpur sebelum waktu habis!"
	_kotak(Vector2(0, 0), Vector2(720, 340), Color("#bfe6ef"), 18)
	# motor
	for x in [150.0, 430.0]:
		_kotak(Vector2(x, 180), Vector2(140, 140), Color("#26232a"), 70)
		_kotak(Vector2(x + 38, 218), Vector2(64, 64), Color("#c7ccd2"), 32)
	_kotak(Vector2(190, 140), Vector2(330, 90), Color("#d6392c"), 30)
	_kotak(Vector2(200, 112), Vector2(200, 44), Color("#2b2628"), 20)
	_kotak(Vector2(440, 60), Vector2(70, 140), Color("#d6392c"), 24)
	_kotak(Vector2(420, 40), Vector2(160, 20), Color("#2b2628"), 10)
	_kotak(Vector2(505, 66), Vector2(70, 50), Color("#ffe58a"), 24)
	_kotak(Vector2(100, 250), Vector2(190, 24), Color("#9aa2ab"), 12)
	var titik = [[180, 150], [290, 185], [400, 160], [250, 115], [470, 90], [460, 175], [205, 245], [500, 245], [130, 210], [330, 130], [560, 205], [380, 215], [530, 70], [120, 258]]
	for p in titik:
		var b = ui.button("", func(): pass, 10, Color("#7a5230"), 33, Color("#4d321c"))
		b.position = Vector2(p[0], p[1]) + Vector2(randf_range(-8, 8), randf_range(-8, 8))
		b.size = Vector2(62, 58)
		arena.add_child(b)
		b.button_down.connect(_gosok.bind(b))

func _gosok(b: Button) -> void:
	if selesai or not b.visible:
		return
	b.visible = false
	benar += 1
	game._play("klik")
	if benar >= total:
		akhiri()

# ---------- 4. ronda kentongan ----------
func _ronda() -> void:
	urutan = []
	for i in [3, 4, 4, 5, 6][ronde]:
		urutan.append(randi() % 2)
	diketuk = 0
	putar = -1
	jeda = 0.0
	info.text = "Ronde %d dari %d. Dengarkan dan lihat urutan kentongan..." % [ronde + 1, total]
	tombol_ronda = [_tombol("TOK", Vector2(110, 60), Vector2(220, 220), _ketuk.bind(0), Color("#a8672c"), 52),
		_tombol("TING", Vector2(390, 60), Vector2(220, 220), _ketuk.bind(1), Color("#2f8be0"), 52)]
	waktu = -0.8

func _ketuk(n: int) -> void:
	if selesai or putar < urutan.size():
		return
	game._play("tok" if n == 0 else "ting")
	if n != urutan[diketuk]:
		info.text = "Salah ketukan!"
		putar = -99
		_lanjut()
		return
	diketuk += 1
	if diketuk >= urutan.size():
		benar += 1
		info.text = "Pas! Kampung aman."
		putar = -99
		_lanjut()

func _lanjut() -> void:
	ronde += 1
	jeda = 1.1
	batas = 0.0

func _process(dt: float) -> void:
	if not visible or selesai:
		return
	if jeda > 0:
		jeda -= dt
		if jeda <= 0:
			if ronde >= total:
				akhiri()
			else:
				_ronde_baru()
		return
	if id == "karung" and jarum:
		posisi += dt * arah * (0.75 + ronde * 0.14)
		if posisi >= 1.0 or posisi <= 0.0:
			arah = -arah
			posisi = clampf(posisi, 0.0, 1.0)
		jarum.position.x = 60 + posisi * 590
	if id == "ronda":
		waktu += dt
		var langkah = int(floorf(waktu / 0.6))
		if langkah > putar and putar >= -1 and putar < urutan.size():
			putar = langkah
			for b in tombol_ronda:
				b.modulate = Color.WHITE
			if putar < urutan.size():
				var n: int = urutan[putar]
				game._play("tok" if n == 0 else "ting")
				tombol_ronda[n].modulate = Color(2.0, 2.0, 1.4)
			else:
				info.text = "Sekarang giliranmu, ketuk dengan urutan yang sama!"
		elif putar >= 0 and putar < urutan.size() and fmod(waktu, 0.6) > 0.4:
			for b in tombol_ronda:
				b.modulate = Color.WHITE
	elif batas > 0:
		waktu += dt
		waktu_bar.value = 1.0 - waktu / batas
		if waktu >= batas:
			if id == "cuci":
				akhiri()
			else:
				info.text = "Kelamaan! Kembaliannya " + _rupiah(jawaban)
				_lanjut()

# ---------- hasil ----------
func hasil() -> float:
	return clampf(float(benar) / total, 0.0, 1.0)

func akhiri() -> void:
	if selesai:
		visible = false
		game._close()
		return
	selesai = true
	var pesan: String = game.G.job_pay(id, hasil())
	_bersih()
	waktu_bar.visible = false
	info.text = ""
	game._play("gong" if hasil() >= 1.0 else "uang")
	var besar = ui.judul(92, Color("#ffbe1e"), 14)
	besar.text = "%d%%" % int(round(hasil() * 100))
	besar.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	besar.size = Vector2(720, 120)
	arena.add_child(besar)
	var t = ui.judul(27, ui.COKLAT, 0)
	t.text = pesan
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.position = Vector2(40, 128)
	t.size = Vector2(640, 100)
	arena.add_child(t)
	_tombol("Terima upah", Vector2(210, 240), Vector2(300, 84), akhiri)
	game._refresh()
