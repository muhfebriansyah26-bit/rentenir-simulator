class_name Panggung
extends Control
# Adegan 3D kerja sampingan. Tangan dan kaki digerakkan dengan IK dua tulang
# supaya benar-benar memegang karung, uang, spons, dan pemukul.

const TAJAM := 1.5
var g: Node
var vp: SubViewport
var layar: TextureRect
var dunia: Node3D
var cam: Camera3D
var env: Environment
var matahari: DirectionalLight3D
var jenis = ""
var pekerja: Node3D
var teman: Node3D
var benda = {}
var ukur = {}
var t = 0.0          # waktu adegan
var aksi = ""        # gerakan yang sedang berlangsung
var ta = 0.0         # waktu gerakan itu
var beku = -1.0      # untuk mengambil gambar di tengah gerakan
var naik = 0         # karung yang sudah ada di truk
var sasaran = Vector3.ZERO
var busa: Array = []
var skor = 0.0

func _init(game: Node) -> void:
	g = game
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	vp = SubViewport.new()
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_2X
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(vp)
	layar = TextureRect.new()
	layar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	layar.set_anchors_preset(Control.PRESET_FULL_RECT)
	layar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(layar)
	dunia = Node3D.new()
	vp.add_child(dunia)

func _ready() -> void:
	layar.texture = vp.get_texture()

func atur_ukuran(pos: Vector2, s: Vector2) -> void:
	position = pos
	size = s
	vp.size = Vector2i(s * TAJAM)

func titik_layar(p: Vector3) -> Vector2:
	return cam.unproject_position(p) / TAJAM

# ---------- benda ----------
func _mesh(mesh: Mesh, m: Material, pos: Vector3, induk: Node3D = null, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	mi.rotation = rot
	(induk if induk else dunia).add_child(mi)
	return mi

func _balok(s: Vector3, pos: Vector3, m: Material, induk: Node3D = null, rot := Vector3.ZERO) -> MeshInstance3D:
	var b = BoxMesh.new()
	b.size = s
	return _mesh(b, m, pos, induk, rot)

func _tabung(r: float, h: float, pos: Vector3, m: Material, induk: Node3D = null, rot := Vector3.ZERO) -> MeshInstance3D:
	var c = CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = h
	c.radial_segments = 18
	return _mesh(c, m, pos, induk, rot)

func _bola(r: float, pos: Vector3, m: Material, induk: Node3D = null, skala := Vector3.ONE) -> MeshInstance3D:
	var s = SphereMesh.new()
	s.radius = r
	s.height = r * 2
	s.radial_segments = 14
	s.rings = 8
	var mi = _mesh(s, m, pos, induk)
	mi.scale = skala
	return mi

func _m(nama: String, warna: String, tekstur := "", skala := 1.0) -> StandardMaterial3D:
	return g._mat("pg_" + nama, Color(warna), tekstur, skala)

func _karung_baru() -> Node3D:
	var n = Node3D.new()
	dunia.add_child(n)
	var goni = _m("goni", "#d8c08a", "plaster", 2.0)
	_bola(0.2, Vector3.ZERO, goni, n, Vector3(1.15, 0.8, 1.55))
	for z in [-0.3, 0.3]:
		_bola(0.075, Vector3(0, 0.05, z), goni, n)
	_balok(Vector3(0.47, 0.012, 0.2), Vector3(0, 0.152, 0), _m("cap", "#b8322a"), n)
	var l = Label3D.new()
	l.text = "BERAS 25 kg"
	l.font_size = 40
	l.pixel_size = 0.0019
	l.outline_size = 4
	l.modulate = Color("#fff3d0")
	l.position = Vector3(0.235, 0.02, 0)
	l.rotation.y = PI / 2
	n.add_child(l)
	return n

# ---------- orang ----------
func _orang(i: int, pos: Vector3, yaw: float) -> Node3D:
	var p: Node3D = g._person(i)
	g.remove_child(p)
	dunia.add_child(p)
	p.position = pos
	p.rotation.y = yaw
	var sk: Skeleton3D = p.get_meta("sk")
	g._animate(p, false, 0.0)
	p.position.y = 0
	ukur[p] = {"mata": g._at(sk, "Bip01 L Foot").y}
	return p

# dua tulang mencapai sasaran; tekuk = arah siku atau lutut
func _ik(p: Node3D, atas: String, bawah: String, ujung: String, tujuan: Vector3, tekuk: Vector3) -> void:
	var sk: Skeleton3D = p.get_meta("sk")
	var a: Vector3 = g._at(sk, atas)
	var l1: float = a.distance_to(g._at(sk, bawah))
	var l2: float = g._at(sk, bawah).distance_to(g._at(sk, ujung))
	var ke: Vector3 = tujuan - a
	var d: float = clampf(ke.length(), absf(l1 - l2) + 0.01, l1 + l2 - 0.002)
	var arah = ke.normalized()
	var c: float = clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)
	var samping = (tekuk - arah * tekuk.dot(arah)).normalized()
	var siku: Vector3 = a + arah * c * l1 + samping * sqrt(1.0 - c * c) * l1
	g._aim(sk, atas, bawah, siku - a)
	g._aim(sk, bawah, ujung, a + arah * d - g._at(sk, bawah))

func _kiri(p: Node3D) -> Vector3:
	return p.global_transform.basis.x.normalized()

func _maju(p: Node3D) -> Vector3:
	return p.global_transform.basis.z.normalized()

func _tangan(p: Node3D, sisi: String, tujuan: Vector3) -> void:
	var k = 1.0 if sisi == "L" else -1.0
	_ik(p, "Bip01 %s UpperArm" % sisi, "Bip01 %s Forearm" % sisi, "Bip01 %s Hand" % sisi, tujuan, _kiri(p) * k * 0.8 - _maju(p) * 0.5 - Vector3.UP * 0.4)

func posisi_tangan(p: Node3D, sisi: String) -> Vector3:
	return g._at(p.get_meta("sk"), "Bip01 %s Hand" % sisi)

# badan merendah (jongkok) dengan telapak tetap di lantai, lalu membungkuk
func _badan(p: Node3D, turun: float, bungkuk: float, tunduk := 0.0, toleh := 0.0) -> void:
	var sk: Skeleton3D = p.get_meta("sk")
	p.position.y = -turun
	var sisi = _kiri(p)
	g._bone(sk, "Bip01 Spine", [[sisi, bungkuk * 0.6]])
	g._bone(sk, "Bip01 Spine2", [[sisi, bungkuk * 0.4]])
	g._bone(sk, "Bip01 Head", [[sisi, tunduk - bungkuk * 0.4], [Vector3.UP, toleh]])
	for kaki in ["L", "R"]:
		var k = 1.0 if kaki == "L" else -1.0
		var telapak = Vector3(p.position.x, ukur[p].mata, p.position.z) + sisi * k * 0.13 + _maju(p) * (0.08 * k if turun > 0.05 else 0.0)
		_ik(p, "Bip01 %s Thigh" % kaki, "Bip01 %s Calf" % kaki, "Bip01 %s Foot" % kaki, telapak, _maju(p) + sisi * k * 0.25)

# tangan santai di samping badan
func _santai(p: Node3D, sisi: String) -> Vector3:
	var k = 1.0 if sisi == "L" else -1.0
	var bahu: Vector3 = g._at(p.get_meta("sk"), "Bip01 %s UpperArm" % sisi)
	return bahu + Vector3(0, -0.5, 0) + _kiri(p) * k * 0.08 + _maju(p) * 0.06

func _halus(a: float, b: float, w: float) -> float:
	return smoothstep(a, b, w)

# ---------- susunan adegan ----------
func siapkan(j: String) -> void:
	jenis = j
	t = 0.0
	ta = 0.0
	aksi = ""
	beku = -1.0
	naik = 0
	busa = []
	benda = {}
	ukur = {}
	skor = 0.0
	for c in dunia.get_children():
		dunia.remove_child(c)
		c.queue_free()
	var malam = j == "ronda"
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color({"kembalian": "#bfe6f5", "karung": "#bcdcf0", "cuci": "#c9ecf5", "ronda": "#141c3a"}[j])
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#6a76b0" if malam else "#dfe6ee")
	env.ambient_light_energy = 0.48
	var we = WorldEnvironment.new()
	we.environment = env
	dunia.add_child(we)
	matahari = DirectionalLight3D.new()
	matahari.rotation_degrees = Vector3(-48, 32, 0)
	matahari.light_color = Color("#8fa8ff" if malam else "#fff0d2")
	matahari.light_energy = 0.3 if malam else 0.6
	matahari.shadow_enabled = true
	matahari.shadow_opacity = 0.65
	matahari.directional_shadow_max_distance = 12.0
	dunia.add_child(matahari)
	cam = Camera3D.new()
	cam.fov = 34
	dunia.add_child(cam)
	var lantai = _m("lantai_" + j, "#ffffff", {"kembalian": "paving", "karung": "dirt", "cuci": "paving", "ronda": "dirt"}[j], 0.6)
	_balok(Vector3(16, 0.2, 10), Vector3(0, -0.1, 0), lantai)
	var kayu = _m("kayu", "#ffffff", "wood", 1.2)
	var dinding = _m("dinding", "#f7f0dc", "plaster", 0.5)
	var bata = _m("bata", "#ffffff", "brick", 0.9)
	_balok(Vector3(12, 1.0, 0.2), Vector3(0, 0.5, -2.4), bata)
	for i in 11:
		_mesh(g._rumpun_mesh(Vector3.ZERO, 0.5, 14, 0.85), g._daun("pg_daun%d" % (i % 2), "semak", [Color(0.9, 0.95, 0.85), Color(1.2, 1.2, 1.0)][i % 2]), Vector3(-5.5 + i * 1.1, 1.15 + (i % 3) * 0.18, -2.9), null)
	var arah_kamera = [Vector3(0, 1.6, 4.0), Vector3(0, 0.92, 0)]
	match j:
		"kembalian":
			_balok(Vector3(3.4, 2.3, 0.15), Vector3(0, 1.15, -1.1), dinding)
			for y in [1.25, 1.7]:
				_balok(Vector3(2.6, 0.05, 0.28), Vector3(0, y, -0.92), kayu)
				for i in 10:
					_tabung(0.085, 0.24, Vector3(-1.15 + i * 0.255, y + 0.145, -0.92), _m("toples%d" % (i % 4), ["#e8a21e", "#d9302a", "#3f9e46", "#2f6fb5"][i % 4]))
			_balok(Vector3(2.9, 0.07, 0.9), Vector3(0, 2.25, -0.75), _m("seng", "#ffffff", "zinc", 1.1), null, Vector3(0.22, 0, 0))
			_balok(Vector3(0.5, 0.88, 1.0), Vector3(0, 0.44, -0.05), kayu)
			_balok(Vector3(0.62, 0.06, 1.12), Vector3(0, 0.91, -0.05), _m("meja", "#8a5a34", "wood", 1.4))
			_tabung(0.1, 0.2, Vector3(0.02, 1.04, -0.38), _m("kerupuk", "#f2d27a"))
			pekerja = _orang(0, Vector3(-0.68, 0, 0.05), 1.3)
			teman = _orang(1, Vector3(0.68, 0, 0.05), -1.3)
			benda.uang = _balok(Vector3(0.17, 0.012, 0.085), Vector3.ZERO, _m("uang", "#5cb85c"))
			arah_kamera = [Vector3(0, 1.62, 3.3), Vector3(0, 1.02, 0)]
		"karung":
			pekerja = _orang(4, Vector3(-0.7, 0, 0), PI / 2)
			_balok(Vector3(0.75, 0.16, 0.8), Vector3(-0.15, 0.08, 0), kayu)
			for i in 5:
				var s = _karung_baru()
				s.position = Vector3(-1.5 + (i % 2) * 0.12, 0.16 + (i / 2) * 0.27, -0.75 + (i % 2) * 0.35)
			# bak truk pikap
			var cat = _m("pikap", "#2f6fb5")
			_balok(Vector3(1.3, 0.08, 1.2), Vector3(1.65, 0.62, -0.05), cat)
			_balok(Vector3(1.3, 0.22, 0.06), Vector3(1.65, 0.75, -0.65), cat)
			_balok(Vector3(0.65, 1.0, 1.2), Vector3(2.65, 0.95, -0.05), cat)
			_balok(Vector3(0.05, 0.4, 0.9), Vector3(2.31, 1.2, -0.05), _m("kaca", "#9fd4ea"))
			for x in [1.35, 2.55]:
				_tabung(0.31, 0.22, Vector3(x, 0.31, 0.5), _m("ban", "#1c1c1f"), null, Vector3(PI / 2, 0, 0))
				_tabung(0.14, 0.24, Vector3(x, 0.31, 0.5), _m("pelek", "#c3c8ce"), null, Vector3(PI / 2, 0, 0))
			benda.karung = _karung_baru()
			benda.truk = []
			arah_kamera = [Vector3(0.35, 1.55, 4.4), Vector3(0.35, 0.82, 0)]
		"cuci":
			var motor: Node3D = g.jalanan._rangka(Color("#c93a2e"))
			g.remove_child(motor)
			dunia.add_child(motor)
			motor.rotation.y = PI / 2
			pekerja = _orang(2, Vector3(-0.9, 0, 0.5), 3 * PI / 4)
			benda.spons = _balok(Vector3(0.14, 0.08, 0.1), Vector3.ZERO, _m("spons", "#ffd83c"))
			_tabung(0.17, 0.3, Vector3(1.25, 0.15, 0.35), _m("ember", "#2f8be0"))
			_tabung(0.155, 0.02, Vector3(1.25, 0.3, 0.35), _m("airember", "#bfeaff"))
			_bola(0.9, Vector3(0.05, 0.0, 0.1), _m("genangan", "#8fb7c4"), null, Vector3(1.3, 0.008, 0.6))
			sasaran = Vector3(0, 0.6, 0.18)
			arah_kamera = [Vector3(0, 1.5, 3.9), Vector3(0, 0.82, 0)]
		"ronda":
			for x in [-1.15, 1.15]:
				_balok(Vector3(0.14, 2.3, 0.14), Vector3(x, 1.15, -0.25), kayu)
			_balok(Vector3(2.6, 0.12, 0.16), Vector3(0, 2.05, -0.25), kayu)
			_balok(Vector3(3.0, 0.08, 1.4), Vector3(0, 2.38, -0.35), _m("genteng", "#b85a3c", "roof", 1.2), null, Vector3(0.2, 0, 0))
			var ukuran = [[-0.46, 0.13, 0.75, "#8a5a2b"], [0.46, 0.085, 0.55, "#c79a45"]]
			benda.kentong = []
			for d in ukuran:
				var k = Node3D.new()
				k.position = Vector3(d[0], 2.0, 0.02)
				dunia.add_child(k)
				_tabung(0.008, 0.6, Vector3(0, -0.3, 0), _m("tali", "#3a2a1a"), k)
				_tabung(d[1], d[2], Vector3(0, -0.55 - d[2] / 2, 0), _m("k" + d[3], d[3], "wood", 2.0), k)
				_balok(Vector3(0.035, d[2] * 0.65, 0.03), Vector3(0, -0.55 - d[2] / 2, d[1] - 0.004), _m("celah", "#1c1008"), k)
				benda.kentong.append(k)
			_balok(Vector3(0.9, 0.08, 0.35), Vector3(1.7, 0.45, -0.2), kayu)
			var lampu = OmniLight3D.new()
			lampu.position = Vector3(0, 1.85, 0.7)
			lampu.light_color = Color("#ffb456")
			lampu.light_energy = 2.2
			lampu.omni_range = 4.0
			dunia.add_child(lampu)
			var pijar = _m("pijar", "#ffdc8a")
			pijar.emission_enabled = true
			pijar.emission = Color("#ffb648")
			_bola(0.07, Vector3(0, 1.94, -0.18), pijar)
			pekerja = _orang(9, Vector3(0, 0, -0.18), 0.0)
			teman = _orang(0, Vector3(1.65, 0, -0.1), -0.5)
			benda.pemukul = _tabung(0.022, 0.4, Vector3.ZERO, _m("pemukul", "#6b4426"))
			benda.sisi = 0
			arah_kamera = [Vector3(0, 1.55, 4.0), Vector3(0, 1.08, 0)]
	cam.position = arah_kamera[0]
	cam.look_at(arah_kamera[1])
	_gerak()

# ---------- kejadian dari permainan ----------
func reaksi(sukses: bool) -> void:
	aksi = "sukses" if sukses else "gagal"
	ta = 0.0

func gosok(p: Vector3) -> void:
	sasaran = p
	aksi = "gosok"
	ta = 0.0
	for i in 10:
		var b = _bola(randf_range(0.025, 0.055), p + Vector3(randf_range(-0.1, 0.1), randf_range(-0.08, 0.08), 0.05), _m("busa", "#ffffff"))
		busa.append({"n": b, "umur": 0.0, "laju": Vector3(randf_range(-0.15, 0.15), randf_range(-0.25, 0.1), randf_range(-0.05, 0.1))})

func ketuk(n: int) -> void:
	benda.sisi = n
	aksi = "ketuk"
	ta = 0.0

func tamat(nilai: float) -> void:
	skor = nilai
	aksi = "tamat"
	ta = 0.0

func _process(dt: float) -> void:
	if not is_visible_in_tree() or jenis == "":
		return
	t += dt
	ta += dt
	if beku >= 0:
		ta = beku
	for b in busa.duplicate():
		b.umur += dt
		b.n.position += b.laju * dt
		b.n.scale = Vector3.ONE * maxf(0.01, 1.0 - b.umur / 1.4)
		if b.umur > 1.4:
			b.n.queue_free()
			busa.erase(b)
	_gerak()

# ---------- gerakan ----------
func _gerak() -> void:
	match jenis:
		"kembalian": _gerak_kembalian()
		"karung": _gerak_karung()
		"cuci": _gerak_cuci()
		"ronda": _gerak_ronda()

# gembira atau menyeka keringat di akhir kerja
func _gerak_tamat(p: Node3D) -> void:
	var w = _halus(0.0, 0.5, ta)
	_badan(p, 0.0, 0.0, -0.1 if skor >= 0.8 else 0.25)
	var kepala: Vector3 = g._at(p.get_meta("sk"), "Bip01 Head")
	if skor >= 0.8:
		var ayun = sin(t * 7.0) * 0.07
		for s in ["L", "R"]:
			var k = 1.0 if s == "L" else -1.0
			_tangan(p, s, _santai(p, s).lerp(kepala + _kiri(p) * k * 0.33 + Vector3(0, 0.18 + ayun, 0), w))
	else:
		_tangan(p, "R", _santai(p, "R").lerp(kepala + _maju(p) * 0.16 + _kiri(p) * (sin(t * 4.0) * 0.08) + Vector3(0, 0.07, 0), w))
		_tangan(p, "L", _santai(p, "L"))

func _gerak_kembalian() -> void:
	var p = pekerja
	var c = teman
	var napas = sin(t * 1.8) * 0.008
	var laci = Vector3(-0.28, 0.9, 0.16)
	var tengah = Vector3(0.0, 1.12 + napas, 0.18)
	var uang: MeshInstance3D = benda.uang
	uang.visible = false
	if aksi == "tamat":
		_gerak_tamat(p)
		_badan(c, 0.0, 0.0)
		return
	var tp = Vector3(-0.3, 0.95 + napas, 0.22)
	var tc: Vector3
	var bungkuk = 0.08
	var toleh_c = 0.0
	var tunduk_c = sin(t * 0.9) * 0.05
	_badan(c, 0.0, 0.0)
	tc = _santai(c, "R")
	if aksi == "sukses":
		var ambil = tp.lerp(laci, _halus(0.0, 0.3, ta))
		tp = ambil.lerp(tengah, _halus(0.35, 0.75, ta))
		tc = tc.lerp(tengah + Vector3(0.09, -0.02, 0), _halus(0.35, 0.8, ta))
		tc = tc.lerp(c.position + Vector3(-0.12, 1.02, 0.2), _halus(1.0, 1.35, ta))
		tp = tp.lerp(Vector3(-0.3, 0.95, 0.22), _halus(1.0, 1.4, ta))
		bungkuk += 0.16 * sin(PI * clampf(ta / 1.1, 0.0, 1.0))
		tunduk_c = sin(clampf((ta - 0.9) / 0.6, 0.0, 1.0) * PI * 2) * 0.22
		uang.visible = ta > 0.25
	elif aksi == "gagal":
		toleh_c = sin(ta * 14.0) * 0.45 * (1.0 - _halus(0.7, 1.4, ta))
		var garuk: Vector3 = g._at(p.get_meta("sk"), "Bip01 Head") + _kiri(p) * -0.12 + Vector3(0, 0.1 + sin(t * 18.0) * 0.015, -0.03)
		tp = tp.lerp(garuk, _halus(0.15, 0.55, ta) - _halus(1.1, 1.5, ta))
	_badan(p, 0.0, bungkuk, 0.06)
	_badan(c, 0.0, 0.06, tunduk_c, toleh_c)
	_tangan(p, "R", tp)
	_tangan(p, "L", Vector3(-0.28, 0.95, -0.2))
	var angkat = _halus(0.0, 0.4, ta) if aksi == "gagal" else 0.0
	_tangan(c, "R", tc + Vector3(0, angkat * 0.2, 0))
	_tangan(c, "L", _santai(c, "L") + Vector3(-angkat * 0.25, angkat * 0.3, 0))
	if uang.visible:
		uang.position = posisi_tangan(c, "R") if ta > 0.85 else posisi_tangan(p, "R")
		uang.rotation.y = 0.3

func _gerak_karung() -> void:
	var p = pekerja
	var k: Node3D = benda.karung
	var asal = Vector3(-0.15, 0.32, 0)
	var truk = Vector3(1.25 + (naik % 3) * 0.33, 0.82 + (naik / 3) * 0.26, -0.15)
	if aksi == "tamat":
		k.position = asal
		k.visible = false
		p.position.x = -0.7
		_gerak_tamat(p)
		return
	var turun = 0.0
	var bungkuk = 0.04
	var x = -0.7
	var pegang = false
	var jalan = false
	var pegangan = Vector3.ZERO
	k.position = asal
	k.rotation = Vector3(0, PI / 2, 0)
	k.visible = true
	if aksi == "sukses":
		var jongkok = _halus(0.0, 0.5, ta) - _halus(0.55, 0.95, ta)
		turun = 0.42 * jongkok
		bungkuk += 0.72 * jongkok
		jalan = ta > 0.95 and ta < 1.6 or ta > 1.95 and ta < 2.4
		x = lerpf(-0.7, 0.68, _halus(0.95, 1.6, ta))
		x = lerpf(x, -0.7, _halus(1.95, 2.4, ta))
		pegang = ta > 0.25 and ta < 1.85
		bungkuk += 0.25 * (_halus(1.55, 1.75, ta) - _halus(1.85, 2.05, ta))
	elif aksi == "gagal":
		var jongkok = _halus(0.0, 0.45, ta) - _halus(1.1, 1.7, ta)
		turun = 0.38 * jongkok
		bungkuk += 0.65 * jongkok
		pegang = ta > 0.25 and ta < 0.8
	p.position.x = x
	if jalan:
		var balik = ta > 1.9
		p.rotation.y = -PI / 2 if balik else PI / 2
		g._animate(p, true, ta * 10.0)
	else:
		p.rotation.y = PI / 2
		_badan(p, turun, bungkuk, 0.1)
	var dada: Vector3 = p.position + _maju(p) * 0.4 + Vector3(0, 1.0 - turun * 1.35, 0)
	if aksi == "sukses":
		var w = _halus(0.0, 0.45, ta)
		pegangan = Vector3(asal.x - 0.12, asal.y + 0.02, 0).lerp(Vector3(dada.x, dada.y, 0), _halus(0.55, 0.95, ta))
		if ta >= 0.95:
			pegangan = Vector3(dada.x, dada.y, 0)
		pegangan = pegangan.lerp(truk + Vector3(-0.1, 0.06, 0.15), _halus(1.55, 1.85, ta))
		for s in ["L", "R"]:
			var sisi = 1.0 if s == "L" else -1.0
			var di: Vector3 = _santai(p, s)
			if ta < 1.9:
				di = di.lerp(pegangan + _kiri(p) * sisi * 0.27, w)
			_tangan(p, s, di)
		if pegang and ta > 0.55:
			k.position = (posisi_tangan(p, "L") + posisi_tangan(p, "R")) / 2.0 + Vector3(0.04, 0.05, 0)
			k.position = k.position.lerp(truk, _halus(1.6, 1.85, ta))
		elif ta >= 1.85:
			k.position = truk
	elif aksi == "gagal":
		var w = _halus(0.0, 0.4, ta) - _halus(0.9, 1.3, ta)
		var angkat = _halus(0.45, 0.75, ta)
		pegangan = Vector3(asal.x - 0.12, asal.y + 0.02 + angkat * 0.28, 0)
		var pinggang: Vector3 = p.position + _maju(p) * -0.14 + _kiri(p) * -0.1 + Vector3(0, 0.88, 0)
		for s in ["L", "R"]:
			var sisi = 1.0 if s == "L" else -1.0
			var di: Vector3 = _santai(p, s).lerp(pegangan + _kiri(p) * sisi * 0.27, w)
			if s == "R":
				di = di.lerp(pinggang, _halus(1.3, 1.7, ta))
			_tangan(p, s, di)
		var jatuh = _halus(0.8, 1.0, ta)
		k.position.y = asal.y + angkat * 0.28 * (1.0 - jatuh)
		k.rotation.x = sin(clampf((ta - 0.8) * 5.0, 0.0, PI)) * 0.35
	else:
		_tangan(p, "L", _santai(p, "L"))
		_tangan(p, "R", _santai(p, "R"))

# karung yang berhasil tetap tinggal di bak truk
func taruh_di_truk() -> void:
	var s = _karung_baru()
	s.position = Vector3(1.25 + (naik % 3) * 0.33, 0.82 + (naik / 3) * 0.26, -0.15)
	s.rotation.y = PI / 2
	naik += 1

func _gerak_cuci() -> void:
	var p = pekerja
	if aksi == "tamat":
		benda.spons.visible = false
		p.rotation.y = 0.3
		p.position = Vector3(-0.95, 0, 0.35)
		_gerak_tamat(p)
		return
	# bergeser ke dekat noda yang sedang digosok
	var berdiri = Vector3(clampf(sasaran.x - 0.27, -1.1, 0.55), 0, 0.46)
	p.position.x = lerpf(p.position.x, berdiri.x, 0.18)
	p.position.z = berdiri.z
	p.rotation.y = atan2(sasaran.x - p.position.x, 0.18 - p.position.z)
	var rendah = clampf((1.1 - sasaran.y) / 0.75, 0.0, 1.0)
	var jauh = Vector2(p.position.x - berdiri.x, 0).length()
	_badan(p, rendah * 0.5, 0.26 + rendah * 0.42, 0.22)
	var putar = t * (13.0 if aksi == "gosok" and ta < 0.9 else 5.0)
	var usap = Vector3(cos(putar), sin(putar), 0) * (0.07 if jauh < 0.3 else 0.02)
	_tangan(p, "R", sasaran + usap + Vector3(0, 0, 0.07))
	_tangan(p, "L", Vector3(p.position.x, 0, 0) + Vector3(0.05, clampf(sasaran.y + 0.15, 0.6, 1.0), 0.16))
	benda.spons.visible = true
	benda.spons.position = posisi_tangan(p, "R") + Vector3(0.03, -0.02, -0.05)
	benda.spons.rotation.z = usap.x * 3.0

func _gerak_ronda() -> void:
	var p = pekerja
	var s: int = benda.sisi
	var kn: Node3D = benda.kentong[s]
	var sasar = Vector3(kn.position.x + (0.12 if s == 0 else -0.09), 1.18, 0.12)
	for i in 2:
		var goyang = 0.0
		if aksi == "ketuk" and i == s and ta > 0.16:
			goyang = sin((ta - 0.16) * 22.0) * 0.09 * maxf(0.0, 1.0 - (ta - 0.16) * 2.2)
		benda.kentong[i].rotation.z = goyang * (1.0 if s == 0 else -1.0)
	var c = teman
	_badan(c, 0.0, 0.0, sin(t * 0.7) * 0.08, sin(t * 0.4) * 0.35)
	_tangan(c, "L", _santai(c, "L"))
	_tangan(c, "R", _santai(c, "R"))
	if aksi == "tamat":
		benda.pemukul.visible = false
		_gerak_tamat(p)
		return
	var napas = sin(t * 1.8) * 0.01
	var siap = Vector3(0, 1.1 + napas, 0.18)
	var di = siap
	var putar = 0.0
	if aksi == "ketuk":
		var ancang = siap.lerp(Vector3(0, 1.4, 0.22), _halus(0.0, 0.09, ta))
		di = ancang.lerp(sasar, _halus(0.09, 0.17, ta))
		di = di.lerp(siap, _halus(0.3, 0.55, ta))
		putar = (1.0 if s == 0 else -1.0) * (_halus(0.0, 0.17, ta) - _halus(0.3, 0.55, ta))
	p.rotation.y = putar * -0.45
	_badan(p, 0.04 * absf(putar), 0.1 * absf(putar), 0.08, putar * 0.15)
	_tangan(p, "R", di)
	_tangan(p, "L", Vector3(0.2, 0.95, 0.06))
	var ujung: Vector3 = posisi_tangan(p, "R")
	var arah = (Vector3(putar * 0.8, 0.9 - absf(putar) * 0.7, 0.35)).normalized()
	benda.pemukul.visible = true
	benda.pemukul.position = ujung + arah * 0.14
	benda.pemukul.basis = Basis(Quaternion(Vector3.UP, arah))
