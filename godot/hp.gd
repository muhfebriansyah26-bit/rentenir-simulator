class_name Telepon
extends Control
# Handphone: layar kunci sederhana, aplikasi, obrolan dengan nasabah, bank, anak buah, pesan makan.

const W := 318.0
const H := 556.0
var ui: Antarmuka
var game: Node
var isi: VBoxContainer
var gulung: ScrollContainer
var jam: Label
var kepala: Label
var latar: TextureRect
var kini: Callable

func _init(u: Antarmuka, g: Node) -> void:
	ui = u
	game = g
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var redup = ColorRect.new()
	redup.color = Color(0, 0, 0, 0.55)
	redup.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(redup)
	var badan = Panel.new()
	var gaya = ui.style(Color("#0b0b0d"), 46, Color("#5b5e66"), 3)
	gaya.shadow_size = 24
	gaya.shadow_color = Color(0, 0, 0, 0.6)
	badan.add_theme_stylebox_override("panel", gaya)
	ui.place(badan, Control.PRESET_CENTER, Vector2.ZERO, Vector2(W, H), self)
	# tombol samping
	for t in [[-4.0, 120.0, 60.0], [-4.0, 190.0, 60.0], [W, 150.0, 80.0]]:
		var k = ColorRect.new()
		k.color = Color("#3b3d44")
		k.position = Vector2(t[0], t[1])
		k.size = Vector2(4, t[2])
		badan.add_child(k)
	var layar = Panel.new()
	layar.add_theme_stylebox_override("panel", ui.style(Color("#11141c"), 36))
	layar.position = Vector2(9, 9)
	layar.size = Vector2(W - 18, H - 18)
	layar.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	badan.add_child(layar)
	var grad = Gradient.new()
	grad.set_color(0, Color("#1d2b53"))
	grad.set_color(1, Color("#b0532f"))
	var tex = GradientTexture2D.new()
	tex.gradient = grad
	tex.fill_from = Vector2(0, 0)
	tex.fill_to = Vector2(0.6, 1)
	latar = TextureRect.new()
	latar.texture = tex
	latar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	latar.size = layar.size
	latar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layar.add_child(latar)
	# baris status, lubang kamera, sinyal, baterai
	jam = ui.label(14)
	jam.position = Vector2(24, 7)
	layar.add_child(jam)
	var lensa = Panel.new()
	lensa.add_theme_stylebox_override("panel", ui.style(Color("#000000"), 9))
	lensa.position = Vector2(layar.size.x / 2 - 9, 7)
	lensa.size = Vector2(18, 18)
	layar.add_child(lensa)
	for i in 4:
		var s = ColorRect.new()
		s.color = Color.WHITE
		s.position = Vector2(layar.size.x - 82 + i * 6, 21 - i * 3)
		s.size = Vector2(4, 4 + i * 3)
		layar.add_child(s)
	var bat = Panel.new()
	bat.add_theme_stylebox_override("panel", ui.style(Color(0, 0, 0, 0), 3, Color.WHITE, 1))
	bat.position = Vector2(layar.size.x - 50, 11)
	bat.size = Vector2(26, 13)
	layar.add_child(bat)
	var daya = ColorRect.new()
	daya.color = Color("#7ee08a")
	daya.position = Vector2(3, 3)
	daya.size = Vector2(17, 7)
	bat.add_child(daya)
	kepala = ui.label(21)
	kepala.position = Vector2(18, 36)
	kepala.size = Vector2(layar.size.x - 36, 30)
	kepala.clip_text = true
	layar.add_child(kepala)
	gulung = ScrollContainer.new()
	gulung.position = Vector2(12, 72)
	gulung.size = Vector2(layar.size.x - 24, layar.size.y - 72 - 58)
	gulung.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	layar.add_child(gulung)
	isi = VBoxContainer.new()
	isi.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	isi.add_theme_constant_override("separation", 8)
	gulung.add_child(isi)
	# tombol navigasi
	var nav = [["kembali", _kembali], ["rumah", beranda], ["tutup", func(): game._close()]]
	for i in 3:
		var b = ui.button("", nav[i][1], 14, Color(0, 0, 0, 0.35), 18, Color(0, 0, 0, 0))
		b.position = Vector2(20 + i * 92, layar.size.y - 50)
		b.size = Vector2(76, 40)
		layar.add_child(b)
		ui.ikon(b, nav[i][0], Vector2(27, 9), 22)

var induk: Callable

func _kembali() -> void:
	if induk.is_valid():
		induk.call()
	else:
		game._close()

func _halaman(judul: String, atas: Callable) -> void:
	ui.modal.visible = false
	ui.lepas()
	visible = true
	induk = atas
	kepala.text = judul
	latar.modulate = Color.WHITE if judul == "" else Color(0.22, 0.22, 0.26)
	jam.text = game.G.jam(game.G.S.time)
	gulung.scroll_vertical = 0
	for c in isi.get_children():
		isi.remove_child(c)
		c.queue_free()

func _teks(t: String, ukuran := 15, warna := Color("#e9e4da")) -> Label:
	var l = ui.label(ukuran, warna)
	l.text = t
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	isi.add_child(l)
	return l

func _tombol(t: String, cb: Callable, aktif := true, warna := Color(0.19, 0.21, 0.27)) -> Button:
	var b = ui.button(t, cb, 15, warna, 14, Color(1, 1, 1, 0.08))
	b.custom_minimum_size = Vector2(0, 46)
	b.disabled = not aktif
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	isi.add_child(b)
	return b

func beranda() -> void:
	_halaman("", Callable())
	var besar = _teks(game.G.jam(game.G.S.time), 52, Color.WHITE)
	besar.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var tgl = _teks("Hari ke-%d  ·  %s" % [game.G.S.day, game.G.weather().n], 15)
	tgl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var kisi = GridContainer.new()
	kisi.columns = 3
	kisi.add_theme_constant_override("h_separation", 18)
	kisi.add_theme_constant_override("v_separation", 14)
	kisi.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	isi.add_child(kisi)
	var app = [["Obrolan", "chat", "#25a35a", obrolan], ["Bank", "bank", "#2767c9", bank], ["Anak Buah", "anak", "#7a4fc0", anak_buah],
		["Pesan Antar", "makan", "#d9502f", makan], ["Kabar", "kabar", "#c58a17", kabar], ["Misi", "misi", "#b83363", func(): game._menu_misi()], ["Kerja", "kerja", "#1f8a80", lowongan]]
	for a in app:
		var kotak = VBoxContainer.new()
		kisi.add_child(kotak)
		var b = ui.button("", a[3], 14, Color(a[2]), 18, Color(1, 1, 1, 0.25))
		b.custom_minimum_size = Vector2(70, 70)
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		kotak.add_child(b)
		ui.ikon(b, a[1], Vector2(15, 15), 40)
		var l = ui.label(13)
		l.text = a[0]
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.custom_minimum_size = Vector2(76, 0)
		kotak.add_child(l)

func lowongan() -> void:
	_halaman("Kerja sampingan", beranda)
	var G = game.G
	_teks("Sekarang %s · energi %d. Datangi tempatnya untuk mulai." % [G.jam(G.S.time), int(G.S.energy)], 13, Color("#a9b0bd"))
	for j in Logika.JOBS:
		_teks(j.n, 16, Color.WHITE)
		_teks("Tempat: " + j.tempat, 12, ui.EMAS)
		_teks("%s–%s · upah sampai %s · energi -%d\n%s" % [G.jam(j.dari), G.jam(j.sampai), G.rp(G.job_wage(j.id)), j.energi, j.d], 12, Color("#a9b0bd"))
		var halang: String = G.job_block(j.id)
		var selesai_: bool = G.S.used.has("job" + j.id)
		_tombol("Sudah dikerjakan hari ini" if selesai_ else ("Tunjukkan jalan" + ("" if halang == "" else " (" + halang.to_lower() + ")")), func(): game._arahkan(j.id), not selesai_, Color("#2f9e44") if halang == "" else Color("#3a3f4f"))

func obrolan() -> void:
	_halaman("Obrolan", beranda)
	var G = game.G
	for p in G.here():
		var a = G.info(p.i)
		var l = G.loan_of(p.i)
		var st = "sudah pergi" if p.gone else ("utang %s%s" % [G.rp(G.owe(l)), " · JATUH TEMPO" if l.state != "jalan" else ""] if l != null else ("sedang butuh pinjaman" if p.ask != null else a.job))
		var b = _tombol("", ruang.bind(p.i))
		b.custom_minimum_size = Vector2(0, 58)
		var foto = Panel.new()
		foto.mouse_filter = Control.MOUSE_FILTER_IGNORE
		foto.add_theme_stylebox_override("panel", ui.style(Color.from_hsv(fmod(p.i * 0.13, 1.0), 0.55, 0.75), 21))
		foto.position = Vector2(8, 8)
		foto.size = Vector2(42, 42)
		b.add_child(foto)
		var huruf = ui.label(19)
		huruf.text = a.name.split(" ")[-1].substr(0, 1)
		huruf.position = Vector2(0, 7)
		huruf.size = Vector2(42, 28)
		huruf.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		foto.add_child(huruf)
		for t in [[a.name, 16, Color.WHITE, 7.0], [st, 12, Color("#ff8a75") if "TEMPO" in st else Color("#a9b0bd"), 31.0]]:
			var x = ui.label(t[1], t[2])
			x.text = t[0]
			x.position = Vector2(60, t[3])
			x.size = Vector2(200, 22)
			x.clip_text = true
			b.add_child(x)

func _gelembung(t: String, saya: bool) -> void:
	var baris = HBoxContainer.new()
	baris.alignment = BoxContainer.ALIGNMENT_END if saya else BoxContainer.ALIGNMENT_BEGIN
	isi.add_child(baris)
	var g = PanelContainer.new()
	g.add_theme_stylebox_override("panel", ui.style(Color("#1f6b4a") if saya else Color("#2b2f3a"), 14))
	baris.add_child(g)
	var l = ui.label(14)
	l.text = t
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(minf(200, 9 + t.length() * 7.4), 0)
	g.add_child(l)

func ruang(f: int) -> void:
	var G = game.G
	var a = G.info(f)
	_halaman(a.name, obrolan)
	_teks("%s · percaya %d" % [a.job, int(G.S.folk[f].trust)], 12, Color("#a9b0bd"))
	if not G.S.has("chat"):
		G.S.chat = {}
	for m in G.S.chat.get(f, []):
		_gelembung(m[1], m[0])
	var kalimat = {"kabar": "Apa kabar? Sehat semua di rumah?", "tawar": "Kalau butuh modal, saya bisa bantu.", "transfer": "Sudah jatuh tempo. Tolong transfer hari ini.",
		"ingat": "Sekadar mengingatkan, jatuh temponya sebentar lagi.", "ancam": "Jangan sampai saya yang datang ke rumah.", "ringan": "Saya beri tambahan waktu dua hari.", "balik": "Masih mau jadi langganan saya?"}
	for x in G.phone_actions(f):
		_tombol(x[1], func():
			var jawab: String = G.phone(f, x[0])
			var log_: Array = G.S.chat.get(f, [])
			log_.append([true, kalimat[x[0]]])
			log_.append([false, jawab.trim_prefix("\"").trim_suffix("\"")])
			G.S.chat[f] = log_.slice(-12)
			G.save()
			game._play("klik")
			game._refresh()
			ruang(f), not G.S.used.has(x[0] + str(f)), Color("#3a3f4f"))
	_ke_bawah()

func _ke_bawah() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	gulung.scroll_vertical = 100000

func _hasil(t: String, lagi: Callable) -> void:
	game.G.save()
	game._play("uang")
	game._refresh()
	lagi.call()
	ui.say(t)
	_teks(t, 15, ui.EMAS)
	isi.move_child(isi.get_child(-1), 0)

func bank() -> void:
	_halaman("Bank", beranda)
	var G = game.G
	var S: Dictionary = G.S
	_teks("Saldo tunai", 13, Color("#a9b0bd"))
	_teks(G.rp(S.cash), 32, ui.EMAS)
	_teks("Piutang di nasabah: " + G.rp(G.receivable()), 14)
	if not S.drop and S.sem < 8:
		_teks("Uang kuliah Dinda, batas hari %d" % S.semDue, 13, Color("#a9b0bd"))
		_tombol("Bayar semester %d (%s)" % [S.sem + 1, G.rp(G.D.TUITION[S.sem])], func(): _hasil(G.pay_sem(), bank), S.cash >= G.D.TUITION[S.sem])
	_teks("Bos Besar", 13, Color("#a9b0bd"))
	if S.debt:
		_tombol("Lunasi %s (hari %d)" % [G.rp(S.debt.pay), S.debt.due], func(): _hasil(G.repay(), bank), S.cash >= S.debt.pay)
	else:
		_tombol("Pinjam modal", func(): _hasil(G.borrow(), bank))

func anak_buah() -> void:
	_halaman("Anak Buah", beranda)
	var G = game.G
	var ada = false
	for w in G.D.STAFF:
		if G.S.up.anak < w.lv:
			continue
		ada = true
		_teks("%s · %s" % [w.n, w.job], 16, Color.WHITE)
		_teks(w.d, 13, Color("#a9b0bd"))
		_tombol("Suruh " + w.n, func():
			if w.id == "ucok":
				pilih_tagih()
			else:
				_hasil(G.order(w.id), anak_buah), not G.S.used.has("staff" + w.id))
	if not ada:
		_teks("Belum punya anak buah. Rekrut lewat menu Toko.")

func pilih_tagih() -> void:
	_halaman("Tagih siapa?", anak_buah)
	var G = game.G
	var ada = false
	for l in G.S.loans:
		if l.state != "jalan":
			ada = true
			_tombol("%s (%s)" % [G.info(l.i).name, G.rp(G.owe(l))], func(): _hasil(G.order("ucok", l.i), anak_buah))
	if not ada:
		_teks("Belum ada yang jatuh tempo.")

func makan() -> void:
	_halaman("Pesan Antar", beranda)
	var G = game.G
	_teks("Energi %d/100 · ongkir Rp5 rb, sampai 30 menit" % int(G.S.energy), 13, Color("#a9b0bd"))
	for item in G.D.FOOD:
		var harga: float = item[1] + 5000
		_tombol("%s\n%s · +%d energi" % [item[0], G.rp(harga), item[2]], func(): _hasil(G.eat(item[0], harga, item[2], 30), makan), G.S.energy < 100 and G.S.cash >= harga)

func kabar() -> void:
	_halaman("Kabar", beranda)
	for m in game.G.S.msgs.slice(0, 12):
		_teks(m.from, 14, ui.EMAS)
		_teks(m.text, 14)
