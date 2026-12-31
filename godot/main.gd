extends Node3D
# Uji coba 2: satu kampung yang bisa dijelajahi, untuk mengukur kelancaran di HP.
# Tata letak sama dengan versi lama (petak 3 m, lebar 15, panjang 21).

const U := 3.0
const ROWS := [3, 8, 13, 18]
const HOUSE_X := [1, 4, 9, 12]
const PEOPLE := ["Male_Adult_12", "Female_Adult_05", "Female_Adult_14", "Construction_Male_01", "Delivery_Male_01", "Business_Male_01", "Female_Adult_01", "Female_Adult_09", "Business_Female_02", "Construction_Male_02"]

var mats := {}
var tools := {}
var walls: Array[Rect2] = []
var rng := RandomNumberGenerator.new()
var cam: Camera3D
var sun: DirectionalLight3D
var player: Node3D
var walkers: Array = []
var joy_id := -1
var joy_from := Vector2.ZERO
var joy := Vector2.ZERO
var joy_base: Panel
var joy_knob: Panel
var info: Label
var clock := 0.0
var near_cam := false

func _ready() -> void:
	rng.seed = 7
	_environment()
	_ground()
	for row in ROWS:
		for i in HOUSE_X.size():
			_house((HOUSE_X[i] + 0.5) * U, row * U - 0.8, row + i)
		_stall(7.0 * U - 1.0, row * U - 0.6, row)
		for x in [0.4, 6.4, 8.4, 14.5]:
			_palm(x * U, (row - 1.0) * U)
	for i in 260:
		var p := Vector2(rng.randf_range(-8, 53), rng.randf_range(-6, 68))
		if _on_grass(p):
			_bush(p.x, p.y)
	_flush()
	player = _person(0)
	player.position = Vector3(17.0, 0, 40.6)
	for i in 9:
		var w := _person(1 + i % (PEOPLE.size() - 1))
		var row: int = ROWS[i % ROWS.size()]
		var z := row * U + (0.7 if i % 2 == 0 else 2.3)
		w.position = Vector3(rng.randf_range(2, 42), 0, z)
		walkers.append({"node": w, "dir": 1.0 if i % 2 == 0 else -1.0, "speed": rng.randf_range(0.8, 1.3), "phase": rng.randf() * TAU})
	cam = Camera3D.new()
	cam.fov = 31
	cam.far = 160
	add_child(cam)
	_camera()
	_hud()
	if OS.get_environment("RS_SHOT") != "":
		_shot()

func _shot() -> void:
	for i in 90:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(OS.get_environment("RS_SHOT"))
	print("draw_calls=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " primitives=", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	# gambar kedua: karakter dari dekat
	near_cam = true
	var yaw := -0.76
	var right := Vector3(cos(yaw), 0, -sin(yaw))
	var back := Vector3(sin(yaw), 0, cos(yaw))
	for i in walkers.size():
		var n: Node3D = walkers[i].node
		n.position = player.position + right * (i % 5 - 2) * 0.85 - back * (0.3 + 1.1 * floorf(i / 5.0))
		walkers[i].pose = true
	for i in 60:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(OS.get_environment("RS_SHOT").replace(".png", "_dekat.png"))
	get_tree().quit()

func _environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#bfe8ff")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#cfe0f5")
	env.ambient_light_energy = 0.55
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.light_color = Color("#ffe6bd")
	sun.light_energy = 1.05
	sun.rotation_degrees = Vector3(-52, 38, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 45.0
	add_child(sun)

func _mat(key: String, color := Color.WHITE, tex := "", scale := 1.0) -> StandardMaterial3D:
	if not mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = 1.0
		m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		if tex != "":
			m.albedo_texture = load("res://tex/%s.png" % tex)
			m.uv1_triplanar = true
			m.uv1_world_triplanar = true
			m.uv1_scale = Vector3.ONE * scale
			m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		mats[key] = m
	return mats[key]

# semua benda diam dengan material sama digabung menjadi satu mesh (hemat perintah gambar)
func _add(mesh: Mesh, m: Material, at: Transform3D) -> void:
	if not tools.has(m):
		var st := SurfaceTool.new()
		tools[m] = st
	tools[m].append_from(mesh, 0, at)

func _flush() -> void:
	for m in tools:
		var node := MeshInstance3D.new()
		node.mesh = tools[m].commit()
		node.material_override = m
		add_child(node)
	tools.clear()

func _box(size: Vector3, pos: Vector3, m: Material, rot := Vector3.ZERO) -> void:
	var b := BoxMesh.new()
	b.size = size
	_add(b, m, Transform3D(Basis.from_euler(rot), pos))

func _cyl(top: float, bottom: float, h: float, pos: Vector3, m: Material, sides := 8, rot := Vector3.ZERO) -> void:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = sides
	c.rings = 1
	_add(c, m, Transform3D(Basis.from_euler(rot), pos))

func _plane(x0: float, z0: float, x1: float, z1: float, y: float, m: Material) -> void:
	var p := PlaneMesh.new()
	p.size = Vector2(x1 - x0, z1 - z0)
	_add(p, m, Transform3D(Basis(), Vector3((x0 + x1) / 2, y, (z0 + z1) / 2)))

func _on_grass(p: Vector2) -> bool:
	if p.x > 20.0 and p.x < 25.0:
		return false
	for row in ROWS:
		if p.y > row * U - 4.5 and p.y < row * U + 4.0 and p.x > -1 and p.x < 46:
			return false
	return true

func _ground() -> void:
	var grass := _mat("grass", Color.WHITE, "grass", 0.22)
	var road := _mat("asphalt", Color.WHITE, "asphalt", 0.25)
	var walk := _mat("paving", Color.WHITE, "paving", 0.5)
	var white := _mat("white", Color("#efe9d8"))
	_plane(-40, -40, 85, 103, 0.0, grass)
	_plane(21, -40, 24, 103, 0.012, road)
	for row in ROWS:
		var z: float = row * U
		_plane(-20, z, 65, z + 3, 0.02, road)
		_plane(-1, z - 1.5, 21, z, 0.03, walk)
		_plane(24, z - 1.5, 46, z, 0.03, walk)
		for i in 30:
			_box(Vector3(0.9, 0.01, 0.09), Vector3(-18.0 + i * 3.0, 0.03, z + 1.5), white)
	for i in 40:
		_box(Vector3(0.09, 0.01, 0.9), Vector3(22.5, 0.022, -30.0 + i * 3.0), white)

func _roof(cx: float, cz: float, w: float, d: float, base: float, rise: float, m: Material, wall: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [-1.0, 1.0]:
		var e: float = side * d / 2.0
		var a := Vector3(-w / 2, 0, e)
		var b := Vector3(w / 2, 0, e)
		var c := Vector3(w / 2, rise, 0)
		var f := Vector3(-w / 2, rise, 0)
		var n := Vector3(0, d / 2.0, side * rise).normalized()
		var quad := [a, c, b, a, f, c] if side > 0 else [a, b, c, a, c, f]
		for v in quad:
			st.set_normal(n)
			st.set_uv(Vector2(v.x * 0.55, (rise - v.y) * 1.1))
			st.add_vertex(v)
	var mesh := st.commit()
	_add(mesh, m, Transform3D(Basis(), Vector3(cx, base, cz)))
	for side in [-1.0, 1.0]:
		var g := SurfaceTool.new()
		g.begin(Mesh.PRIMITIVE_TRIANGLES)
		var x: float = side * (w / 2.0 - 0.22)
		var tri := [Vector3(x, 0, -d / 2 + 0.3), Vector3(x, rise - 0.12, 0), Vector3(x, 0, d / 2 - 0.3)]
		if side > 0:
			tri.reverse()
		for v in tri:
			g.set_normal(Vector3(side, 0, 0))
			g.set_uv(Vector2.ZERO)
			g.add_vertex(v)
		_add(g.commit(), wall, Transform3D(Basis(), Vector3(cx, base, cz)))
	# bubungan
	_box(Vector3(w + 0.05, 0.12, 0.2), Vector3(cx, base + rise, cz), _mat("ridge", Color("#b4431f")))

func _house(cx: float, front: float, n: int) -> void:
	var colors := ["#f6dfae", "#f3ead2", "#cfe6d0", "#f4c9a0", "#d8e2f0"]
	var key: String = colors[n % colors.size()]
	var wall := _mat("wall" + key, Color(key), "plaster", 0.4)
	var brick := _mat("brick", Color.WHITE, "brick", 0.6)
	var wood := _mat("wood", Color("#b87a45"), "wood", 0.8)
	var roof: StandardMaterial3D
	if n % 4 == 3:
		roof = _mat("zinc", Color.WHITE, "zinc", 0.8)
		roof.uv1_triplanar = false
		roof.cull_mode = BaseMaterial3D.CULL_DISABLED
	else:
		roof = _mat("roof", Color.WHITE, "roof", 1.0)
		roof.uv1_triplanar = false
		roof.uv1_world_triplanar = false
		roof.cull_mode = BaseMaterial3D.CULL_DISABLED
	var h := 2.4 + (n % 3) * 0.3
	var cz := front - 1.6
	_box(Vector3(2.8, h, 3.0), Vector3(cx, h / 2, cz), brick if n % 5 == 1 else wall)
	_box(Vector3(2.9, 0.3, 3.1), Vector3(cx, 0.15, cz), _mat("base", Color("#8a8278")))
	_roof(cx, cz, 3.3, 4.1, h, 1.15, roof, wall)
	var f := front - 0.08
	_box(Vector3(0.85, 1.85, 0.08), Vector3(cx - 0.55, 0.92, f), wood)
	_box(Vector3(1.0, 0.85, 0.08), Vector3(cx + 0.65, 1.35, f), _mat("frame", Color("#1f5f8b")))
	_box(Vector3(0.82, 0.68, 0.1), Vector3(cx + 0.65, 1.35, f), _mat("glass", Color("#35586b")))
	for i in 3:
		_box(Vector3(0.05, 0.68, 0.12), Vector3(cx + 0.4 + i * 0.25, 1.35, f), _mat("frame", Color.WHITE))
	# teras dan kanopi
	_box(Vector3(2.8, 0.12, 0.9), Vector3(cx, 0.06, front + 0.3), _mat("tile", Color("#e8dcc4"), "paving", 0.8))
	_box(Vector3(2.9, 0.06, 1.0), Vector3(cx, 2.18, front + 0.32), _mat("awning", Color("#c9d0d3"), "zinc", 1.2), Vector3(0.24, 0, 0))
	for s in [-1.3, 1.3]:
		_box(Vector3(0.1, 2.1, 0.1), Vector3(cx + s, 1.05, front + 0.72), _mat("post", Color("#f1e7d0")))
	# pagar
	var fz := front + 0.78
	for i in 8:
		var x := cx - 1.35 + i * 0.16
		_box(Vector3(0.06, 0.55, 0.05), Vector3(x, 0.32, fz), wood)
		_box(Vector3(0.06, 0.55, 0.05), Vector3(x + 1.58, 0.32, fz), wood)
	for s in [-1.45, 0.0, 1.45]:
		_box(Vector3(0.16, 0.75, 0.16), Vector3(cx + s, 0.37, fz), _mat("post", Color.WHITE))
	walls.append(Rect2(cx - 1.55, cz - 1.55, 3.1, 3.1))

func _leaves(p: Vector3, r: float, key: String, color: String) -> void:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 1.5
	s.radial_segments = 7
	s.rings = 4
	_add(s, _mat(key, Color(color), "grass", 1.4), Transform3D(Basis.from_euler(Vector3(0, rng.randf() * TAU, 0)), p))

func _bush(x: float, z: float) -> void:
	_leaves(Vector3(x, 0.2, z), rng.randf_range(0.3, 0.55), "leaf", "#d6ff9a")
	if rng.randf() < 0.3:
		_leaves(Vector3(x + 0.25, 0.45, z), 0.13, "flower", "#ff6a6a")

func _palm(x: float, z: float) -> void:
	_cyl(0.09, 0.15, 2.4, Vector3(x, 1.2, z), _mat("trunk", Color("#8a6a3c"), "wood", 1.0))
	var m := _mat("palm", Color("#4f9e2f"))
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	for i in 7:
		var a := TAU * i / 7.0 + rng.randf() * 0.4
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var out := Vector3(cos(a), 0, sin(a))
		var side := out.cross(Vector3.UP) * 0.34
		var mid := out * 0.8 + Vector3.UP * 0.35
		for v in [Vector3.ZERO, mid + side, out * 1.7 - Vector3.UP * 0.2, Vector3.ZERO, out * 1.7 - Vector3.UP * 0.2, mid - side]:
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2.ZERO)
			st.add_vertex(v)
		_add(st.commit(), m, Transform3D(Basis(), Vector3(x, 2.4, z)))

func _stall(x: float, z: float, n: int) -> void:
	var paint := _mat("cart", Color("#e8641e"))
	var dark := _mat("wheel", Color("#26211d"))
	_box(Vector3(1.2, 0.55, 0.65), Vector3(x, 0.75, z), paint)
	_box(Vector3(1.1, 0.5, 0.55), Vector3(x, 1.28, z), _mat("glass2", Color("#cfe9ee")))
	_box(Vector3(1.35, 0.1, 0.8), Vector3(x, 1.85, z), paint)
	for s in [-0.58, 0.58]:
		_box(Vector3(0.05, 0.8, 0.05), Vector3(x + s, 1.45, z + 0.3), dark)
		_cyl(0.3, 0.3, 0.09, Vector3(x + s * 0.8, 0.3, z + 0.36), dark, 12, Vector3(PI / 2, 0, 0))
	var umb := _mat("umb%d" % (n % 2), Color("#d8262c" if n % 2 == 0 else "#17877f"))
	_cyl(0.03, 0.9, 0.42, Vector3(x - 1.2, 2.15, z), umb, 10)
	_cyl(0.03, 0.03, 2.0, Vector3(x - 1.2, 1.0, z), dark, 5)
	walls.append(Rect2(x - 0.75, z - 0.45, 1.5, 0.9))

func _person(i: int) -> Node3D:
	var name_: String = PEOPLE[i]
	var holder := Node3D.new()
	add_child(holder)
	var model: Node3D = load("res://h/%s/m.glb" % name_).instantiate()
	holder.add_child(model)
	var files := DirAccess.get_files_at("res://h/%s" % name_)
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(s)
			var part := src.resource_name if src else ""
			var m := StandardMaterial3D.new()
			m.roughness = 0.62 if "head" in part else 0.8
			m.metallic_specular = 0.25
			m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			var names := {}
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
	var h := absf(_at(sk, "Bip01 Head").y - _at(sk, "Bip01 L Foot").y)
	if h > 0.001:
		model.scale *= 1.52 / h
	holder.set_meta("sk", sk)
	return holder

func _find(sk: Skeleton3D, name_: String) -> int:
	var b := sk.find_bone(name_)
	return b if b >= 0 else sk.find_bone(name_.replace(" ", "_"))

func _at(sk: Skeleton3D, name_: String) -> Vector3:
	return sk.global_transform * sk.get_bone_global_pose(_find(sk, name_)).origin

# arahkan tulang supaya anaknya menunjuk ke arah tertentu, apa pun pose bawaannya
func _aim(sk: Skeleton3D, name_: String, child: String, dir: Vector3) -> void:
	var b := _find(sk, name_)
	if b < 0 or _find(sk, child) < 0:
		return
	var rest := sk.get_bone_rest(b).basis.get_rotation_quaternion()
	sk.set_bone_pose_rotation(b, rest)
	var now := (_at(sk, child) - _at(sk, name_)).normalized()
	var parent := sk.get_bone_parent(b)
	var basis_ := sk.global_transform.basis.orthonormalized()
	if parent >= 0:
		basis_ = basis_ * sk.get_bone_global_pose(parent).basis.orthonormalized()
	var pq := basis_.get_rotation_quaternion()
	sk.set_bone_pose_rotation(b, pq.inverse() * Quaternion(now, dir.normalized()) * pq * rest)

# putar tulang terhadap sumbu badan, dihitung dari pose induknya saat ini
func _bone(sk: Skeleton3D, name_: String, turns: Array) -> void:
	var b := sk.find_bone(name_)
	if b < 0:
		b = sk.find_bone(name_.replace(" ", "_"))
	if b < 0:
		return
	var parent := sk.get_bone_parent(b)
	var basis_ := sk.global_transform.basis.orthonormalized()
	if parent >= 0:
		basis_ = basis_ * sk.get_bone_global_pose(parent).basis.orthonormalized()
	var q := sk.get_bone_rest(b).basis.get_rotation_quaternion()
	for turn in turns:
		var axis: Vector3 = (basis_.inverse() * (turn[0] as Vector3)).normalized()
		q = Quaternion(axis, turn[1]) * q
	sk.set_bone_pose_rotation(b, q)

func _animate(p: Node3D, moving: bool, phase: float) -> void:
	var sk: Skeleton3D = p.get_meta("sk")
	var side := p.global_transform.basis.x.normalized()
	var fwd := p.global_transform.basis.z.normalized()
	var up := Vector3.UP
	var go := 1.0 if moving else 0.0
	var s := sin(phase) * go
	var t: float = clock + p.get_index() * 1.7
	var breathe := sin(t * 1.7) * 0.015
	p.position.y = absf(cos(phase)) * 0.035 * go
	_bone(sk, "Bip01 Spine", [[side, 0.05 * go + breathe], [up, s * 0.06]])
	_bone(sk, "Bip01 Spine2", [[up, -s * 0.09], [side, breathe]])
	_bone(sk, "Bip01 Head", [[up, sin(t * 0.43) * 0.3 * (1.0 - go)], [side, sin(t * 0.71) * 0.04]])
	for limb in [["L", 1.0], ["R", -1.0]]:
		var n: String = limb[0]
		var k: float = limb[1]
		var hip: float = -s * k * 0.42
		var knee: float = (0.08 + maxf(0.0, -cos(phase) * k) * 0.95) * go
		_bone(sk, "Bip01 %s Thigh" % n, [[side, hip]])
		_bone(sk, "Bip01 %s Calf" % n, [[side, knee]])
		_bone(sk, "Bip01 %s Foot" % n, [[side, -(hip + knee) * 0.6 * go]])
		var upper := "Bip01 %s UpperArm" % n
		var fore := "Bip01 %s Forearm" % n
		var out := side * signf((_at(sk, upper) - p.global_position).dot(side))
		var swing := -s * k
		_aim(sk, upper, fore, out * 0.16 + Vector3.DOWN + fwd * (swing * 0.35 + breathe))
		_aim(sk, fore, "Bip01 %s Hand" % n, out * 0.06 + Vector3.DOWN + fwd * (0.16 + maxf(0.0, swing) * 0.45))

func _blocked(p: Vector3) -> bool:
	for r in walls:
		if r.grow(0.25).has_point(Vector2(p.x, p.z)):
			return true
	return p.x < -2 or p.x > 47 or p.z < -2 or p.z > 66

func _camera() -> void:
	var yaw := -0.76
	var back := Vector3(sin(yaw), 0, cos(yaw))
	var far_ := Vector2(5.2, 3.4) if near_cam else Vector2(12.5, 16.0)
	cam.position = player.position + back * far_.x + Vector3.UP * far_.y
	cam.look_at(player.position + Vector3.UP * (1.0 if near_cam else 0.6))

func _hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	info = Label.new()
	info.position = Vector2(24, 16)
	info.add_theme_font_size_override("font_size", 30)
	info.add_theme_color_override("font_outline_color", Color.BLACK)
	info.add_theme_constant_override("outline_size", 8)
	layer.add_child(info)
	var b := Button.new()
	b.text = "  Bayangan: NYALA  "
	b.add_theme_font_size_override("font_size", 28)
	b.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	b.position = Vector2(-330, 16)
	b.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	b.pressed.connect(func():
		sun.shadow_enabled = not sun.shadow_enabled
		b.text = "  Bayangan: %s  " % ("NYALA" if sun.shadow_enabled else "MATI"))
	layer.add_child(b)
	var c := Button.new()
	c.text = "  Kamera dekat  "
	c.add_theme_font_size_override("font_size", 28)
	c.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	c.position = Vector2(-330, 90)
	c.pressed.connect(func(): near_cam = not near_cam)
	layer.add_child(c)
	joy_base = _circle(150, Color(1, 1, 1, 0.22))
	joy_knob = _circle(70, Color(1, 1, 1, 0.85))
	layer.add_child(joy_base)
	layer.add_child(joy_knob)
	_joy_show(Vector2(150, get_viewport().get_visible_rect().size.y - 150))

func _circle(d: float, c: Color) -> Panel:
	var p := Panel.new()
	p.size = Vector2(d, d)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(int(d / 2))
	p.add_theme_stylebox_override("panel", s)
	return p

func _joy_show(at: Vector2) -> void:
	joy_base.position = at - joy_base.size / 2
	joy_knob.position = at + joy * 55.0 - joy_knob.size / 2

func _unhandled_input(e: InputEvent) -> void:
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

func _process(dt: float) -> void:
	clock += dt
	var dir := joy + Vector2(Input.get_axis("ui_left", "ui_right"), Input.get_axis("ui_up", "ui_down"))
	dir = dir.limit_length(1.0)
	var moving := dir.length() > 0.12
	if moving:
		var step := Vector3(dir.x, 0, dir.y).rotated(Vector3.UP, -0.76) * 3.4 * dt
		var nx := player.position + Vector3(step.x, 0, 0)
		if not _blocked(nx):
			player.position = nx
		var nz := player.position + Vector3(0, 0, step.z)
		if not _blocked(nz):
			player.position = nz
		player.rotation.y = lerp_angle(player.rotation.y, atan2(step.x, step.z), 1.0 - exp(-10.0 * dt))
	_animate(player, moving, clock * 8.0)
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
		n.visible = n.position.distance_to(player.position) < 24.0
		if n.visible:
			_animate(n, true, clock * 6.5 * w.speed + w.phase)
	_camera()
	info.text = "Uji coba Godot 2\nFPS: %d" % Engine.get_frames_per_second()
