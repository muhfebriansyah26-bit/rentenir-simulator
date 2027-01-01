extends Node3D
# Rentenir Simulator: kampung, warga, dan alur permainan.
# Tata letak sama dengan versi lama (petak 3 m, lebar 15, panjang 21).

const U := 3.0
const ROWS := [3, 8, 13, 18]
const HOUSE_X := [1, 4, 9, 12]
const PEOPLE := ["Male_Adult_12", "Female_Adult_05", "Female_Adult_14", "Construction_Male_01", "Delivery_Male_01", "Business_Male_01", "Female_Adult_01", "Female_Adult_09", "Business_Female_02", "Construction_Male_02"]

var mats = {}
var tools = {}
var walls: Array[Rect2] = []
var rng = RandomNumberGenerator.new()
var cam: Camera3D
var sun: DirectionalLight3D
var player: Node3D
var walkers: Array = []
var ui: Antarmuka
var G = Logika.new()
var env: Environment
var doors: Array = []
var marks: Array = []
var spots: Array = []
var target = {}
var animals: Array = []
var lamps: Array = []
var rain: CPUParticles3D
var sounds = {}
var music: AudioStreamPlayer
var tick = 0.0
var active = false
var muted = false
var ringan = false  # mode grafis ringan untuk HP lemah
var clock = 0.0
var near_cam = false
var cam_yaw = -0.76
var cam_zoom = 1.0
var cam_lift = 1.0
var gait = 0.0
var air: Array[Rect2] = []
const LOKASI := {"kembalian": Vector3(15.3, 0, 54.3), "karung": Vector3(34.5, 0, 12.4), "cuci": Vector3(8.0, 0, 27.8), "ronda": Vector3(35.6, 0, 54.0)}
var penanda = {}
var panah: Node3D
var jalanan: Jalanan

func _ready() -> void:
	rng.seed = 7
	_environment()
	_ground()
	for r in ROWS.size():
		var row: int = ROWS[r]
		for i in HOUSE_X.size():
			var cx: float = (HOUSE_X[i] + 0.5) * U
			_house(cx, row * U - 0.8, row + i)
			doors.append(Vector3(cx - 0.55, 0, row * U + 0.55))
		for x in ([0.4, 8.4] if row == 18 else [0.4, 6.4, 8.4, 16.2]):
			_palm(x * U, (row - 1.0) * U) if int(x * 10) % 3 else _banana(x * U, (row - 1.0) * U)
		_stall(25.8, row * U + 0.28, r)
		_pole(20.4, row * U - 0.4)
		_bunting(row * U + 1.5, 3.0, 19.0) if r % 2 == 0 else _bunting(row * U + 1.5, 26.0, 43.0)
	_village()
	jalanan = Jalanan.new(self)
	jalanan.pasang_pedagang()
	_lokasi_kerja()
	for i in 260:
		var p = Vector2(rng.randf_range(-9, 54), rng.randf_range(-7, 70))
		if _on_grass(p):
			_bush(p.x, p.y)
	_flush()
	player = _person(0)
	jalanan.pasang_motor()
	for i in 11:
		var w = _person(1 + i % (PEOPLE.size() - 1))
		var row: int = ROWS[i % ROWS.size()]
		var z = row * U + (2.55 if i % 2 == 0 else 2.8)
		w.position = Vector3(rng.randf_range(2, 42), 0, z)
		walkers.append({"node": w, "dir": 1.0 if i % 2 == 0 else -1.0, "speed": rng.randf_range(0.7, 1.2), "phase": rng.randf() * TAU})
	_animals()
	for i in doors.size():
		var m = Label3D.new()
		m.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		m.no_depth_test = true
		m.font_size = 56
		m.outline_size = 18
		m.pixel_size = 0.009
		m.position = doors[i] + Vector3(0.55, 3.9, -1.6)
		add_child(m)
		marks.append(m)
	cam = Camera3D.new()
	cam.fov = 28
	cam.far = 220
	add_child(cam)
	_sounds()
	_rain()
	ui = Antarmuka.new()
	add_child(ui)
	ui.build(_on_action, self)
	player.position = Vector3(16.0, 0, 55.4)
	_camera()
	if OS.get_environment("RS_TEST") != "":
		_selftest()
	elif OS.get_environment("RS_SHOT") != "":
		_shot()
	else:
		if FileAccess.get_file_as_string("user://mutu.txt") == "ringan":
			_mutu(true)
		_title()

func _shot() -> void:
	G.fresh()
	active = true
	var out = OS.get_environment("RS_SHOT")
	_refresh()
	await _snap(out, 90)
	# ukur lama satu bingkai tiap fitur grafis (di server uji, tanpa GPU)
	var daun = get_children().filter(func(c): return c is MeshInstance3D and c.material_override is ShaderMaterial)
	var normal = mats.values().filter(func(m): return m is StandardMaterial3D and m.normal_texture != null)
	var vp = get_viewport()
	var uji = {
		"penuh": func(): pass,
		"tanpa_bayangan": func(): sun.shadow_enabled = false,
		"tanpa_timbul": func(): normal.map(func(m): m.normal_enabled = false),
		"tanpa_msaa": func(): vp.msaa_3d = Viewport.MSAA_DISABLED,
		"tanpa_warna": func(): env.adjustment_enabled = false,
		"tanpa_daun": func(): daun.map(func(c): c.visible = false),
		"ringan": func(): _mutu(true),
	}
	for nama in uji:
		uji[nama].call()
		for i in 4:
			await get_tree().process_frame
		var mulai = Time.get_ticks_msec()
		for i in 12:
			await get_tree().process_frame
		print("BINGKAI ", nama, "=", (Time.get_ticks_msec() - mulai) / 12.0, " ms")
		if nama != "ringan":
			_mutu(false)
			daun.map(func(c): c.visible = true)
	await _snap(out.replace(".png", "_ringan.png"), 2)
	_mutu(false)
	player.position = Vector3(19.5, 0, 55.2)
	await _snap(out.replace(".png", "_warung.png"), 40)
	player.position = Vector3(19.5, 0, 55.2)
	ui.visible = false
	await _snap(out.replace(".png", "_bersih.png"), 20)
	ui.visible = true
	var yaw = -0.76
	var right = Vector3(cos(yaw), 0, -sin(yaw))
	var back = Vector3(sin(yaw), 0, cos(yaw))
	near_cam = true
	player.position = Vector3(17.0, 0, 46.6)
	for i in walkers.size():
		var n: Node3D = walkers[i].node
		n.position = player.position + right * (i % 6 - 2.5) * 0.8 - back * (0.2 + 1.2 * floorf(i / 6.0))
		walkers[i].pose = true
	await _snap(out.replace(".png", "_dekat.png"), 60)
	near_cam = false
	for i in G.D.FOLK.size():
		if G.S.folk[i].ask != null:
			_door(i)
			break
	await _snap(out.replace(".png", "_dialog.png"), 20)
	ui.close()
	for w in walkers:
		w.erase("pose")
	player.position = Vector3(19.5, 0, 55.2)
	cam_yaw = 1.9
	cam_zoom = 0.45
	await _snap(out.replace(".png", "_putar.png"), 40)
	cam_yaw = -0.76
	cam_zoom = 1.0
	G.S.time = 660.0
	G.S.used = {}
	G.S.tujuan = "karung"
	player.position = Vector3(16.0, 0, 10.5)
	await _snap(out.replace(".png", "_tuju.png"), 20)
	player.position = Vector3(34.0, 0, 11.6)
	await _snap(out.replace(".png", "_pasar.png"), 20)
	G.S.time = 930.0
	player.position = Vector3(8.6, 0, 27.0)
	await _snap(out.replace(".png", "_cucian.png"), 20)
	G.S.tujuan = ""
	player.position = Vector3(11.5, 0, 55.2)
	cam_zoom = 0.75
	for i in 3:
		var n: Node3D = jalanan.motor[2 + i % 2].node
		n.position = Vector3([6.5, 15.5, 2.0][i], 0, 54.0 + [1.05, 1.95, 1.05][i])
	jalanan.motor[4].node.position = Vector3(2.0, 0, 55.05)
	await _snap(out.replace(".png", "_jalan.png"), 8)
	cam_zoom = 1.0
	player.position = Vector3(19.5, 0, 55.2)
	ui.phone.beranda()
	await _snap(out.replace(".png", "_hp.png"), 20)
	ui.phone.lowongan()
	await _snap(out.replace(".png", "_lowongan.png"), 20)
	for j in Logika.JOBS:
		G.S.used = {}
		G.S.energy = 100.0
		G.S.time = j.dari + 5.0
		_mulai_kerja(j.id)
		var pg: Panggung = ui.kerja.panggung
		match j.id:
			"kembalian":
				pg.reaksi(true)
				pg.beku = 0.8
			"karung":
				pg.reaksi(true)
				pg.beku = 1.0
			"cuci":
				pg.gosok(Vector3(-0.3, 0.62, 0.19))
				pg.beku = 0.3
			"ronda":
				ui.kerja.putar = 99
				pg.ketuk(0)
				pg.beku = 0.18
		await _snap(out.replace(".png", "_kerja_" + j.id + ".png"), 14)
		if j.id == "karung":
			pg.reaksi(true)
			pg.beku = 0.5
			await _snap(out.replace(".png", "_karung_jongkok.png"), 8)
		pg.beku = -1.0
		if j.id == "cuci":
			ui.kerja.benar = 11
			ui.kerja.akhiri()
			await _snap(out.replace(".png", "_hasil.png"), 12)
		ui.kerja.tutup_kerja()
	G.S.chat = {0: [[true, "Apa kabar? Sehat semua di rumah?"], [false, "Alhamdulillah sehat. Makasih sudah diperhatikan."]]}
	ui.phone.ruang(0)
	await _snap(out.replace(".png", "_chat.png"), 20)
	S_night()
	ui.close()
	for w in walkers:
		w.erase("pose")
	player.position = Vector3(36.0, 0, 55.2)
	await _snap(out.replace(".png", "_malam.png"), 60)
	print("draw_calls=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " primitives=", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	get_tree().quit()

func S_night() -> void:
	G.S.time = 1150.0

func _snap(path: String, frames: int) -> void:
	for i in frames:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(path)

# main otomatis ratusan hari untuk mencari kesalahan skrip
func _selftest() -> void:
	for game in 6:
		G.fresh()
		G.S.cash = 5e7
		for day in 60:
			if G.S.over != "":
				break
			for p in G.here():
				if p.ask != null and randf() < 0.7:
					G.lend(p.i, G.pick(G.rates()))
				var l = G.loan_of(p.i)
				if l != null and l.state != "jalan":
					G.visit_due(p.i)
					if G.loan_of(p.i) != null:
						match randi() % 4:
							0: G.collect(p.i, "baik")
							1: G.collect(p.i, "keras")
							2: G.collect(p.i, "ikhlas")
							3: G.seize(p.i, G.goods_of(p.i).map(func(x): return x.id), randf() < 0.5)
				var acts = G.phone_actions(p.i)
				if randf() < 0.3:
					G.phone(p.i, G.pick(acts)[0])
			for q in G.quests():
				G.quest_do(q, randi() % q.ch.size())
			for u in G.D.UPG:
				if G.up_cost(u.id) != null and randf() < 0.1:
					G.buy(u.id)
			for g in G.S.gudang.duplicate():
				if randf() < 0.5:
					G.sell_good(g) if randf() < 0.5 else G.return_good(g)
			for w in G.D.STAFF:
				G.order(w.id, G.S.loans[0].i if G.S.loans.size() else -1)
			G.S.time = 1200.0
			G.tick_tasks()
			G.azab_tick(400)
			if G.raid_due():
				G.bribe(randi() % 3) if randf() < 0.5 else G.surrender()
			G.check_missions()
			G.pay_sem()
			G.borrow() if randf() < 0.05 else G.repay()
			G.sedekah(randi() % 3)
			G.promote()
			G.next_day()
			G.save()
			assert(G.load_save())
		print("uji game ", game, " hari ", G.S.day, " level ", G.S.rank + 1, " tunai ", G.rp(G.S.cash), " tamat=", G.S.over)
	# semua jendela dibuka sekali
	_check_gait()
	jalanan.periksa()
	_check_kerja()
	for d in Jalanan.PEDAGANG:
		_lapak(d[2])
	G.fresh()
	active = true
	_refresh()
	for f: Callable in [_menu_misi, _menu_hp, _hadiah, _menu_toko, _menu_gudang, _menu_utama, _warung, _rumah, _masjid, _pos, _title]:
		f.call()
	G.S.up.anak = 3
	for f: Callable in [ui.phone.beranda, ui.phone.obrolan, ui.phone.bank, ui.phone.anak_buah, ui.phone.pilih_tagih, ui.phone.makan, ui.phone.kabar]:
		f.call()
	for i in 16:
		_door(i)
		ui.phone.ruang(i)
	print("UJI SELESAI")
	get_tree().quit()

func _environment() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#bfe8ff")
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.15
	env.tonemap_white = 4.0
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.06
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#cfe0f5")
	env.ambient_light_energy = 0.58
	var we = WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.light_color = Color("#ffe6bd")
	sun.light_energy = 1.25
	sun.rotation_degrees = Vector3(-52, 38, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 62.0
	sun.shadow_opacity = 0.82
	add_child(sun)

func _mat(key: String, color := Color.WHITE, tex := "", scale := 1.0) -> StandardMaterial3D:
	if not mats.has(key):
		var m = StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = 1.0
		m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		if tex != "":
			m.albedo_texture = load("res://tex/%s.png" % tex)
			m.uv1_triplanar = true
			m.uv1_world_triplanar = true
			m.uv1_scale = Vector3.ONE * scale
			m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			if ResourceLoader.exists("res://tex/%s_n.png" % tex):
				m.normal_enabled = true
				m.normal_texture = load("res://tex/%s_n.png" % tex)
				m.normal_scale = 1.0
		mats[key] = m
	return mats[key]

func _kilap(m: StandardMaterial3D, kasar: float) -> StandardMaterial3D:
	m.roughness = kasar
	m.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	return m

# semua benda diam dengan material sama digabung menjadi satu mesh (hemat perintah gambar)
func _add(mesh: Mesh, m: Material, at: Transform3D) -> void:
	if not tools.has(m):
		var st = SurfaceTool.new()
		tools[m] = st
	# mesh tanpa indeks harus diberi indeks dulu, kalau tidak hilang saat digabung dengan kotak
	if mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX] == null:
		var t = SurfaceTool.new()
		t.create_from(mesh, 0)
		t.index()
		mesh = t.commit()
	tools[m].append_from(mesh, 0, at)

func _flush() -> void:
	for m in tools:
		var node = MeshInstance3D.new()
		node.mesh = tools[m].commit()
		node.material_override = m
		add_child(node)
	tools.clear()

func _box(size: Vector3, pos: Vector3, m: Material, rot := Vector3.ZERO) -> void:
	var b = BoxMesh.new()
	b.size = size
	_add(b, m, Transform3D(Basis.from_euler(rot), pos))

func _cyl(top: float, bottom: float, h: float, pos: Vector3, m: Material, sides := 8, rot := Vector3.ZERO) -> void:
	var c = CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = sides
	c.rings = 1
	_add(c, m, Transform3D(Basis.from_euler(rot), pos))

func _plane(x0: float, z0: float, x1: float, z1: float, y: float, m: Material) -> void:
	var p = PlaneMesh.new()
	p.size = Vector2(x1 - x0, z1 - z0)
	_add(p, m, Transform3D(Basis(), Vector3((x0 + x1) / 2, y, (z0 + z1) / 2)))

func _on_grass(p: Vector2) -> bool:
	if p.x > 20.0 and p.x < 25.0 or p.y > 57.4 and p.y < 63.8:
		return false
	for row in ROWS:
		if p.y > row * U - 4.5 and p.y < row * U + 4.0 and p.x > -1 and p.x < 46:
			return false
	return true

func _ground() -> void:
	var grass = _mat("grass", Color("#eef2e2"), "grass", 0.24)
	var road = _mat("asphalt", Color.WHITE, "asphalt", 0.3)
	var walk = _mat("paving", Color.WHITE, "paving", 0.55)
	var sand = _mat("dirt", Color.WHITE, "dirt", 0.22)
	var white = _mat("white", Color("#f6efd6"))
	var curb = _mat("curb", Color("#b9b3a4"), "plaster", 0.9)
	_plane(-40, -40, 85, 103, 0.0, grass)
	_plane(21, -40, 24, 103, 0.018, road)
	for row in ROWS:
		var z: float = row * U
		_plane(-20, z, 65, z + 3, 0.022, road)
		for x in [[-1.0, 20.85], [24.15, 46.0]]:
			_plane(x[0], z - 4.6, x[1], z - 1.5, 0.012, sand)
			_plane(x[0], z - 1.5, x[1], z, 0.03, walk)
		for x in [[-20.0, 20.9], [24.1, 65.0]]:
			for sisi in [0.0, 3.0]:
				_box(Vector3(x[1] - x[0], 0.09, 0.18), Vector3((x[0] + x[1]) / 2, 0.045, z + sisi), curb)
		for i in 44:
			var dx: float = -19.0 + i * 1.9
			if dx < 20.2 or dx > 24.8:
				_box(Vector3(0.8, 0.01, 0.09), Vector3(dx, 0.032, z + 1.5), white)
	for i in 70:
		var dz: float = -30.0 + i * 1.9
		var simpang = false
		for row in ROWS:
			simpang = simpang or (dz > row * U - 0.6 and dz < row * U + 3.6)
		if not simpang:
			_box(Vector3(0.09, 0.01, 0.8), Vector3(22.5, 0.03, dz), white)
	var batas = [-20.0]
	for row in ROWS:
		batas.append(row * U)
		batas.append(row * U + 3.0)
	batas.append(90.0)
	for i in range(0, batas.size(), 2):
		for x in [20.92, 24.08]:
			_box(Vector3(0.16, 0.09, batas[i + 1] - batas[i]), Vector3(x, 0.045, (batas[i] + batas[i + 1]) / 2), curb)
	_kali()

# kali kecil dengan tanggul batu dan dua jembatan
func _kali() -> void:
	var batu = _mat("batu", Color.WHITE, "batu", 0.7)
	var beton = _mat("beton", Color("#e6e0cf"), "plaster", 0.5)
	var permukaan = _kilap(_mat("air_kali", Color("#c8d8d4"), "air", 0.28), 0.12)
	for x in [[-24.0, 10.2], [11.8, 20.85], [24.15, 70.0]]:
		_plane(x[0], 58.8, x[1], 62.4, 0.03, permukaan)
		for z in [58.65, 62.55]:
			_box(Vector3(x[1] - x[0], 0.34, 0.34), Vector3((x[0] + x[1]) / 2, 0.17, z), batu)
	air = [Rect2(-24, 58.6, 34.2, 4.0), Rect2(11.8, 58.6, 9.2, 4.0), Rect2(24, 58.6, 46, 4.0)]
	_plane(10.2, 58.2, 11.8, 63.0, 0.05, _mat("paving", Color.WHITE, "paving", 0.55))
	for x in [10.28, 11.72, 20.95, 24.05]:
		for i in 5:
			_box(Vector3(0.17, 0.72, 0.17), Vector3(x, 0.36, 58.4 + i * 1.1), beton)
		for y in [0.38, 0.66]:
			_box(Vector3(0.08, 0.08, 4.5), Vector3(x, y, 60.6), beton)
	for i in 70:
		var px = rng.randf_range(-12, 55)
		if px > 9.5 and px < 12.5 or px > 20.0 and px < 25.0:
			continue
		var z: float = 57.9 if i % 2 else 63.1
		_leaves(Vector3(px, 0.14, z), rng.randf_range(0.18, 0.34), "daun1", "#6cae3a")
		if i % 3 == 0:
			_bunga(px + 0.2, z)

func _bunga(x: float, z: float) -> void:
	var warna: Array = [["bmerah", "#ff5b52"], ["bkuning", "#ffd23c"], ["bpink", "#ff8fc0"]][rng.randi() % 3]
	for i in 4:
		var s = SphereMesh.new()
		s.radius = 0.07
		s.height = 0.11
		s.radial_segments = 6
		s.rings = 3
		_add(s, _mat(warna[0], Color(warna[1])), Transform3D(Basis(), Vector3(x + rng.randf_range(-0.25, 0.25), rng.randf_range(0.22, 0.36), z + rng.randf_range(-0.2, 0.2))))

# pohon peneduh (mirip pohon mangga): batang berkulit, dahan, dan tajuk kartu daun
func _pohon(x: float, z: float, s := 1.0) -> void:
	var kulit = _mat("kulit", Color("#c9b9a4"), "bark", 0.9)
	_cyl(0.11 * s, 0.2 * s, 1.9 * s, Vector3(x, 0.95 * s, z), kulit, 8)
	for i in 3:
		var a = TAU * i / 3.0 + x
		var miring = Vector3(sin(a) * 0.65, 0, -cos(a) * 0.65)
		_cyl(0.04 * s, 0.09 * s, 1.1 * s, Vector3(x + cos(a) * 0.3 * s, 2.0 * s, z + sin(a) * 0.3 * s), kulit, 5, miring)
	var jenis = int(absf(x * 7.0 + z * 3.0)) % 3
	var m = _daun("rimbun%d" % jenis, "rimbun", [Color(1.15, 1.2, 1.0), Color(0.92, 1.02, 0.85), Color(1.35, 1.28, 0.9)][jenis])
	_rumpun(Vector3(x, 2.65 * s, z), 0.95 * s, 22, 1.25 * s, m)
	_rumpun(Vector3(x - 0.55 * s, 2.25 * s, z + 0.2 * s), 0.5 * s, 9, 1.0 * s, m)
	_rumpun(Vector3(x + 0.6 * s, 2.35 * s, z - 0.15 * s), 0.5 * s, 9, 1.0 * s, m)

func _menara_air(x: float, z: float) -> void:
	var kayu = _mat("wood", Color("#b87a45"), "wood", 0.8)
	for dx in [-0.7, 0.7]:
		for dz in [-0.7, 0.7]:
			_box(Vector3(0.16, 3.4, 0.16), Vector3(x + dx, 1.7, z + dz), kayu)
	for y in [1.2, 3.4]:
		_box(Vector3(1.8, 0.14, 1.8), Vector3(x, y, z), kayu)
	var seng = _mat("tangki", Color("#aebfcc"), "zinc", 0.9)
	_cyl(0.8, 0.8, 1.2, Vector3(x, 4.07, z), seng, 14)
	_cyl(0.05, 0.9, 0.45, Vector3(x, 4.9, z), seng, 14)
	walls.append(Rect2(x - 0.8, z - 0.8, 1.6, 1.6))

func _gerobak_kayu(x: float, z: float) -> void:
	var kayu = _mat("wood", Color("#b87a45"), "wood", 0.8)
	var roda = _mat("roda", Color("#6b4426"))
	_box(Vector3(1.3, 0.12, 0.8), Vector3(x, 0.55, z), kayu)
	for dz in [-0.38, 0.38]:
		_box(Vector3(1.3, 0.3, 0.07), Vector3(x, 0.75, z + dz), kayu)
		_cyl(0.34, 0.34, 0.09, Vector3(x + 0.1, 0.36, z + dz * 1.25), roda, 12, Vector3(PI / 2, 0, 0))
		_box(Vector3(0.8, 0.07, 0.07), Vector3(x - 1.0, 0.55, z + dz * 0.8), kayu)

func _lampu_jalan(x: float, z: float) -> void:
	var tiang = _mat("tiang", Color("#8d969c"))
	_cyl(0.06, 0.09, 3.8, Vector3(x, 1.9, z), tiang, 6)
	_box(Vector3(0.9, 0.07, 0.07), Vector3(x - 0.4, 3.75, z), tiang)
	var bulb = _mat("bulb", Color("#ffdc8a"))
	_box(Vector3(0.34, 0.13, 0.22), Vector3(x - 0.85, 3.68, z), bulb)

# ---------- suasana kampung Indonesia ----------
func _text(text: String, pos: Vector3, size := 64, color := Color.WHITE, yaw := 0.0) -> void:
	var l = Label3D.new()
	l.text = text
	l.font_size = size
	l.outline_size = 14
	l.pixel_size = 0.006
	l.modulate = color
	l.position = pos
	l.rotation.y = yaw
	add_child(l)

func _banana(x: float, z: float) -> void:
	var m = _daun("pisang", "pisang", Color(1.1, 1.12, 1.0))
	for b in 2:
		var bx = x + b * 0.34
		var t = 1.35 - b * 0.4
		_cyl(0.05, 0.1, t, Vector3(bx, t / 2, z - b * 0.15), _mat("btrunk", Color("#8c9a52"), "bark", 1.4), 7)
		for i in 6 - b:
			var a = TAU * i / (6.0 - b) + rng.randf()
			_lengkung(Vector3(bx, t - 0.08, z - b * 0.15), Vector3(cos(a), 0, sin(a)), rng.randf_range(0.95, 1.25) - b * 0.25, 0.62 - b * 0.14, rng.randf_range(1.2, 1.7), 1.0, m)

func _pole(x: float, z: float) -> void:
	var m = _mat("pole", Color("#8b8680"))
	_cyl(0.07, 0.1, 5.2, Vector3(x, 2.6, z), m, 6)
	_box(Vector3(0.9, 0.06, 0.06), Vector3(x, 4.95, z), m)
	_box(Vector3(0.18, 0.24, 0.14), Vector3(x, 4.2, z + 0.1), _mat("meter", Color("#d9d4c4")))
	for s in [-0.38, 0.38]:
		_box(Vector3(0.012, 0.012, 15.0), Vector3(x + s, 4.9, z - 7.5), _mat("wire", Color("#1d1d1d")))

# umbul-umbul merah putih melintang di atas gang
func _bunting(z: float, x0: float, x1: float) -> void:
	var red = _mat("merah", Color("#d9202a"))
	var white = _mat("putih", Color("#fbf8ee"))
	var n = int((x1 - x0) / 0.55)
	for i in n:
		var x = x0 + i * 0.55
		var sag = 3.6 - sin(float(i) / n * PI) * 0.45
		var st = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for v in [Vector3(-0.18, 0, 0), Vector3(0.18, 0, 0), Vector3(0, -0.34, 0), Vector3(0.18, 0, 0), Vector3(-0.18, 0, 0), Vector3(0, -0.34, 0)]:
			st.set_normal(Vector3(0, 0, 1))
			st.set_uv(Vector2.ZERO)
			st.add_vertex(v)
		_add(st.commit(), red if i % 2 == 0 else white, Transform3D(Basis(), Vector3(x, sag, z)))

func _flag(x: float, z: float) -> void:
	_cyl(0.035, 0.045, 3.6, Vector3(x, 1.8, z), _mat("pole", Color("#8b8680")), 5)
	_box(Vector3(0.9, 0.3, 0.03), Vector3(x + 0.47, 3.4, z), _mat("merah", Color("#d9202a")))
	_box(Vector3(0.9, 0.3, 0.03), Vector3(x + 0.47, 3.1, z), _mat("putih", Color("#fbf8ee")))

func _gapura(z: float, text: String) -> void:
	var red = _mat("gred", Color("#b3261e"))
	var white = _mat("putih", Color("#fbf8ee"))
	for x in [20.6, 24.4]:
		_box(Vector3(0.8, 0.6, 0.8), Vector3(x, 0.3, z), _mat("base", Color("#8a8278")))
		_box(Vector3(0.55, 3.2, 0.55), Vector3(x, 2.0, z), _mat("brick", Color.WHITE, "brick", 0.6))
		for i in 3:
			_box(Vector3(0.95 - i * 0.22, 0.2, 0.95 - i * 0.22), Vector3(x, 3.7 + i * 0.2, z), red if i % 2 == 0 else white)
	_box(Vector3(4.6, 0.75, 0.18), Vector3(22.5, 3.25, z), red)
	_text(text, Vector3(22.5, 3.25, z + 0.11), 58, Color("#ffe27a"))

func _village() -> void:
	_gapura(51.0, "GANG MAWAR")
	_gapura(6.0, "RT 05 / RW 02")
	# rumahmu
	_house(45.0, 13 * U - 0.8, 0)
	_text("Rumahku", Vector3(45.0, 1.95, 13 * U - 0.7), 40, Color("#ffe9b0"))
	# warung Bu Marni: rumah kecil bergenteng dengan etalase kayu dan papan nama kuning
	var wood = _mat("wood", Color("#b87a45"), "wood", 0.8)
	var tua = _mat("lis", Color("#7a4a28"), "wood", 1.4)
	var dinding = _mat("wall#f7f3e8", Color("#f7f3e8"), "plaster", 0.4)
	var genteng = _mat("roof0", Color.WHITE, "roof", 1.0)
	_box(Vector3(3.2, 2.35, 1.6), Vector3(18.0, 1.18, 51.15), dinding)
	_box(Vector3(3.3, 0.4, 1.7), Vector3(18.0, 0.2, 51.15), _mat("batu", Color.WHITE, "batu", 0.7))
	_roof(18.0, 51.15, 3.9, 2.8, 2.35, 1.05, genteng, dinding)
	_box(Vector3(2.7, 1.25, 0.06), Vector3(18.0, 1.45, 51.97), _mat("gelap", Color("#3a2618")))
	_box(Vector3(2.9, 0.85, 0.55), Vector3(18.0, 0.46, 52.25), wood)
	_box(Vector3(3.05, 0.1, 0.72), Vector3(18.0, 0.93, 52.27), tua)
	for y in [1.35, 1.75]:
		_box(Vector3(2.6, 0.05, 0.2), Vector3(18.0, y, 52.06), wood)
	for i in 27:
		var warna = ["#e8a21e", "#d9302a", "#3f9e46", "#2f6fb5", "#f1e6c8"][i % 5]
		var y: float = [1.08, 1.5, 1.9][i / 9]
		_cyl(0.085, 0.085, 0.22, Vector3(16.86 + (i % 9) * 0.285, y, 52.4 if i < 9 else 52.08), _mat("jar" + warna, Color(warna)), 8)
	for x in [16.35, 19.65]:
		_box(Vector3(0.13, 2.25, 0.13), Vector3(x, 1.12, 52.85), tua)
	_box(Vector3(3.6, 0.08, 1.15), Vector3(18.0, 2.24, 52.45), _mat("awning", Color.WHITE, "zinc", 1.1), Vector3(0.24, 0, 0))
	_box(Vector3(2.5, 0.68, 0.1), Vector3(18.0, 2.5, 53.02), _mat("lis", Color.WHITE))
	_box(Vector3(2.34, 0.54, 0.1), Vector3(18.0, 2.5, 53.05), _mat("papan", Color("#ffe27a")))
	_text("WARUNG", Vector3(18.0, 2.57, 53.11), 58, Color("#c0261c"))
	_text("BU MARNI", Vector3(18.0, 2.31, 53.11), 30, Color("#5a2e14"))
	_box(Vector3(1.3, 0.1, 0.4), Vector3(15.7, 0.46, 53.2), wood)
	for x in [15.2, 16.2]:
		_box(Vector3(0.09, 0.42, 0.34), Vector3(x, 0.22, 53.2), tua)
	walls.append(Rect2(16.2, 50.4, 3.6, 2.5))
	# pos ronda dan kentongan
	for x in [31.8, 34.0]:
		for z in [50.6, 52.2]:
			_box(Vector3(0.14, 2.3, 0.14), Vector3(x, 1.15, z), wood)
	_box(Vector3(2.4, 0.16, 1.8), Vector3(32.9, 0.6, 51.4), wood)
	var roof = _mat("roof", Color.WHITE, "roof", 1.0)
	_roof(32.9, 51.4, 2.9, 2.5, 2.3, 0.8, roof, wood)
	_cyl(0.16, 0.16, 0.8, Vector3(34.4, 1.35, 52.4), _mat("bambu", Color("#a9822f")), 8)
	_box(Vector3(0.05, 0.45, 0.06), Vector3(34.4, 1.35, 52.56), _mat("wire", Color("#1d1d1d")))
	_text("POS RONDA", Vector3(32.9, 2.2, 52.7), 40, Color("#fff3b0"))
	walls.append(Rect2(31.7, 50.5, 2.9, 2.0))
	# masjid
	var cream = _mat("mcream", Color("#f4efdc"), "plaster", 0.4)
	var green = _mat("mgreen", Color("#1f8a5b"))
	_box(Vector3(6.0, 3.0, 4.6), Vector3(44.0, 1.5, 50.2), cream)
	_box(Vector3(6.4, 0.25, 5.0), Vector3(44.0, 3.1, 50.2), green)
	var dome = SphereMesh.new()
	dome.radius = 1.6
	dome.height = 3.2
	dome.radial_segments = 20
	dome.rings = 10
	_add(dome, green, Transform3D(Basis(), Vector3(44.0, 3.35, 50.2)))
	_cyl(0.03, 0.05, 0.9, Vector3(44.0, 5.3, 50.2), _mat("emas", Color("#e6b84a")), 6)
	_cyl(0.45, 0.55, 5.6, Vector3(47.6, 2.8, 51.8), cream, 8)
	_cyl(0.02, 0.62, 1.1, Vector3(47.6, 6.15, 51.8), green, 8)
	for i in 5:
		_box(Vector3(0.75, 1.7, 0.08), Vector3(41.8 + i * 1.1, 0.95, 52.52), _mat("mdoor", Color("#176846")))
	_text("Masjid Al-Ikhlas", Vector3(44.0, 2.5, 52.56), 50, Color("#14603f"))
	walls.append(Rect2(41.0, 47.9, 7.0, 4.8))
	# pepohonan, menara air, gerobak, dan lampu jalan
	for row in ROWS:
		for i in 11:
			var px: float = -5.0 + i * 5.7 + rng.randf_range(-1.2, 1.2)
			if px > 18.5 and px < 27.0 or row == 8 and px > 30.0 and px < 39.5 or row == 13 and px > 3.5 and px < 12.5:
				continue
			_pohon(px, row * U - 7.6 + rng.randf_range(-0.6, 0.6), rng.randf_range(0.85, 1.15))
		_lampu_jalan(24.55, row * U - 0.35)
	for i in 34:
		var sisi: float = -1.0 if i % 2 == 0 else 1.0
		var z: float = -6.0 + (i / 2) * 4.5
		if z < 56.0 or z > 64.0:
			_pohon((-5.5 if sisi < 0 else 50.0) + sisi * rng.randf_range(0.0, 7.0), z, rng.randf_range(0.9, 1.35))
	_menara_air(49.5, 45.5)
	_gerobak_kayu(8.5, 33.0)
	_gerobak_kayu(38.0, 48.0)
	var urut = 1
	for row in ROWS:
		for x in ([9.0, -3.5, -10.0, 53.0] if row >= 13 else [9.0, 18.0, 33.0, -3.5, -10.0, 45.0, 53.0]):
			_house(x, row * U - 0.8, urut)
			urut += 1
		for i in 9:
			var px: float = -6.0 + i * 6.4 + rng.randf_range(-1.0, 1.0)
			if px > 19.0 and px < 26.0:
				continue
			if row == 18 or row == 8 and px > 3.0 and px < 13.0 or row == 3 and px > 29.0 and px < 40.0:
				continue
			if i % 2 == 0:
				_banana(px, row * U + 5.5 + rng.randf_range(-0.5, 1.0))
			else:
				_palm(px, row * U + 6.0 + rng.randf_range(-0.5, 1.0))
	for i in 9:
		_house(-6.0 + i * 7.2 if i < 4 else 3.0 + i * 6.4, 67.0, i + 2)
	# lapak bernama
	for r in ROWS.size():
		_text(["BAKSO CAK MAN", "ES CENDOL DAWET", "SATE MADURA", "ANGKRINGAN"][r], Vector3(25.8, 1.82, ROWS[r] * U + 0.5), 30, Color("#fff3b0"))
		spots.append({"pos": Vector3(25.8, 0, ROWS[r] * U + 1.15), "kind": "lapak", "menu": ["bakso", "cendol", "sate", "kopi"][r], "label": ["Beli bakso", "Beli cendol", "Beli sate", "Ngopi di angkringan"][r]})
	spots.append({"pos": Vector3(18.0, 0, 54.3), "kind": "warung", "label": "Warung Bu Marni"})
	spots.append({"pos": Vector3(44.5, 0, 39.8), "kind": "rumah", "label": "Masuk rumah"})
	spots.append({"pos": Vector3(44.0, 0, 53.9), "kind": "masjid", "label": "Masjid (sedekah)"})
	spots.append({"pos": Vector3(32.9, 0, 53.7), "kind": "pos", "label": "Pos ronda"})
	_flag(15.2, 53.6)
	_flag(30.6, 53.6)
	# jemuran dan pot di halaman
	for row in ROWS:
		for x in [2.6, 32.4]:
			var z: float = row * U - 6.0
			for s in [0.0, 2.4]:
				_box(Vector3(0.07, 1.5, 0.07), Vector3(x + s, 0.75, z), wood)
			_box(Vector3(2.4, 0.02, 0.02), Vector3(x + 1.2, 1.48, z), _mat("wire", Color("#1d1d1d")))
			for i in 4:
				_box(Vector3(0.42, rng.randf_range(0.45, 0.7), 0.03), Vector3(x + 0.35 + i * 0.55, 1.15, z), _mat("kain%d" % i, Color(["#d9202a", "#2f6fb5", "#f1c84b", "#eeeeee"][i])))
		for i in 12:
			var px: float = 2.2 + i * 3.6
			if px > 19.0 and px < 25.0:
				continue
			_cyl(0.16, 0.11, 0.26, Vector3(px, 0.13, row * U - 1.35), _mat("pot", Color("#b85a32")), 8)
			_leaves(Vector3(px, 0.4, row * U - 1.35), 0.2, "daun2", "#8cca46")
	# sawah di tepi kampung
	var water = _mat("sawahair", Color("#7fb0a4"))
	var padi = _daun("padi", "kelapa", Color(1.9, 1.75, 0.85))
	for side in [[-16.0, -3.0], [48.0, 61.0]]:
		for k in 6:
			var z0 = -2.0 + k * 11.0
			_plane(side[0], z0, side[1], z0 + 10.2, 0.015, water)
			for i in 14:
				for j in 9:
					if absf(z0 + 0.7 + j * 1.1 - 60.6) < 2.4:
						continue
					_padi(Vector3(side[0] + 0.6 + i * 0.9 + rng.randf_range(-0.12, 0.12), 0.0, z0 + 0.7 + j * 1.1), padi)

func _padi(p: Vector3, m: Material) -> void:
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 3:
		var a = PI * k / 3.0 + p.x
		var s = Vector3(cos(a), 0, sin(a)) * 0.2
		var t = rng.randf_range(0.4, 0.55)
		var q = [p - s + Vector3.UP * t, p + s + Vector3.UP * t, p + s, p - s]
		var uv = [Vector2(0, 0.1), Vector2(1, 0.1), Vector2(1, 0.9), Vector2(0, 0.9)]
		for i in [0, 1, 2, 0, 2, 3]:
			_titik(st, q[i], Vector3.UP, uv[i])
	st.index()
	_add(st.commit(), m, Transform3D())

# ayam dan kucing berkeliaran
func _animals() -> void:
	for i in 14:
		var cat = i >= 10
		var a = Node3D.new()
		var body_color = Color(["#f2efe6", "#a5541f", "#2b2522", "#d9913f"][i % 4])
		var mk = func(size: Vector3, pos: Vector3, color: Color):
			var mi = MeshInstance3D.new()
			var b = SphereMesh.new()
			b.radius = 0.5
			b.height = 1.0
			b.radial_segments = 8
			b.rings = 4
			mi.mesh = b
			mi.scale = size
			mi.position = pos
			mi.material_override = _mat("hewan" + color.to_html(), color)
			a.add_child(mi)
		if cat:
			mk.call(Vector3(0.22, 0.22, 0.46), Vector3(0, 0.22, 0), body_color)
			mk.call(Vector3(0.2, 0.19, 0.19), Vector3(0, 0.36, 0.24), body_color)
			mk.call(Vector3(0.05, 0.3, 0.05), Vector3(0, 0.36, -0.26), body_color)
		else:
			mk.call(Vector3(0.22, 0.24, 0.34), Vector3(0, 0.26, 0), body_color)
			mk.call(Vector3(0.12, 0.13, 0.12), Vector3(0, 0.44, 0.17), body_color)
			mk.call(Vector3(0.04, 0.09, 0.1), Vector3(0, 0.53, 0.17), Color("#d9202a"))
			mk.call(Vector3(0.05, 0.05, 0.1), Vector3(0, 0.43, 0.26), Color("#e6b84a"))
			mk.call(Vector3(0.1, 0.24, 0.14), Vector3(0, 0.38, -0.19), body_color.darkened(0.35))
		add_child(a)
		var row: int = ROWS[i % 4]
		a.position = Vector3(rng.randf_range(2, 43), 0, row * U - 1.1)
		animals.append({"node": a, "home": a.position, "goal": a.position, "wait": rng.randf() * 3.0, "cat": cat})

func _sounds() -> void:
	for n in ["gamelan", "kentongan", "ketuk", "uang", "gong", "tingbakso", "klik", "ayam", "hujan", "petir", "motor", "klakson", "tok", "ting"]:
		var p = AudioStreamPlayer.new()
		var st: AudioStreamWAV = load("res://snd/%s.wav" % n)
		if n in ["gamelan", "hujan", "motor"]:
			st.loop_mode = AudioStreamWAV.LOOP_FORWARD
			st.loop_end = int(st.get_length() * st.mix_rate)
		p.stream = st
		p.volume_db = -12.0 if n == "gamelan" else -5.0
		add_child(p)
		sounds[n] = p
	sounds.gamelan.play()

func _play(n: String) -> void:
	if not muted:
		sounds[n].play()

func _rain() -> void:
	rain = CPUParticles3D.new()
	var q = BoxMesh.new()
	q.size = Vector3(0.012, 0.4, 0.012)
	var m = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.82, 0.9, 1.0, 0.45)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	q.material = m
	rain.mesh = q
	rain.amount = 350
	rain.lifetime = 0.8
	rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain.emission_box_extents = Vector3(14, 0.5, 14)
	rain.direction = Vector3(0.05, -1, 0)
	rain.spread = 2.0
	rain.gravity = Vector3.ZERO
	rain.initial_velocity_min = 13.0
	rain.initial_velocity_max = 16.0
	rain.emitting = false
	add_child(rain)

func _roof(cx: float, cz: float, w: float, d: float, base: float, rise: float, m: Material, wall: Material) -> void:
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [-1.0, 1.0]:
		var e: float = side * d / 2.0
		var a = Vector3(-w / 2, 0, e)
		var b = Vector3(w / 2, 0, e)
		var c = Vector3(w / 2, rise, 0)
		var f = Vector3(-w / 2, rise, 0)
		var n = Vector3(0, d / 2.0, side * rise).normalized()
		var quad = [a, c, b, a, f, c] if side > 0 else [a, b, c, a, c, f]
		for v in quad:
			st.set_normal(n)
			st.set_uv(Vector2(v.x * 0.55, (rise - v.y) * 1.1))
			st.add_vertex(v)
	st.generate_tangents()
	var mesh = st.commit()
	_add(mesh, m, Transform3D(Basis(), Vector3(cx, base, cz)))
	for side in [-1.0, 1.0]:
		var g = SurfaceTool.new()
		g.begin(Mesh.PRIMITIVE_TRIANGLES)
		var x: float = side * (w / 2.0 - 0.22)
		var tri = [Vector3(x, 0, -d / 2 + 0.3), Vector3(x, rise - 0.12, 0), Vector3(x, 0, d / 2 - 0.3)]
		if side > 0:
			tri.reverse()
		for v in tri:
			g.set_normal(Vector3(side, 0, 0))
			g.set_uv(Vector2(v.z, -v.y) * 0.4)
			g.add_vertex(v)
		g.generate_tangents()
		_add(g.commit(), wall, Transform3D(Basis(), Vector3(cx, base, cz)))
	# bubungan
	var bubung = _mat("ridge", Color("#a83c20"))
	_cyl(0.11, 0.11, w + 0.08, Vector3(cx, base + rise + 0.03, cz), bubung, 8, Vector3(0, 0, PI / 2))
	for i in int(w / 0.42):
		_cyl(0.14, 0.14, 0.09, Vector3(cx - w / 2 + 0.2 + i * 0.42, base + rise + 0.03, cz), bubung, 8, Vector3(0, 0, PI / 2))
	var lis = _mat("lis", Color("#7a4a28"), "wood", 1.4)
	for side in [-1.0, 1.0]:
		_box(Vector3(w + 0.04, 0.1, 0.1), Vector3(cx, base - 0.02, cz + side * d / 2.0), lis)
		for ujung in [-1.0, 1.0]:
			var panjang = Vector2(d / 2.0, rise).length()
			_box(Vector3(0.09, 0.13, panjang), Vector3(cx + ujung * w / 2.0, base + rise / 2.0, cz + side * d / 4.0), lis, Vector3(side * atan2(rise, d / 2.0), 0, 0))

func _house(cx: float, front: float, n: int) -> void:
	var colors = ["#f3e7c6", "#f2efe6", "#bfe0cc", "#f2cfae", "#c4dcea", "#efe3a6", "#e9eee2"]
	var key: String = colors[n % colors.size()]
	var wall = _mat("wall" + key, Color(key), "plaster", 0.4)
	var wood = _mat("wood", Color("#b87a45"), "wood", 0.8)
	var tua = _mat("lis", Color("#7a4a28"), "wood", 1.4)
	var batu = _mat("batu", Color.WHITE, "batu", 0.7)
	var roof = _mat("roof" + str(n % 2), Color("#ffffff") if n % 2 == 0 else Color("#cdb7ae"), "roof", 1.0)
	roof.uv1_triplanar = false
	roof.uv1_world_triplanar = false
	roof.cull_mode = BaseMaterial3D.CULL_DISABLED
	var h = 2.3 + (n % 3) * 0.22
	var cz = front - 1.6
	_box(Vector3(2.8, h, 3.0), Vector3(cx, h / 2, cz), wall)
	_box(Vector3(2.9, 0.44, 3.1), Vector3(cx, 0.22, cz), _mat("brick", Color.WHITE, "brick", 0.6) if n % 3 == 1 else batu)
	for dx in [-1.4, 1.4]:
		for dz in [-1.5, 1.5]:
			_box(Vector3(0.14, h, 0.14), Vector3(cx + dx, h / 2, cz + dz), tua)
	_roof(cx, cz, 3.5, 4.2, h, 1.25, roof, wall)
	# bingkai segitiga atap samping
	for dx in [-1.53, 1.53]:
		_box(Vector3(0.07, 0.1, 3.1), Vector3(cx + dx, h + 0.04, cz), tua)
		_box(Vector3(0.07, 0.95, 0.1), Vector3(cx + dx, h + 0.52, cz), tua)
		_box(Vector3(0.09, 0.42, 0.5), Vector3(cx + dx, h + 0.42, cz + 0.55), _kilap(_mat("glass", Color("#2f4652")), 0.08))
	var f = front - 0.06
	_box(Vector3(1.0, 1.95, 0.08), Vector3(cx - 0.55, 0.98, f - 0.02), tua)
	_box(Vector3(0.82, 1.8, 0.1), Vector3(cx - 0.55, 0.9, f), wood)
	for y in [0.5, 1.3]:
		_box(Vector3(0.56, 0.5, 0.03), Vector3(cx - 0.55, y, f + 0.06), tua)
	_box(Vector3(0.07, 0.07, 0.05), Vector3(cx - 0.25, 0.95, f + 0.08), _mat("emas", Color("#e6b84a")))
	# jendela berdaun kayu
	_box(Vector3(0.94, 0.94, 0.08), Vector3(cx + 0.62, 1.35, f - 0.01), tua)
	_box(Vector3(0.76, 0.76, 0.1), Vector3(cx + 0.62, 1.35, f), _kilap(_mat("glass", Color("#2f4652")), 0.08))
	_box(Vector3(0.05, 0.76, 0.12), Vector3(cx + 0.62, 1.35, f), tua)
	_box(Vector3(0.76, 0.05, 0.12), Vector3(cx + 0.62, 1.35, f), tua)
	for dx in [-0.6, 0.6]:
		_box(Vector3(0.22, 0.92, 0.06), Vector3(cx + 0.62 + dx, 1.35, f + 0.04), _mat("daunjendela", Color("#a8642f"), "wood", 1.6))
	# teras beratap, tiang, dan bangku
	_box(Vector3(2.9, 0.14, 0.85), Vector3(cx, 0.07, front + 0.22), _mat("tile", Color.WHITE, "tile", 0.8))
	var teras: StandardMaterial3D
	if n % 3 == 0:
		teras = _mat("awning", Color.WHITE, "zinc", 1.1)
	else:
		teras = _mat("rooftri", Color.WHITE, "roof", 0.9)
	_box(Vector3(3.15, 0.09, 1.1), Vector3(cx, 2.08, front + 0.3), teras, Vector3(0.3, 0, 0))
	for s in [-1.36, 1.36]:
		_box(Vector3(0.11, 1.95, 0.11), Vector3(cx + s, 0.98, front + 0.6), tua)
	_box(Vector3(0.9, 0.07, 0.28), Vector3(cx + 0.65, 0.48, front + 0.14), wood)
	_box(Vector3(0.9, 0.26, 0.05), Vector3(cx + 0.65, 0.72, front + 0.02), wood)
	for s in [0.27, 1.03]:
		_box(Vector3(0.07, 0.34, 0.24), Vector3(cx + s, 0.3, front + 0.14), tua)
	# pagar tembok putih dengan bilah kayu
	var fz = front + 0.68
	var putih = _mat("post", Color("#eae4d4"), "plaster", 0.9)
	for s in [-1.62, 0.08, 1.62]:
		_box(Vector3(0.19, 0.72, 0.19), Vector3(cx + s, 0.36, fz), putih)
		_box(Vector3(0.26, 0.08, 0.26), Vector3(cx + s, 0.76, fz), _mat("topi", Color("#cfc8b8")))
	for x0 in [0.22]:
		for y in [0.24, 0.52]:
			_box(Vector3(1.3, 0.06, 0.04), Vector3(cx + x0 + 0.65, y, fz), wood)
		for i in 7:
			_box(Vector3(0.09, 0.56, 0.05), Vector3(cx + x0 + 0.08 + i * 0.19, 0.34, fz), wood)
	for s in [-1.62, 1.62]:
		for y in [0.24, 0.52]:
			_box(Vector3(0.04, 0.06, 1.5), Vector3(cx + s, y, fz - 0.8), wood)
		_box(Vector3(0.17, 0.66, 0.17), Vector3(cx + s, 0.33, fz - 1.6), putih)
	_cyl(0.17, 0.12, 0.28, Vector3(cx + 0.15, 0.28, front + 0.28), _mat("pot", Color("#c4622f")), 8)
	_leaves(Vector3(cx + 0.15, 0.56, front + 0.28), 0.22, "daun2", "#8cca46")
	# meteran listrik, kabel, nomor rumah
	_box(Vector3(0.2, 0.26, 0.08), Vector3(cx + 1.2, 1.55, f + 0.01), _mat("meter", Color("#d9d4c4")))
	_box(Vector3(0.02, h - 1.6, 0.02), Vector3(cx + 1.2, 1.68 + (h - 1.6) / 2, f + 0.01), _mat("wire", Color("#1d1d1d")))
	_box(Vector3(0.22, 0.13, 0.03), Vector3(cx - 0.55, 1.98, f + 0.06), _mat("nomor", Color("#1f5f9e")))
	# gentong air dan sandal di teras
	if n % 2 == 0:
		_cyl(0.2, 0.24, 0.5, Vector3(cx - 1.25, 0.39, front + 0.34), _mat("gentong", Color("#8a4a30"), "plaster", 1.4), 10)
		_cyl(0.22, 0.22, 0.05, Vector3(cx - 1.25, 0.66, front + 0.34), _mat("lis", Color("#7a4a28"), "wood", 1.4), 10)
	for i in 2:
		_box(Vector3(0.1, 0.03, 0.22), Vector3(cx - 0.72 + i * 0.16, 0.16, front + 0.42), _mat("sandal%d" % (n % 2), Color("#2f6fb5") if n % 2 == 0 else Color("#3aa05a")))
	# antena TV di atas atap
	if n % 3 != 2:
		var besi = _mat("tiang", Color("#8d969c"))
		var ax = cx + (0.9 if n % 2 == 0 else -0.9)
		_cyl(0.015, 0.02, 1.0, Vector3(ax, h + 1.7, cz - 0.3), besi, 4)
		for i in 3:
			_box(Vector3(0.5 - i * 0.1, 0.02, 0.02), Vector3(ax, h + 1.85 + i * 0.16, cz - 0.3), besi)
	var bulb = _mat("bulb", Color("#ffdc8a"))
	bulb.emission_enabled = true
	bulb.emission = Color("#ffb648")
	_box(Vector3(0.13, 0.13, 0.13), Vector3(cx - 1.15, 1.75, front + 0.05), bulb)
	walls.append(Rect2(cx - 1.55, cz - 1.55, 3.1, 3.1))

const DAUN_SHADER := """
shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform sampler2D gambar : source_color, filter_linear_mipmap_anisotropic;
uniform vec3 warna : source_color = vec3(1.0);
void vertex() {
	// daun bergoyang pelan ditiup angin
	float t = TIME * 1.6 + VERTEX.x * 0.7 + VERTEX.z * 0.9;
	VERTEX.xz += vec2(sin(t), cos(t * 0.8)) * 0.025 * clamp(VERTEX.y - 0.3, 0.0, 1.0);
}
void fragment() {
	vec4 c = texture(gambar, UV);
	ALBEDO = c.rgb * warna;
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	ROUGHNESS = 1.0;
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	BACKLIGHT = ALBEDO * 0.35;
}
"""
var shader_daun: Shader

func _daun(key: String, tex: String, warna := Color.WHITE) -> ShaderMaterial:
	if not mats.has(key):
		if shader_daun == null:
			shader_daun = Shader.new()
			shader_daun.code = DAUN_SHADER
		var m = ShaderMaterial.new()
		m.shader = shader_daun
		m.set_shader_parameter("gambar", load("res://tex/%s.png" % tex))
		m.set_shader_parameter("warna", warna)
		mats[key] = m
	return mats[key]

func _titik(st: SurfaceTool, v: Vector3, n: Vector3, uv: Vector2) -> void:
	st.set_normal(n)
	st.set_uv(uv)
	st.add_vertex(v)

# gumpalan kartu daun: jauh lebih mirip daun asli daripada bola, dan lebih hemat segitiga
func _rumpun(p: Vector3, r: float, n: int, ukuran: float, m: Material) -> void:
	_add(_rumpun_mesh(p, r, n, ukuran), m, Transform3D())

func _rumpun_mesh(p: Vector3, r: float, n: int, ukuran: float) -> ArrayMesh:
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in n:
		var y = 1.0 - 2.0 * (i + 0.5) / n
		var a = i * 2.39996 + rng.randf()
		var arah = Vector3(cos(a) * sqrt(1.0 - y * y), y * 0.75, sin(a) * sqrt(1.0 - y * y))
		var c = p + arah * r * rng.randf_range(0.55, 1.0)
		var muka = (arah * 0.6 + Vector3(0, 0.75, 0.35) + Vector3(rng.randf() - 0.5, 0, rng.randf() - 0.5)).normalized()
		var kanan = muka.cross(Vector3.UP).normalized()
		if kanan.length() < 0.1:
			kanan = Vector3.RIGHT
		kanan = kanan.rotated(muka, rng.randf() * TAU)
		var atas = kanan.cross(muka)
		var h = ukuran * rng.randf_range(0.8, 1.15) * 0.5
		var nn = (arah + Vector3.UP * 0.9).normalized()
		var q = [c - kanan * h + atas * h, c + kanan * h + atas * h, c + kanan * h - atas * h, c - kanan * h - atas * h]
		var uv = [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
		for k in [0, 1, 2, 0, 2, 3]:
			_titik(st, q[k], nn, uv[k])
	st.index()
	return st.commit()

# pelepah/daun panjang yang melengkung turun
func _lengkung(asal: Vector3, arah: Vector3, panjang: float, lebar: float, naik: float, jatuh: float, m: Material) -> void:
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sisi = arah.cross(Vector3.UP).normalized() * lebar * 0.5
	var ruas = 6
	var titik = []
	for i in ruas + 1:
		var t = float(i) / ruas
		titik.append(asal + arah * panjang * t + Vector3.UP * (naik * t - jatuh * t * t))
	for i in ruas:
		var v0 = 1.0 - float(i) / ruas
		var v1 = 1.0 - float(i + 1) / ruas
		var nn = (titik[i + 1] - titik[i]).cross(sisi).normalized()
		if nn.y < 0:
			nn = -nn
		# tepi daun sedikit terlipat ke atas
		var lipat = Vector3.UP * lebar * 0.14
		for s in [-1.0, 1.0]:
			var u = 0.5 + s * 0.5
			var a = titik[i]
			var b = titik[i + 1]
			var c = titik[i + 1] + sisi * s + lipat
			var d = titik[i] + sisi * s + lipat
			for e in [[a, Vector2(0.5, v0)], [b, Vector2(0.5, v1)], [c, Vector2(u, v1)], [a, Vector2(0.5, v0)], [c, Vector2(u, v1)], [d, Vector2(u, v0)]]:
				_titik(st, e[0], nn, e[1])
	st.index()
	_add(st.commit(), m, Transform3D())

func _leaves(p: Vector3, r: float, key: String, color: String) -> void:
	var tua = key == "daun1" or key == "daun0"
	_rumpun(p, r * 0.75, 9, r * 1.55, _daun("semak_tua" if tua else "semak", "semak", Color(0.82, 0.88, 0.8) if tua else Color(1.15, 1.18, 1.0)))

func _bush(x: float, z: float) -> void:
	_leaves(Vector3(x, 0.2, z), rng.randf_range(0.3, 0.55), "daun1", "#67b13c")
	if rng.randf() < 0.3:
		_bunga(x + 0.35, z)

func _palm(x: float, z: float) -> void:
	var kulit = _mat("kelapa_batang", Color("#d6cbbd"), "bark", 1.6)
	var tinggi = rng.randf_range(3.0, 3.8)
	var condong = rng.randf_range(-0.35, 0.35)
	var puncak = Vector3(x, 0, z)
	for i in 6:
		var t = (i + 0.5) / 6.0
		puncak = Vector3(x + condong * t * t, tinggi * t, z)
		_cyl(0.085 - i * 0.006, 0.12 - i * 0.008, tinggi / 6.0 + 0.02, puncak, kulit, 7, Vector3(0, 0, -condong * t * 0.5))
	puncak = Vector3(x + condong, tinggi, z)
	var m = _daun("kelapa", "kelapa", Color(1.15, 1.18, 1.0))
	for i in 10:
		var a = TAU * i / 10.0 + rng.randf() * 0.5
		_lengkung(puncak, Vector3(cos(a), 0, sin(a)), rng.randf_range(1.5, 2.0), 0.75, rng.randf_range(0.6, 1.5), 1.5, m)
	var buah = _mat("degan", Color("#8a9a2e"))
	for i in 3:
		var k = SphereMesh.new()
		k.radius = 0.13
		k.height = 0.3
		k.radial_segments = 7
		k.rings = 4
		_add(k, buah, Transform3D(Basis(), puncak + Vector3(cos(i * 2.1) * 0.16, -0.16, sin(i * 2.1) * 0.16)))

func _stall(x: float, z: float, n: int) -> void:
	var paint = _mat("cart", Color("#e8641e"))
	var dark = _mat("wheel", Color("#26211d"))
	_box(Vector3(1.2, 0.55, 0.65), Vector3(x, 0.75, z), paint)
	_box(Vector3(1.1, 0.5, 0.55), Vector3(x, 1.28, z), _mat("glass2", Color("#cfe9ee")))
	_box(Vector3(1.35, 0.1, 0.8), Vector3(x, 1.85, z), paint)
	for s in [-0.58, 0.58]:
		_box(Vector3(0.05, 0.8, 0.05), Vector3(x + s, 1.45, z + 0.3), dark)
		_cyl(0.3, 0.3, 0.09, Vector3(x + s * 0.8, 0.3, z + 0.36), dark, 12, Vector3(PI / 2, 0, 0))
	var umb = _mat("umb%d" % (n % 2), Color("#d8262c" if n % 2 == 0 else "#17877f"))
	_cyl(0.03, 0.9, 0.42, Vector3(x - 1.2, 2.15, z), umb, 10)
	_cyl(0.03, 0.03, 2.0, Vector3(x - 1.2, 1.0, z), dark, 5)
	walls.append(Rect2(x - 0.75, z - 0.45, 1.5, 0.9))

func _person(i: int) -> Node3D:
	var name_: String = PEOPLE[i]
	var holder = Node3D.new()
	add_child(holder)
	var model: Node3D = load("res://h/%s/m.glb" % name_).instantiate()
	holder.add_child(model)
	var files = DirAccess.get_files_at("res://h/%s" % name_)
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			var src = mi.mesh.surface_get_material(s)
			var part = src.resource_name if src else ""
			var m = StandardMaterial3D.new()
			m.roughness = 0.62 if "head" in part else 0.8
			m.metallic_specular = 0.25
			m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			var names = {}
			for f in files:
				names[f.trim_suffix(".import")] = true
			for file in [part + ".hd.jpg", part + ".hd.png", part + ".jpg", part + ".png"]:
				if names.has(file):
					m.albedo_texture = load("res://h/%s/%s" % [name_, file])
					break
			if names.has(part + ".n.jpg"):
				m.normal_enabled = true
				m.normal_texture = load("res://h/%s/%s.n.jpg" % [name_, part])
			if "opacity" in part:
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				m.cull_mode = BaseMaterial3D.CULL_DISABLED
			mi.set_surface_override_material(s, m)
	# samakan tinggi badan, diukur dari tulang kaki ke kepala (kotak mesh tidak selalu benar)
	var sk: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
	var h = absf(_at(sk, "Bip01 Head").y - _at(sk, "Bip01 L Foot").y)
	if h > 0.001:
		model.scale *= 1.52 / h
	holder.set_meta("sk", sk)
	if name_ in ["Male_Adult_12", "Delivery_Male_01", "Business_Male_01"]:
		_peci(sk)
	if name_ in ["Female_Adult_09", "Business_Female_02", "Female_Adult_01"]:
		_kerudung(sk, Color({"Female_Adult_09": "#7a1f3d", "Business_Female_02": "#1f4e6b", "Female_Adult_01": "#e8d9b5"}[name_]))
	return holder

# pasang benda pada tulang kepala
func _on_head(sk: Skeleton3D, node: MeshInstance3D, offset: Vector3) -> void:
	var bone = BoneAttachment3D.new()
	sk.add_child(bone)
	bone.bone_idx = _find(sk, "Bip01 Head")
	bone.add_child(node)
	var pose = sk.global_transform * sk.get_bone_global_pose(bone.bone_idx)
	node.transform = pose.affine_inverse() * Transform3D(Basis(), pose.origin + offset)

func _peci(sk: Skeleton3D) -> void:
	var mi = MeshInstance3D.new()
	var c = CylinderMesh.new()
	c.top_radius = 0.082
	c.bottom_radius = 0.092
	c.height = 0.085
	c.radial_segments = 14
	mi.mesh = c
	mi.material_override = _mat("peci", Color("#14110f"))
	_on_head(sk, mi, Vector3(0, 0.165, -0.005))

# kerudung: tudung dengan bukaan wajah, menjuntai sampai bahu
func _kerudung(sk: Skeleton3D, color: Color) -> void:
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows = [[0.195, 0.015], [0.18, 0.075], [0.145, 0.11], [0.09, 0.122], [0.03, 0.115], [-0.055, 0.105], [-0.11, 0.15], [-0.2, 0.2]]
	var sides = 20
	var point = func(r: int, k: int) -> Vector3:
		var a = TAU * k / sides
		return Vector3(sin(a) * rows[r][1], rows[r][0], cos(a) * rows[r][1] * (1.05 if r < 6 else 0.8) - 0.012)
	for r in rows.size() - 1:
		for k in sides:
			var a = TAU * (k + 0.5) / sides
			if r >= 2 and r <= 4 and cos(a) > 0.45:
				continue
			for v in [point.call(r, k), point.call(r + 1, k), point.call(r + 1, k + 1), point.call(r, k), point.call(r + 1, k + 1), point.call(r, k + 1)]:
				st.set_uv(Vector2.ZERO)
				st.set_normal(Vector3(v.x, 0.05, v.z + 0.012).normalized())
				st.add_vertex(v)
	var mi = MeshInstance3D.new()
	mi.mesh = st.commit()
	var m = _mat("jilbab" + color.to_html(), color)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	_on_head(sk, mi, Vector3(0, -0.005, -0.008))

func _find(sk: Skeleton3D, name_: String) -> int:
	var b = sk.find_bone(name_)
	return b if b >= 0 else sk.find_bone(name_.replace(" ", "_"))

func _at(sk: Skeleton3D, name_: String) -> Vector3:
	return sk.global_transform * sk.get_bone_global_pose(_find(sk, name_)).origin

# arahkan tulang supaya anaknya menunjuk ke arah tertentu, apa pun pose bawaannya
func _aim(sk: Skeleton3D, name_: String, child: String, dir: Vector3) -> void:
	var b = _find(sk, name_)
	if b < 0 or _find(sk, child) < 0:
		return
	var rest = sk.get_bone_rest(b).basis.get_rotation_quaternion()
	sk.set_bone_pose_rotation(b, rest)
	var now = (_at(sk, child) - _at(sk, name_)).normalized()
	var parent = sk.get_bone_parent(b)
	var basis_ = sk.global_transform.basis.orthonormalized()
	if parent >= 0:
		basis_ = basis_ * sk.get_bone_global_pose(parent).basis.orthonormalized()
	var pq = basis_.get_rotation_quaternion()
	sk.set_bone_pose_rotation(b, pq.inverse() * Quaternion(now, dir.normalized()) * pq * rest)

# putar tulang terhadap sumbu badan, dihitung dari pose induknya saat ini
func _bone(sk: Skeleton3D, name_: String, turns: Array) -> void:
	var b = sk.find_bone(name_)
	if b < 0:
		b = sk.find_bone(name_.replace(" ", "_"))
	if b < 0:
		return
	var parent = sk.get_bone_parent(b)
	var basis_ = sk.global_transform.basis.orthonormalized()
	if parent >= 0:
		basis_ = basis_ * sk.get_bone_global_pose(parent).basis.orthonormalized()
	var q = sk.get_bone_rest(b).basis.get_rotation_quaternion()
	for turn in turns:
		var axis: Vector3 = (basis_.inverse() * (turn[0] as Vector3)).normalized()
		q = Quaternion(axis, turn[1]) * q
	sk.set_bone_pose_rotation(b, q)

func _animate(p: Node3D, moving: bool, phase: float, run := 0.0) -> void:
	var sk: Skeleton3D = p.get_meta("sk")
	var side = p.global_transform.basis.x.normalized()
	var fwd = p.global_transform.basis.z.normalized()
	var up = Vector3.UP
	var go = 1.0 if moving else 0.0
	var s = sin(phase) * go
	var t: float = clock + p.get_index() * 1.7
	var breathe = sin(t * 1.7) * 0.015
	p.position.y = absf(cos(phase)) * lerpf(0.03, 0.07, run) * go
	_bone(sk, "Bip01 Spine", [[side, (0.04 + 0.16 * run) * go + breathe], [up, s * 0.06]])
	_bone(sk, "Bip01 Spine2", [[up, -s * 0.09], [side, breathe]])
	_bone(sk, "Bip01 Head", [[up, sin(t * 0.43) * 0.3 * (1.0 - go)], [side, sin(t * 0.71) * 0.04 - 0.1 * run * go]])
	for limb in [["L", 1.0], ["R", -1.0]]:
		var n: String = limb[0]
		var k: float = limb[1]
		# sudut pinggul negatif berarti paha ke depan
		var hip: float = -s * k * lerpf(0.42, 0.68, run) - 0.08 * run * go
		# cos(phase) * k > 0 berarti kaki ini sedang bergerak ke depan, jadi diangkat
		var knee: float = (0.06 + maxf(0.0, cos(phase) * k) * lerpf(0.95, 1.55, run) + 0.2 * run) * go
		_bone(sk, "Bip01 %s Thigh" % n, [[side, hip]])
		_bone(sk, "Bip01 %s Calf" % n, [[side, knee]])
		_bone(sk, "Bip01 %s Foot" % n, [[side, -(hip + knee) * 0.6 * go]])
		var upper = "Bip01 %s UpperArm" % n
		var fore = "Bip01 %s Forearm" % n
		var out = side * signf((_at(sk, upper) - p.global_position).dot(side))
		var swing = -s * k
		_aim(sk, upper, fore, out * 0.16 + Vector3.DOWN + fwd * (swing * lerpf(0.35, 0.65, run) + breathe))
		_aim(sk, fore, "Bip01 %s Hand" % n, out * 0.06 + Vector3.DOWN + fwd * (0.16 + maxf(0.0, swing) * 0.45 + run * go * 1.1))

# periksa otomatis: telapak harus terangkat saat maju dan menapak saat mundur
func _check_gait() -> void:
	var sk: Skeleton3D = player.get_meta("sk")
	player.position = Vector3(16.0, 0, 55.4)
	player.rotation.y = 0.7
	var fwd = player.global_transform.basis.z.normalized()
	for run in [0.0, 1.0]:
		var naik = 0.0
		var turun = 0.0
		var lutut = 0.0
		for n in ["L", "R"]:
			var pos = []
			for i in 25:
				_animate(player, true, TAU * i / 24.0, run)
				var kaki: Vector3 = _at(sk, "Bip01 %s Foot" % n) - player.global_position
				var pinggul: Vector3 = _at(sk, "Bip01 %s Thigh" % n) - player.global_position
				var betis: Vector3 = _at(sk, "Bip01 %s Calf" % n) - player.global_position
				pos.append([kaki.dot(fwd), kaki.y])
				lutut += betis.dot(fwd) - (pinggul.dot(fwd) + kaki.dot(fwd)) / 2.0
			for i in 24:
				var d: float = pos[i + 1][0] - pos[i][0]
				var tinggi: float = (pos[i + 1][1] + pos[i][1]) / 2.0
				if d > 0:
					naik += tinggi * d
				else:
					turun -= tinggi * d
		var baik = naik > turun and lutut > 0
		print("GAIT %s lari=%d angkat_maju=%.3f angkat_mundur=%.3f lutut=%.2f" % ["OK" if baik else "SALAH", int(run), naik, turun, lutut])

func _blocked(p: Vector3) -> bool:
	for r in walls:
		if r.grow(0.25).has_point(Vector2(p.x, p.z)):
			return true
	for r in air:
		if r.has_point(Vector2(p.x, p.z)):
			return true
	return p.x < -2 or p.x > 47 or p.z < -2 or p.z > 66

# apakah pandangan dari kamera ke pemain terhalang bangunan
func _covered(back: Vector3, jauh: float, tinggi: float) -> bool:
	for i in range(1, 12):
		var f = i / 12.0
		var p: Vector3 = player.position + back * jauh * f
		if 0.8 + tinggi * f > 4.3:
			return false
		for r in walls:
			if r.grow(0.45).has_point(Vector2(p.x, p.z)):
				return true
	return false

func _camera(dt := 1.0) -> void:
	var back = Vector3(sin(cam_yaw), 0, cos(cam_yaw))
	var jauh = 19.0 * cam_zoom
	var tinggi = 15.0 * pow(cam_zoom, 1.2)
	if near_cam:
		jauh = 5.2
		tinggi = 3.4
	# kalau tertutup atap, kamera naik pelan-pelan
	var perlu = 1.0
	while perlu < 2.6 and not near_cam and _covered(back, jauh / sqrt(perlu), tinggi * perlu):
		perlu += 0.2
	cam_lift = lerpf(cam_lift, perlu, minf(1.0, dt * 5.0))
	cam.position = player.position + back * jauh / sqrt(cam_lift) + Vector3.UP * tinggi * cam_lift
	cam.look_at(player.position + Vector3.UP * (1.0 if near_cam or cam_zoom < 0.5 else 0.6))

func _camera_input(dt: float) -> void:
	cam_yaw = wrapf(cam_yaw - ui.geser * 0.008 + ui.tahan_putar * dt * 2.2 + Input.get_axis("ui_page_up", "ui_page_down") * dt * 2.0, -PI, PI)
	cam_zoom = clampf(cam_zoom * ui.cubit * (1.0 + ui.tahan_zoom * dt * 1.3), 0.28, 1.9)
	ui.geser = 0.0
	ui.cubit = 1.0

# ---------- jalannya permainan ----------
func _title() -> void:
	active = false
	var opts = []
	if FileAccess.file_exists(Logika.SAVE):
		opts.append(["Lanjutkan", func():
			if not G.load_save():
				G.fresh()
			_start()])
	opts.append(["Permainan baru", func():
		G.fresh()
		_start()
		ui.dialog("Gang Mawar, hari pertama", "Modalmu Rp1 jt, hasil jual motor warisan. Istrimu, Ratna, menunggu uang belanja, dan Dinda baru diterima kuliah.\n\nDatangi rumah bertanda Rp untuk memberi pinjaman. Tanda TAGIH berarti sudah jatuh tempo. Cerita dan urusan harian ada di tombol Misi.\n\n\"" + G.pick(Logika.PEPATAH) + "\"", [["Bismillah, mulai", _close]])])
	ui.dialog("RENTENIR SIMULATOR", "Dari rentenir gang menjadi rentenir kelas atas. Pilih bungamu, tanggung azabnya.", opts)

func _start() -> void:
	active = true
	ui.close()
	_play("gong")
	_refresh()

func _close() -> void:
	_play("klik")
	ui.close()
	G.save()
	_refresh()
	if G.S.over != "":
		ui.dialog("TAMAT", G.S.over, [["Mulai lagi", func():
			G.fresh()
			_start()]])

func _note(head: String, text: String) -> void:
	_refresh()
	ui.dialog(head, text, [["Baik", _close]])

func _refresh() -> void:
	if G.S.is_empty():
		return
	for m in G.check_missions():
		ui.say(m)
		_play("gong")
	var S: Dictionary = G.S
	var perlu: Array = G.needs()
	var sudah = perlu.filter(func(x): return x[1]).size()
	ui.hud({"uang": G.rp(S.cash), "waktu": "Hari %d · %s · %s" % [S.day, G.jam(S.time), G.weather().n], "level": S.rank + 1,
		"maju": 100.0 if perlu.is_empty() else 100.0 * sudah / perlu.size(), "energi": S.energy, "nama": S.rep, "polisi": S.heat, "dosa": S.dosa,
		"quest": not G.quests().is_empty(), "hadiah": S.get("gift", 0) != S.day})
	var quest_at = {}
	for q in G.quests():
		quest_at[q.at] = true
	for i in marks.size():
		var f: int = S.tier * 16 + i
		var p: Dictionary = S.folk[f]
		var l = G.loan_of(f)
		var m: Label3D = marks[i]
		m.text = ""
		if l != null and l.state != "jalan":
			m.text = "TAGIH"
			m.modulate = Color("#ff5a47")
		elif p.ask != null:
			m.text = "Rp !" if p.ask.need else "Rp"
			m.modulate = Color("#ffd94a")
		if quest_at.has(i):
			m.text = (m.text + " ★").strip_edges()
			if m.text == "★":
				m.modulate = Color("#6fe3ff")

func _quest_options(at) -> Array:
	var out = []
	for q in G.quests():
		if typeof(q.at) == typeof(at) and q.at == at:
			out.append([("★ " + q.t) if q.open else ("★ " + q.t + " (buka " + q.hours + ")"), func(): _quest(q), q.open])
	return out

func _quest(q: Dictionary) -> void:
	var opts = []
	for c in q.ch.size():
		var money: float = G.quest_money(q.ch[c][2])
		var t: String = q.ch[c][0]
		if money != 0:
			t += "  (%s%s)" % ["+" if money > 0 else "", G.rp(money)]
		opts.append([t, func():
			var out = G.quest_do(q, c)
			_play("kentongan" if q.t.contains("ronda") else "uang")
			_note(q.t, out), money >= 0 or G.S.cash >= -money])
	ui.dialog(q.t, q.say, opts)

# rumah nasabah ke-i (nomor rumah 0..15)
func _door(i: int) -> void:
	_play("ketuk")
	G.stat("visit")
	var S: Dictionary = G.S
	var f: int = S.tier * 16 + i
	var p: Dictionary = S.folk[f]
	var a = G.info(f)
	var head: String = "%s — %s" % [a.name, a.job]
	var opts = _quest_options(i)
	var text = ""
	var l = G.loan_of(f)
	if p.gone:
		text = "Rumahnya tertutup. " + a.name + " sudah tidak mau berurusan denganmu."
	elif l != null and l.state != "jalan":
		text = "\"Iya, Bos...\"\nTagihan: %s (bunga %d%%). %s" % [G.rp(G.owe(l)), l.rate, "Sudah menunggak." if l.state == "nunggak" else "Jatuh tempo."]
		if l.state == "tempo":
			opts.append(["Tagih sekarang", func():
				var m = G.visit_due(f)
				_play("uang")
				_note(head, m)])
		else:
			for how in [["baik", "Musyawarah baik-baik"], ["keras", "Tekan dengan keras"], ["ikhlas", "Ikhlaskan utangnya"]]:
				opts.append([how[1], func(): _note(head, G.collect(f, how[0]))])
			opts.append(["Sita barang di rumahnya", func(): _sita(f)])
	elif p.ask != null:
		var q: Dictionary = p.ask
		text = "\"Permisi Bos, saya mau pinjam %s untuk %s. Saya kembalikan %d hari lagi.\"" % [G.rp(q.amt), a.why, q.days]
		if q.need:
			text += "\n\nIa tampak sangat terdesak: " + q.need + "."
		text += "\n\nKepercayaan: %d" % int(p.trust)
		if S.up.buku == 2:
			text += "  ·  Risiko macet: %d%%" % int(a.risk * 100)
		elif S.up.buku == 1:
			text += "  ·  Risiko: " + ("tinggi" if a.risk > 0.25 else ("sedang" if a.risk > 0.14 else "rendah"))
		for r in G.rates():
			opts.append(["Pinjamkan, bunga %d%%  (kembali %s)" % [r, G.rp(q.amt * (1 + r / 100.0))], func():
				var m = G.lend(f, r)
				_play("uang")
				_note(head, m), S.cash >= q.amt])
		opts.append(["Tolak halus", func():
			G.trust(p, -8 if q.need else -3)
			p.ask = null
			_close()])
	elif l != null:
		text = "\"Belum jatuh tempo, Bos. Nanti hari ke-%d, ya.\"\nTagihan: %s" % [l.due, G.rp(G.owe(l))]
	else:
		text = "\"Monggo, Bos. Belum ada keperluan hari ini.\""
	opts.append(["Pamit", _close])
	ui.dialog(head, text, opts)

func _sita(f: int) -> void:
	var goods = G.goods_of(f)
	var head: String = "Sita barang " + G.info(f).name
	var opts = []
	for x in goods:
		opts.append(["%s  (±%s)" % [x.n, G.rp(x.v)], func(): _take(f, x.id, false)])
	opts.append(["Batal", _close])
	ui.dialog(head, "Tagihan " + G.rp(G.owe(G.loan_of(f))) + ". Pilih satu barang.", opts)

func _take(f: int, id: String, force: bool) -> void:
	var r = G.seize(f, [id], force)
	if r.has("resist"):
		ui.dialog("Ditolak", r.msg, [["Ambil paksa", func(): _take(f, id, true)], ["Urungkan", _close]])
	else:
		_note("Penyitaan", r.msg)

func _warung() -> void:
	var opts = _quest_options("warung")
	for n in G.D.FOOD.size():
		var item: Array = G.D.FOOD[n]
		var price: float = item[1] * [1, 3, 8][G.S.tier]
		opts.append(["%s — %s (+%d energi)" % [item[0], G.rp(price), item[2]], func(): _note("Warung Bu Marni", G.eat(item[0], price, item[2], 20))])
	opts.append(["Kerja sampingan", func(): ui.phone.lowongan()])
	opts.append(["Dengar petuah Bu Marni", func(): _note("Bu Marni", "\"Ingat, Nak: " + G.pick(Logika.PEPATAH) + "\"")])
	opts.append(["Pergi", _close])
	ui.dialog("Warung Bu Marni", "\"Monggo, mau ngopi dulu?\"", opts)

func _lapak(menu: String) -> void:
	_play("tingbakso")
	var opts = []
	for item in G.D.JAJAN[menu]:
		var price: float = item[1] * [1, 3, 8][G.S.tier]
		opts.append(["%s — %s (+%d energi)" % [item[0], G.rp(price), item[2]], func(): _note("Jajan", G.eat(item[0], price, item[2], item[3])), G.S.energy < 100])
	opts.append(["Tidak jadi", _close])
	ui.dialog("Pedagang kaki lima", "\"Silakan, Bos, masih hangat!\"", opts)

func _rumah() -> void:
	var opts = _quest_options("home")
	opts.append(["Tidur sampai pagi", _sleep])
	opts.append(["Keluar lagi", _close])
	ui.dialog("Rumahmu", "Ratna: \"Sudah pulang, Pak?\"", opts)

func _sleep() -> void:
	var news = G.next_day()
	G.save()
	player.position = Vector3(44.5, 0, 40.2)
	_play("ayam")
	_refresh()
	var text = "\n".join(news.map(func(x): return "• " + x)) + "\n\nPepatah hari ini:\n\"" + G.pick(Logika.PEPATAH) + "\""
	ui.dialog("Selamat pagi, hari ke-%d" % G.S.day, text, [["Mulai hari", func():
		_close()
		if G.raid_due():
			_raid()]])

func _raid() -> void:
	_play("gong")
	var opts = []
	for n in G.D.BRIBES.size():
		var c = G.bribe_cost(n)
		opts.append(["Suap: %s (%s)" % [G.D.BRIBES[n][0], G.rp(c)], func(): _note("Penggerebekan", G.bribe(n)), G.S.cash >= c])
	opts.append(["Menyerah dan bayar denda", func(): _note("Penggerebekan", G.surrender())])
	ui.dialog("POLISI MENGGEREBEK!", "Laporan warga sudah menumpuk. Apa yang kamu lakukan?", opts)

func _masjid() -> void:
	var opts = []
	for n in G.D.SEDEKAH.size():
		opts.append(["%s (%s)" % [G.D.SEDEKAH[n][0], G.rp(G.sedekah_cost(n))], func():
			_play("uang")
			_note("Sedekah", G.sedekah(n))])
	opts.append(["Lanjut jalan", _close])
	ui.dialog("Masjid Al-Ikhlas", "Halaman masjid teduh. Sedekah mengurangi dosa dan menolak azab.", opts)

func _pos() -> void:
	_play("kentongan")
	var opts = _quest_options(-1)
	opts.append(["Ngobrol dengan peronda (30 menit)", func():
		G.S.time += 30
		G.heat(-3)
		G.rep(1)
		_note("Pos ronda", "Kopi tubruk dan cerita kampung. Warga makin kenal kamu."), not G.S.used.has("ronda_ngobrol")])
	opts.append(["Pergi", _close])
	ui.dialog("Pos Ronda", "\"Tok... tok... tok! Aman, Bos!\"", opts)

func _menu_misi() -> void:
	if not active: return
	_play("klik")
	var text = "CERITA DAN URUSAN\n"
	for q in G.quests():
		text += "★ %s: %s%s\n" % [q.t, q.obj, "" if q.hours == "" else " (" + q.hours + ")"]
	text += "\nMISI LEVEL %d\n" % (G.S.rank + 1)
	var list: Array = G.D.MISSIONS[G.S.rank]
	for j in list.size():
		var m: Array = list[j]
		var v: float = m[2] if G.S.done.has(j) else minf(m[2], G.mission_value(m[1]))
		var shown: String = G.rp(v) + " / " + G.rp(m[2]) if m[1] == "amt" else "%d / %d" % [int(v), int(m[2])]
		text += "%s %s — %s (hadiah %s)\n" % ["✔" if G.S.done.has(j) else "○", m[0], shown, G.rp(m[3])]
	var opts = []
	if G.S.rank < G.D.RANKS.size() - 1:
		text += "\nSYARAT NAIK LEVEL\n"
		for n in G.needs():
			text += "%s %s\n" % ["✔" if n[1] else "○", n[0]]
		opts.append(["Naik level", func():
			_play("gong")
			_note("Selamat!", G.promote()), G.can_promote()])
	opts.append(["Tutup", _close])
	ui.dialog("Misi", text, opts)

func _menu_toko() -> void:
	if not active: return
	_play("klik")
	var opts = []
	for u in G.D.UPG:
		var c = G.up_cost(u.id)
		var lv: int = G.S.up[u.id]
		if c == null:
			opts.append(["%s: %s (maksimal)" % [u.n, u.lv[lv][0]], _close, false])
		else:
			opts.append(["%s: %s → %s  (%s)\n%s" % [u.n, u.lv[lv][0], u.lv[lv + 1][0], G.rp(c), u.eff[lv + 1]], func():
				_play("uang")
				_note("Toko", G.buy(u.id)), G.S.cash >= c])
	opts.append(["Tutup", _close])
	ui.dialog("Toko & Upgrade", "Tunai: " + G.rp(G.S.cash), opts)

func _menu_gudang() -> void:
	if not active: return
	_play("klik")
	var opts = []
	for g in G.S.gudang:
		opts.append(["Jual %s (±%s)" % [g.n, G.rp(g.v)], func(): _note("Gudang", G.sell_good(g))])
		opts.append(["Kembalikan %s ke %s" % [g.n, G.info(g.i).name], func(): _note("Gudang", G.return_good(g))])
	opts.append(["Tutup", _close])
	ui.dialog("Gudang barang sitaan", "Gudang masih kosong." if G.S.gudang.is_empty() else "", opts)

func _menu_hp() -> void:
	if not active: return
	_play("klik")
	ui.phone.beranda()

# hadiah harian
func _hadiah() -> void:
	if not active: return
	_play("klik")
	if G.S.get("gift", 0) == G.S.day:
		_note("Hadiah harian", "Hadiah hari ini sudah diambil. Datang lagi besok, Bos.")
		return
	var uang: float = maxf(25000, G.bulat(G.rank().max * 0.05))
	G.S.gift = G.S.day
	G.S.cash += uang
	G.S.energy = minf(100, G.S.energy + 20)
	_play("uang")
	G.save()
	_note("Hadiah harian", "Kiriman dari kampung: " + G.rp(uang) + " dan jamu buatan Ibu (+20 energi).")

func _mulai_kerja(id: String) -> void:
	if not G.job_start(id):
		ui.say(G.job_block(id))
		return
	if G.S.get("tujuan", "") == id:
		G.S.tujuan = ""
	G.save()
	_play("gong")
	ui.kerja.mulai(id)

# beri tahu saat sebuah lowongan baru buka
func _cek_lowongan() -> void:
	for j in Logika.JOBS:
		var kunci: String = "lowong" + j.id
		if G.S.time >= j.dari and G.S.time < j.sampai and not G.S.used.has(kunci) and not G.S.used.has("job" + j.id):
			G.S.used[kunci] = 1
			ui.say("Lowongan: %s (sampai %s). Datang ke %s (petunjuk di HP)." % [j.n, G.jam(j.sampai), j.tempat])

# periksa otomatis: upah harus sebanding dengan hasil
func _check_kerja() -> void:
	var baik = true
	for j in Logika.JOBS:
		var bayar = []
		for bagian in [1.0, 0.5]:
			G.fresh()
			G.S.time = j.dari + 5.0
			var awal: float = G.S.cash
			_mulai_kerja(j.id)
			ui.kerja.benar = int(ui.kerja.total * bagian)
			var harap: float = roundf(G.job_wage(j.id) * ui.kerja.hasil() / 500.0) * 500.0
			ui.kerja.akhiri()
			bayar.append(G.S.cash - awal)
			baik = baik and bayar[-1] == harap and G.job_block(j.id) != ""
			ui.kerja.akhiri()
		baik = baik and bayar[0] == G.job_wage(j.id) and bayar[1] < bayar[0]
		# dibiarkan tanpa disentuh: permainan berwaktu harus selesai dengan 0%
		G.fresh()
		G.S.time = j.dari + 5.0
		_mulai_kerja(j.id)
		for i in 900:
			ui.kerja._process(0.1)
			ui.kerja.panggung._process(0.1)
		if j.id in ["kembalian", "cuci"]:
			baik = baik and ui.kerja.selesai and ui.kerja.hasil() == 0.0
		ui.kerja.tutup_kerja()
		print("kerja ", j.id, " penuh=", G.rp(bayar[0]), " separuh=", G.rp(bayar[1]))
	print("KERJA ", "OK" if baik else "SALAH")
	_check_adegan()
	_check_lokasi()

# jalankan semua gerakan, dan pastikan tangan sampai ke sasarannya
func _check_adegan() -> void:
	var pg: Panggung = ui.kerja.panggung
	var jauh = 0.0
	ui.kerja.visible = true
	for j in Logika.JOBS:
		pg.siapkan(j.id)
		for kejadian in ["sukses", "gagal", "tamat"]:
			if j.id == "ronda" and kejadian != "tamat":
				pg.ketuk(0 if kejadian == "sukses" else 1)
			elif j.id == "cuci" and kejadian != "tamat":
				pg.gosok(Vector3(-0.5, 0.3, 0.19) if kejadian == "sukses" else Vector3(0.4, 0.9, 0.19))
			elif kejadian == "tamat":
				pg.tamat(1.0)
			else:
				pg.reaksi(kejadian == "sukses")
			for i in 60:
				pg._process(0.05)
		if j.id == "karung":
			pg.taruh_di_truk()
		if j.id == "cuci":
			pg.siapkan(j.id)
			var p = Vector3(-0.3, 0.62, 0.19)
			pg.gosok(p)
			for i in 60:
				pg._process(0.05)
			jauh = pg.posisi_tangan(pg.pekerja, "R").distance_to(p)
	ui.kerja.tutup_kerja()
	print("ADEGAN %s jarak_tangan=%.2f" % ["OK" if jauh < 0.25 else "SALAH", jauh])

# ---------- tempat kerja dan petunjuk jalan ----------
func _lokasi_kerja() -> void:
	var kayu = _mat("wood", Color("#b87a45"), "wood", 0.8)
	var tua = _mat("lis", Color("#7a4a28"), "wood", 1.4)
	var papan = _mat("papan", Color("#ffe27a"))
	for d in [["PASAR KAMPUNG", 34.5, 14.5], ["CUCI MOTOR BANG UDIN", 8.0, 30.0]]:
		for dx in [-1.5, 1.5]:
			_box(Vector3(0.13, 2.1, 0.13), Vector3(d[1] + dx, 1.05, d[2]), tua)
		_box(Vector3(3.2, 0.55, 0.1), Vector3(d[1], 1.95, d[2]), papan)
		for muka in [-0.07, 0.07]:
			_text(d[0], Vector3(d[1], 1.95, d[2] + muka), 40 if d[0].length() < 15 else 30, Color("#9a1f16"), 0.0 if muka > 0 else PI)
	# pasar: tumpukan karung, peti sayur, dan pikap
	var goni = _mat("goni", Color("#d8c08a"), "plaster", 2.0)
	for i in 9:
		var bola = SphereMesh.new()
		bola.radius = 0.28
		bola.height = 0.4
		bola.radial_segments = 10
		bola.rings = 5
		_add(bola, goni, Transform3D(Basis(), Vector3(33.4 + (i % 3) * 0.52 + (i / 3) * 0.12, 0.2 + (i / 3) * 0.33, 13.9)))
	for i in 3:
		_box(Vector3(0.5, 0.3, 0.45), Vector3(35.2 + i * 0.55, 0.15, 14.0), kayu)
		for k in 5:
			_cyl(0.08, 0.08, 0.12, Vector3(35.05 + i * 0.55 + k * 0.08, 0.34, 14.0 + (k % 2) * 0.12), _mat("sayur%d" % i, Color(["#d9302a", "#4f9a34", "#e8a21e"][i])), 7)
	walls.append(Rect2(33.0, 13.5, 3.9, 1.2))
	# cucian motor: motor, ember, dan genangan
	var motor: Node3D = jalanan._rangka(Color("#1f5fbf"))
	motor.position = Vector3(7.5, 0, 29.2)
	motor.rotation.y = PI / 2
	_cyl(0.22, 0.18, 0.36, Vector3(9.1, 0.18, 29.1), _mat("ember", Color("#2f8be0")), 12)
	_plane(6.2, 28.5, 9.6, 30.0, 0.018, _mat("genangan", Color("#8fb7c4")))
	walls.append(Rect2(6.5, 28.8, 2.9, 0.9))
	jalanan._orang(9, Vector3(36.9, 0, 13.4), PI)
	jalanan._orang(0, Vector3(9.8, 0, 29.6), PI)
	# penanda melayang di tiap tempat kerja
	for j in Logika.JOBS:
		var n = Node3D.new()
		var kerucut = CylinderMesh.new()
		kerucut.top_radius = 0.3
		kerucut.bottom_radius = 0.0
		kerucut.height = 0.5
		kerucut.radial_segments = 8
		var mi = MeshInstance3D.new()
		mi.mesh = kerucut
		mi.material_override = _terang("penanda", "#ffc61e")
		n.add_child(mi)
		var l = Label3D.new()
		l.text = j.tempat
		l.font_size = 52
		l.outline_size = 18
		l.pixel_size = 0.006
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.no_depth_test = true
		l.modulate = Color("#ffe27a")
		l.position.y = 0.55
		n.add_child(l)
		add_child(n)
		penanda[j.id] = n
		spots.append({"pos": LOKASI[j.id], "kind": "kerja", "job": j.id, "label": "Mulai kerja"})
	panah = Node3D.new()
	var bahan = _terang("panah", "#ffc61e")
	var ujung = CylinderMesh.new()
	ujung.top_radius = 0.0
	ujung.bottom_radius = 0.28
	ujung.height = 0.45
	ujung.radial_segments = 3
	for d in [[ujung, Vector3(0, 0, 1.3)], [null, Vector3(0, 0, 0.92)]]:
		var mi = MeshInstance3D.new()
		if d[0] == null:
			var batang = BoxMesh.new()
			batang.size = Vector3(0.16, 0.05, 0.4)
			mi.mesh = batang
		else:
			mi.mesh = d[0]
			mi.rotation.x = PI / 2
			mi.scale.z = 0.15
		mi.position = d[1]
		mi.material_override = bahan
		panah.add_child(mi)
	add_child(panah)

func _terang(nama: String, warna: String) -> StandardMaterial3D:
	var m: StandardMaterial3D = _mat(nama, Color(warna))
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m

# jalur lewat gang dan jalan raya, seperti garis GPS
func rute(dari: Vector3, ke: Vector3) -> PackedVector3Array:
	var gang = func(z: float) -> float:
		var pilih: float = ROWS[0] * U + 1.5
		for row in ROWS:
			if absf(z - (row * U + 1.5)) < absf(z - pilih):
				pilih = row * U + 1.5
		return pilih
	var a: float = gang.call(dari.z)
	var b: float = gang.call(ke.z)
	var hasil = PackedVector3Array([dari, Vector3(dari.x, 0, a)])
	if a != b:
		hasil.append(Vector3(22.5, 0, a))
		hasil.append(Vector3(22.5, 0, b))
	hasil.append(Vector3(ke.x, 0, b))
	hasil.append(ke)
	return hasil

func tujuan_aktif() -> String:
	return G.S.get("tujuan", "") if not G.S.is_empty() else ""

func _arahkan(id: String) -> void:
	G.S.tujuan = id
	G.save()
	_close()
	ui.say("Ikuti panah dan garis di peta menuju " + G.job(id).tempat + ".")

func _petunjuk() -> void:
	var tuju: String = tujuan_aktif()
	for j in Logika.JOBS:
		var n: Node3D = penanda[j.id]
		var buka: bool = not G.S.is_empty() and G.S.time >= j.dari and G.S.time < j.sampai and not G.S.used.has("job" + j.id)
		n.visible = active and (buka or tuju == j.id)
		n.position = LOKASI[j.id] + Vector3(0, 2.6 + sin(clock * 3.0) * 0.15, 0)
		n.rotation.y = clock * 1.6
	panah.visible = false
	if tuju == "" or not active or player.position.distance_to(LOKASI[tuju]) < 2.0:
		return
	var jalur = rute(player.position, LOKASI[tuju])
	for i in range(1, jalur.size()):
		var ke: Vector3 = jalur[i] - player.position
		ke.y = 0
		if ke.length() > 1.8 or i == jalur.size() - 1:
			panah.visible = true
			panah.position = Vector3(player.position.x, 0.12, player.position.z)
			panah.rotation.y = atan2(ke.x, ke.z)
			return

# periksa otomatis: semua tempat kerja bisa didatangi dengan berjalan kaki
func _check_lokasi() -> void:
	var langkah = 0.4
	var awal = Vector2i(roundi(16.0 / langkah), roundi(55.4 / langkah))
	var sudah = {awal: true}
	var antre: Array[Vector2i] = [awal]
	while not antre.is_empty():
		var c: Vector2i = antre.pop_back()
		for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var x: Vector2i = c + d
			if not sudah.has(x) and not _blocked(Vector3(x.x * langkah, 0, x.y * langkah)):
				sudah[x] = true
				antre.append(x)
	var baik = true
	for j in Logika.JOBS:
		var l: Vector3 = LOKASI[j.id]
		var bisa: bool = sudah.has(Vector2i(roundi(l.x / langkah), roundi(l.z / langkah)))
		player.position = l
		G.fresh()
		_find_target()
		var pas: bool = not target.is_empty() and target.kind == "kerja" and target.job == j.id
		baik = baik and bisa and pas
		print("lokasi ", j.id, " terjangkau=", bisa, " tombol=", pas)
	print("LOKASI ", "OK" if baik else "SALAH")

# Ringan: tanpa timbul tekstur, bayangan, koreksi warna, dan anti-alias; gambar 3D sedikit diperkecil
func _mutu(hemat: bool) -> void:
	ringan = hemat
	for m in mats.values():
		if m is StandardMaterial3D and m.normal_texture != null:
			m.normal_enabled = not hemat
	env.adjustment_enabled = not hemat
	sun.shadow_enabled = not hemat
	get_viewport().scaling_3d_scale = 0.72 if hemat else 1.0
	get_viewport().msaa_3d = Viewport.MSAA_DISABLED if hemat else Viewport.MSAA_2X

func _menu_utama() -> void:
	if not active: return
	ui.dialog("Menu", "Versi Godot uji 10\nGeser layar kanan untuk memutar, cubit dengan dua jari untuk zoom.\nJika patah-patah, pilih Grafik: Ringan.", [
		["Grafik: " + ("Ringan" if ringan else "Tinggi"), func():
			_mutu(not ringan)
			FileAccess.open("user://mutu.txt", FileAccess.WRITE).store_string("ringan" if ringan else "tinggi")
			_menu_utama()],
		["Suara: " + ("MATI" if muted else "NYALA"), func():
			muted = not muted
			AudioServer.set_bus_mute(0, muted)
			_menu_utama()],
		["Bayangan: " + ("NYALA" if sun.shadow_enabled else "MATI"), func():
			sun.shadow_enabled = not sun.shadow_enabled
			_menu_utama()],
		["Kamera: atur ulang", func():
			cam_yaw = -0.76
			cam_zoom = 1.0
			_close()],
		["Tombol kamera: " + ("tampil" if ui.tombol_kamera[0].visible else "sembunyi"), func():
			for b in ui.tombol_kamera:
				b.visible = not b.visible
			_menu_utama()],
		["FPS: " + ("tampil" if ui.fps.visible else "sembunyi"), func():
			ui.fps.visible = not ui.fps.visible
			_menu_utama()],
		["Kembali ke judul", _title],
		["Tutup", _close]])

func _on_action() -> void:
	if target.is_empty():
		_menu_toko()
		return
	match target.kind:
		"rumah_nasabah": _door(target.i)
		"warung": _warung()
		"rumah": _rumah()
		"masjid": _masjid()
		"pos": _pos()
		"lapak": _lapak(target.menu)
		"kerja": _mulai_kerja(target.job)
	_refresh()

func _find_target() -> void:
	target = {}
	var best = 1.9
	for i in doors.size():
		var d: float = player.position.distance_to(doors[i])
		if d < best:
			best = d
			target = {"kind": "rumah_nasabah", "i": i, "label": "Ketuk rumah\n" + G.info(G.S.tier * 16 + i).name}
	for sp in spots:
		var d: float = player.position.distance_to(sp.pos)
		if d < best:
			best = d
			target = sp
	ui.action.visible = not ui.busy()
	if target.is_empty():
		ui.set_aksi("bangun", "Bangun")
		return
	if target.kind == "kerja":
		var halang: String = G.job_block(target.job)
		var nama: String = {"kembalian": "Jaga warung", "karung": "Kuli panggul", "cuci": "Cuci motor", "ronda": "Ronda"}[target.job]
		ui.set_aksi("kerja", ("Mulai kerja\n" + nama) if halang == "" else (nama + "\n" + halang))
		return
	var ikon_: String = {"rumah_nasabah": "pintu", "warung": "toko", "rumah": "bangun", "masjid": "masjid", "pos": "pos", "lapak": "makan"}[target.kind]
	ui.set_aksi(ikon_, "Warung" if target.kind == "warung" else target.label)

# waktu berjalan: 1 detik nyata = 1,5 menit di permainan
func _clock_tick(dt: float, moving: bool) -> void:
	var S: Dictionary = G.S
	var minutes = dt * 1.5
	S.time += minutes
	if moving:
		S.energy = maxf(0, S.energy - dt * 0.22 * G.weather().drain)
	tick += dt
	if tick < 0.5:
		return
	tick = 0.0
	_cek_lowongan()
	for m in G.tick_tasks():
		ui.say(m)
		_play("uang")
	var az = G.azab_tick(1.0)
	if az.size():
		_play("petir")
		_note(az[0], az[1])
	elif S.energy <= 0:
		var lost = G.cut(0.1, 0)
		_note("Pingsan", "Kamu pingsan kelelahan. Uang " + G.rp(lost) + " hilang. Makanlah teratur.")
		S.energy = 40.0
	elif S.time >= 1380:
		ui.dialog("Sudah larut", "Warga sudah tidur. Saatnya pulang.", [["Pulang dan tidur", _sleep]])
	_refresh()

func _daylight() -> void:
	var t: float = G.S.time if not G.S.is_empty() else 480.0
	var night = clampf((t - 1020.0) / 140.0, 0.0, 1.0)
	var w: Dictionary = G.weather() if not G.S.is_empty() else {"cloud": 0.2, "rain": 0.0}
	var dusk = clampf(1.0 - absf(t - 1060.0) / 90.0, 0.0, 1.0)
	sun.light_energy = lerpf(1.25, 0.3, night) * (1.0 - 0.45 * w.cloud)
	sun.light_color = Color("#ffe4bc").lerp(Color("#ff9448"), dusk).lerp(Color("#8fa8ff"), night)
	env.ambient_light_color = Color("#b9c8e0").lerp(Color("#6472ad"), night)
	env.background_color = Color("#bfe8ff").lerp(Color("#101a38"), night)
	var bulb = _mat("bulb")
	bulb.emission_energy_multiplier = 0.1 + night * 2.2
	# jendela rumah menyala kuning saat malam
	mats.air_kali.uv1_offset = Vector3(clock * 0.045, clock * 0.02, 0)
	var glass = _mat("glass")
	glass.emission_enabled = true
	glass.emission = Color("#ffc466")
	glass.emission_energy_multiplier = night * 1.6
	rain.emitting = w.rain > 0
	rain.position = player.position + Vector3(0, 9, 0)
	if w.rain > 0 and not muted:
		if not sounds.hujan.playing:
			sounds.hujan.play()
	else:
		sounds.hujan.stop()
	for l in lamps:
		l.visible = night > 0.3
		l.light_energy = night * 1.6

func _process(dt: float) -> void:
	clock += dt
	var playing: bool = active and not ui.busy()
	var dir: Vector2 = ui.joy + Vector2(Input.get_axis("ui_left", "ui_right"), Input.get_axis("ui_up", "ui_down"))
	dir = dir.limit_length(1.0)
	var moving = playing and dir.length() > 0.12
	var run = 0.0
	if moving:
		var speed: float = 3.4 * [1.0, 1.25, 1.5, 1.7][G.S.up.kendaraan]
		var step = Vector3(dir.x, 0, dir.y).rotated(Vector3.UP, cam_yaw) * speed * dt
		var nx = player.position + Vector3(step.x, 0, 0)
		if not _blocked(nx):
			player.position.x = nx.x
		var nz = player.position + Vector3(0, 0, step.z)
		if not _blocked(nz):
			player.position.z = nz.z
		player.rotation.y = lerp_angle(player.rotation.y, atan2(step.x, step.z), 1.0 - exp(-10.0 * dt))
		# irama langkah mengikuti jarak tempuh supaya telapak tidak meluncur
		var laju: float = speed * dir.length()
		run = clampf((laju - 1.7) / 1.7, 0.0, 1.0)
		gait += laju * dt * TAU / lerpf(1.35, 2.3, run)
	_animate(player, moving, gait, run)
	for w in walkers:
		var n: Node3D = w.node
		if w.has("pose"):
			n.rotation.y = -0.76
			n.visible = true
			_animate(n, n.get_index() % 2 == 0, 1.1)
			continue
		n.position.x += w.dir * w.speed * dt
		if n.position.x > 45:
			w.dir = -1.0
		elif n.position.x < -1:
			w.dir = 1.0
		n.rotation.y = PI / 2 if w.dir > 0 else -PI / 2
		n.visible = n.position.distance_to(player.position) < 34.0 * maxf(1.0, cam_zoom * 1.4)
		if n.visible:
			_animate(n, true, clock * w.speed * TAU / 1.35 + w.phase)
	jalanan.jalan(dt)
	_petunjuk()
	for a in animals:
		var node: Node3D = a.node
		a.wait -= dt
		if a.wait <= 0:
			a.goal = a.home + Vector3(rng.randf_range(-2.5, 2.5), 0, rng.randf_range(-0.4, 0.4))
			a.wait = rng.randf_range(2.0, 6.0)
		var to: Vector3 = a.goal - node.position
		if to.length() > 0.08:
			node.position += to.normalized() * minf(to.length(), dt * 0.7)
			node.rotation.y = atan2(to.x, to.z)
			node.position.y = absf(sin(clock * 14.0)) * 0.03
	if playing:
		_clock_tick(dt, moving)
		_find_target()
		if rng.randf() < dt / 45.0 and G.S.time < 540:
			_play("ayam")
	else:
		ui.action.visible = false
	for m in marks:
		m.visible = active
	_daylight()
	if playing:
		_camera_input(dt)
	_camera(dt)
	ui.fps.text = "FPS: %d" % Engine.get_frames_per_second()
