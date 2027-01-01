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
var panggung: Panggung
var latar_noda: Control

func _init(u: Antarmuka, g: Node) -> void:
	ui = u
	game = g
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var redup = ColorRect.new()
	redup.color = Color(0.1, 0.06, 0.02, 0.85)
	redup.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(redup)
	var kotak = Panel.new()
	var gaya = ui.style(ui.KREM, 28, ui.COKLAT, 5)
	gaya.border_width_bottom = 10
	kotak.add_theme_stylebox_override("panel", gaya)
	ui.place(kotak, Control.PRESET_CENTER, Vector2.ZERO, Vector2(1240, 552), self)
	var pita = Panel.new()
	pita.add_theme_stylebox_override("panel", ui.style(Color("#e2662c"), 18, ui.COKLAT, 3))
	pita.position = Vector2(18, 16)
	pita.size = Vector2(1204, 58)
	kotak.add_child(pita)
	judul = ui.judul(28, Color.WHITE, 8)
	judul.position = Vector2(20, 10)
	judul.size = Vector2(640, 40)
	pita.add_child(judul)
	tombol_x = ui.bulat_ikon("tutup", 46, func(): akhiri(), Color("#e0362c"))
	tombol_x.position = Vector2(1150, 6)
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
	panggung = Panggung.new(game)
	kotak.add_child(panggung)
	latar_noda = Control.new()
	latar_noda.mouse_filter = Control.MOUSE_FILTER_IGNORE
	kotak.add_child(latar_noda)

# adegan di kiri dan tombol di kanan; cuci motor memakai adegan selebar layar
func _tata(lebar: bool) -> void:
	info.position = Vector2(30, 80) if lebar else Vector2(676, 92)
	info.size = Vector2(1180, 34) if lebar else Vector2(540, 96)
	waktu_bar.position = Vector2(320, 120) if lebar else Vector2(696, 196)
	waktu_bar.size = Vector2(600, 14) if lebar else Vector2(500, 16)
	arena.position = Vector2(674, 226)
	arena.scale = Vector2(0.76, 0.76)
	arena.visible = not lebar
	if lebar:
		panggung.atur_ukuran(Vector2(18, 142), Vector2(1204, 392))
	else:
		panggung.atur_ukuran(Vector2(18, 84), Vector2(644, 450))
	latar_noda.position = panggung.position
	latar_noda.size = panggung.size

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
	_tata(id == "cuci")
	panggung.vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_viewport().disable_3d = true   # kampung tidak perlu digambar selama bekerja
	panggung.siapkan(id)
	_ronde_baru()

func _ronde_baru() -> void:
	_bersih()
	if id != "cuci":
		panggung.aksi = ""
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
	panggung.reaksi(tepat)
	_lanjut(1.6)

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
	panggung.reaksi(tepat)
	_lanjut(2.5 if tepat else 2.0)

# ---------- 3. cuci motor ----------
func _cuci() -> void:
	batas = 15.0
	info.text = "Ketuk tiap noda lumpur sebelum waktu habis!"
	for c in latar_noda.get_children():
		latar_noda.remove_child(c)
		c.queue_free()
	var titik = [[-0.56, 0.42], [-0.56, 0.16], [-0.72, 0.3], [0.58, 0.42], [0.58, 0.16], [0.75, 0.3], [-0.3, 0.62], [-0.05, 0.4],
		[-0.42, 0.76], [0.42, 0.66], [0.62, 0.62], [0.4, 0.96], [0.15, 0.34], [-0.2, 0.34]]
	var lumpur = game._mat("lumpur", Color("#6b4526"))
	for d in titik:
		var p = Vector3(d[0] + randf_range(-0.03, 0.03), d[1] + randf_range(-0.02, 0.02), 0.19)
		var noda: MeshInstance3D = panggung._bola(0.065, p, lumpur, null, Vector3(1.0, 0.8, 0.35))
		var b = Button.new()
		b.focus_mode = Control.FOCUS_NONE
		for n in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(n, ui.style(Color(1, 1, 1, 0.08), 26, Color(1, 0.95, 0.6, 0.9), 2, 0))
		b.size = Vector2(52, 52)
		b.position = panggung.titik_layar(p) - b.size / 2
		latar_noda.add_child(b)
		b.button_down.connect(_gosok.bind(b, noda, p))

func _gosok(b: Button, noda: MeshInstance3D, p: Vector3) -> void:
	if selesai or not b.visible:
		return
	b.visible = false
	noda.visible = false
	benar += 1
	panggung.gosok(p)
	game._play("klik")
	info.text = "Bersih %d dari %d" % [benar, total]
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
	panggung.ketuk(n)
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

func _lanjut(lama := 1.1) -> void:
	ronde += 1
	jeda = lama
	batas = 0.0

func _process(dt: float) -> void:
	if not visible or selesai:
		return
	if jeda > 0:
		jeda -= dt
		if jeda <= 0:
			if id == "karung" and panggung.aksi == "sukses":
				panggung.taruh_di_truk()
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
				panggung.ketuk(n)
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

func tutup_kerja() -> void:
	visible = false
	panggung.jenis = ""
	panggung.vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	get_viewport().disable_3d = false

# ---------- hasil ----------
func hasil() -> float:
	return clampf(float(benar) / total, 0.0, 1.0)

func akhiri() -> void:
	if selesai:
		tutup_kerja()
		game._close()
		return
	selesai = true
	var pesan: String = game.G.job_pay(id, hasil())
	_bersih()
	for c in latar_noda.get_children():
		c.queue_free()
	_tata(false)
	panggung.tamat(hasil())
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
