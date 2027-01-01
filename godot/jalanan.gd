class_name Jalanan
extends RefCounted
# Motor berlalu lalang dan pedagang kaki lima.

const PEDAGANG := [
	[9.5, 18, "gorengan", "GORENGAN MAS PUR", "#2f7d4f", "Beli gorengan"],
	[40.2, 18, "siomay", "SIOMAY KANG ASEP", "#2c5f9e", "Beli siomay"],
	[16.5, 13, "esteh", "ES TEH BU TIN", "#b8323a", "Beli es teh"],
	[31.5, 13, "bubur", "BUBUR AYAM BANG ODI", "#c79a1f", "Beli bubur"],
	[9.5, 8, "nasgor", "NASI GORENG CAK BUD", "#7a2e62", "Beli nasi goreng"],
	[31.5, 8, "mie", "MIE AYAM PAKDE", "#d2601a", "Beli mie ayam"]]

var g: Node
var motor: Array = []
var penjual: Array = []
var klakson_tunggu = 0.0

func _init(game: Node) -> void:
	g = game

# ---------- pedagang ----------
func _orang(i: int, pos: Vector3, yaw: float) -> void:
	var p: Node3D = g._person(i)
	p.position = pos
	p.rotation.y = yaw
	g._animate(p, false, 0.0)
	penjual.append(p)

func pasang_pedagang() -> void:
	var bangku = g._mat("bangku", Color("#2f6fb5"))
	var kayu = g._mat("wood", Color("#b87a45"), "wood", 0.8)
	var urut = 0
	for d in PEDAGANG:
		var x: float = d[0]
		var z: float = d[1] * g.U + 0.28
		g._stall(x, z, urut)
		# spanduk kain
		g._box(Vector3(1.3, 0.3, 0.04), Vector3(x, 0.76, z + 0.36), g._mat("spanduk" + d[4], Color(d[4])))
		g._text(d[3], Vector3(x, 0.76, z + 0.39), 17, Color("#fff6c8"))
		# panci, toples, dan bangku pembeli
		g._cyl(0.2, 0.2, 0.3, Vector3(x - 0.3, 1.68, z), g._mat("panci", Color("#c9cdd1")), 10)
		for k in 3:
			g._cyl(0.08, 0.08, 0.2, Vector3(x + 0.05 + k * 0.2, 1.62, z + 0.1), g._mat("toples%d" % k, Color(["#e8a21e", "#c0392b", "#8a5a2b"][k])), 8)
		g._box(Vector3(0.9, 0.08, 0.28), Vector3(x - 1.45, 0.42, z + 0.15), kayu)
		for s in [-0.36, 0.36]:
			g._box(Vector3(0.07, 0.4, 0.24), Vector3(x - 1.45 + s, 0.2, z + 0.15), kayu)
		g._cyl(0.14, 0.18, 0.4, Vector3(x + 1.5, 0.2, z + 0.25), bangku, 8)
		_orang([0, 4, 2, 9, 8, 1][urut], Vector3(x + 0.98, 0, z), 0.0)
		g.spots.append({"pos": Vector3(x, 0, z + 1.1), "kind": "lapak", "menu": d[2], "label": d[5]})
		urut += 1
	# penjual untuk gerobak lama di tepi jalan raya
	for r in g.ROWS.size():
		_orang([9, 2, 0, 4][r], Vector3(26.85, 0, g.ROWS[r] * g.U + 0.28), 0.0)

# ---------- motor ----------
func _rangka(warna: Color) -> Node3D:
	var lama: Dictionary = g.tools
	g.tools = {}
	var cat = g._mat("motor" + warna.to_html(), warna)
	var hitam = g._mat("ban", Color("#17171a"))
	var krom = g._mat("krom", Color("#b9bec4"))
	for z in [-0.56, 0.58]:
		g._cyl(0.29, 0.29, 0.12, Vector3(0, 0.29, z), hitam, 14, Vector3(0, 0, PI / 2))
		g._cyl(0.15, 0.15, 0.14, Vector3(0, 0.29, z), krom, 10, Vector3(0, 0, PI / 2))
	g._box(Vector3(0.24, 0.24, 0.5), Vector3(0, 0.38, 0.02), hitam)          # mesin
	g._box(Vector3(0.3, 0.2, 0.72), Vector3(0, 0.6, -0.3), cat)              # bodi belakang
	g._box(Vector3(0.27, 0.09, 0.66), Vector3(0, 0.74, -0.24), hitam)        # jok
	g._box(Vector3(0.34, 0.52, 0.1), Vector3(0, 0.62, 0.42), cat, Vector3(-0.28, 0, 0))   # tameng depan
	g._box(Vector3(0.16, 0.07, 0.34), Vector3(0, 0.6, 0.62), cat)            # sepatbor
	g._box(Vector3(0.26, 0.17, 0.18), Vector3(0, 0.96, 0.4), cat)            # batok lampu
	g._box(Vector3(0.14, 0.09, 0.04), Vector3(0, 0.96, 0.5), g._mat("lampumotor", Color("#fff2b8")))
	g._box(Vector3(0.64, 0.045, 0.045), Vector3(0, 1.0, 0.35), hitam)        # setang
	g._box(Vector3(0.09, 0.06, 0.05), Vector3(0, 0.66, -0.68), g._mat("lamprem", Color("#d8201c")))
	g._cyl(0.055, 0.055, 0.6, Vector3(0.18, 0.33, -0.42), krom, 8, Vector3(PI / 2, 0, 0))   # knalpot
	for s in [-0.07, 0.07]:
		g._cyl(0.022, 0.022, 0.6, Vector3(s, 0.6, 0.5), krom, 6, Vector3(-0.3, 0, 0))
	var n = Node3D.new()
	g.add_child(n)
	for m in g.tools:
		var mi = MeshInstance3D.new()
		mi.mesh = g.tools[m].commit()
		mi.material_override = m
		n.add_child(mi)
	g.tools = lama
	return n

func _pengendara(i: int, helm: Color, jaket = null) -> Node3D:
	var p: Node3D = g._person(i)
	var sk: Skeleton3D = p.get_meta("sk")
	var side = p.global_transform.basis.x.normalized()
	for kaki in ["L", "R"]:
		g._bone(sk, "Bip01 %s Thigh" % kaki, [[side, -1.35]])
		g._bone(sk, "Bip01 %s Calf" % kaki, [[side, 1.3]])
		var atas = "Bip01 %s UpperArm" % kaki
		var bawah = "Bip01 %s Forearm" % kaki
		var luar = side * signf((g._at(sk, atas) - p.global_position).dot(side))
		g._aim(sk, atas, bawah, luar * 0.2 + Vector3.DOWN * 0.8 + Vector3.BACK * 0.55)
		g._aim(sk, bawah, "Bip01 %s Hand" % kaki, Vector3.DOWN * 0.15 + Vector3.BACK)
	g._bone(sk, "Bip01 Spine", [[side, 0.12]])
	var bola = SphereMesh.new()
	bola.radius = 0.125
	bola.height = 0.23
	bola.radial_segments = 12
	bola.rings = 6
	var mi = MeshInstance3D.new()
	mi.mesh = bola
	mi.material_override = g._mat("helm" + helm.to_html(), helm)
	g._on_head(sk, mi, Vector3(0, 0.13, -0.012))
	if jaket != null:
		for m: MeshInstance3D in p.find_children("*", "MeshInstance3D", true, false):
			if m == mi:
				continue
			for s in m.mesh.get_surface_count():
				var mat = m.get_surface_override_material(s)
				if mat and "body" in m.mesh.surface_get_material(s).resource_name:
					mat.albedo_color = jaket
	# dudukkan pinggul di atas jok
	p.position = Vector3(0, 0.84 - g._at(sk, "Bip01 L Thigh").y, -0.22)
	return p

func pasang_motor() -> void:
	# Indonesia berkendara di lajur kiri
	var rute = [
		[Vector3(23.25, 0, 8), Vector3(0, 0, 1)], [Vector3(21.75, 0, 62), Vector3(0, 0, -1)],
		[Vector3(2, 0, 18 * g.U + 1.05), Vector3(1, 0, 0)], [Vector3(40, 0, 18 * g.U + 1.95), Vector3(-1, 0, 0)],
		[Vector3(30, 0, 13 * g.U + 1.05), Vector3(1, 0, 0)], [Vector3(14, 0, 8 * g.U + 1.95), Vector3(-1, 0, 0)],
		[Vector3(36, 0, 3 * g.U + 1.05), Vector3(1, 0, 0)]]
	var warna = ["#c0392b", "#1f5fbf", "#1d1d1f", "#1d8a4a", "#d8d8d8", "#e08a1a", "#6a2f8f"]
	var orang = [9, 1, 2, 9, 5, 1, 2]
	for i in rute.size():
		var n = _rangka(Color(warna[i]))
		var ojol: bool = i % 3 == 0
		var p = _pengendara(orang[i], Color("#1d9b4b" if ojol else warna[(i + 2) % warna.size()]), Color("#4fe07a") if ojol else null)
		var at: Vector3 = p.position
		g.remove_child(p)
		n.add_child(p)
		p.position = at
		n.position = rute[i][0]
		var arah: Vector3 = rute[i][1]
		n.rotation.y = atan2(arah.x, arah.z)
		motor.append({"node": n, "arah": arah, "laju": 4.2 + (i % 3) * 0.7, "kini": 0.0})

# jarak benda di depan motor, atau besar sekali kalau tidak menghalangi
func _depan(m: Dictionary, p: Vector3) -> float:
	var rel: Vector3 = p - m.node.position
	var maju: float = rel.dot(m.arah)
	var samping: float = absf(rel.dot(Vector3(m.arah.z, 0, -m.arah.x)))
	return maju if maju > 0 and samping < 0.75 else 999.0

func jalan(dt: float) -> void:
	klakson_tunggu -= dt
	var dekat = 999.0
	for m in motor:
		var n: Node3D = m.node
		var jarak: float = _depan(m, g.player.position)
		if jarak < 3.0 and klakson_tunggu <= 0:
			klakson_tunggu = 2.5
			g._play("klakson")
		for lain in motor:
			if lain != m:
				jarak = minf(jarak, _depan(m, lain.node.position))
		var mau: float = m.laju * clampf((jarak - 1.3) / 2.2, 0.0, 1.0)
		m.kini = move_toward(m.kini, mau, dt * (14.0 if mau < m.kini else 3.0))
		n.position += m.arah * m.kini * dt
		if n.position.x > 62.0: n.position.x = -18.0
		elif n.position.x < -18.0: n.position.x = 62.0
		if n.position.z > 96.0: n.position.z = -28.0
		elif n.position.z < -28.0: n.position.z = 96.0
		var d: float = n.position.distance_to(g.player.position)
		n.visible = d < 28.0 * maxf(1.0, g.cam_zoom * 1.4)
		dekat = minf(dekat, d)
	for p: Node3D in penjual:
		p.visible = p.position.distance_to(g.player.position) < 24.0 * maxf(1.0, g.cam_zoom * 1.4)
	# suara mesin mengeras saat motor mendekat
	var s: AudioStreamPlayer = g.sounds.motor
	var keras = clampf(1.0 - dekat / 11.0, 0.0, 1.0)
	if keras > 0.02 and not g.muted:
		s.volume_db = linear_to_db(keras * 0.45)
		if not s.playing:
			s.play()
	else:
		s.stop()

# periksa otomatis: motor maju, dan berhenti kalau ada orang di depannya
func periksa() -> void:
	var m: Dictionary = motor[2]
	g.player.position = Vector3(0, 0, -20)
	var awal: Vector3 = m.node.position
	for i in 60:
		jalan(0.05)
	var maju: float = (m.node.position - awal).dot(m.arah)
	g.player.position = m.node.position + m.arah * 2.5
	for i in 60:
		jalan(0.05)
	var sisa: float = _depan(m, g.player.position)
	print("MOTOR %s maju=%.1f berhenti_di=%.2f laju=%.2f" % ["OK" if maju > 5.0 and m.kini < 0.2 and sisa > 0.6 else "SALAH", maju, sisa, m.kini])
