class_name PetaMini
extends Control
# Peta mini bulat ala game dunia terbuka: ikut berputar bersama kamera.

const R := 72.0
const SKALA := 2.8
var game: Node
var lingkaran = PackedVector2Array()

func _init(g: Node) -> void:
	game = g
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(R * 2 + 8, R * 2 + 8)
	for i in 48:
		lingkaran.append(Vector2(R + 4, R + 4) + Vector2.from_angle(i * TAU / 48) * R)

func _process(_dt: float) -> void:
	queue_redraw()

func _titik(x: float, z: float) -> Vector2:
	var rel = Vector2(x - game.player.position.x, z - game.player.position.z)
	var yaw: float = game.cam_yaw
	return Vector2(R + 4, R + 4) + Vector2(rel.dot(Vector2(cos(yaw), -sin(yaw))), rel.dot(Vector2(sin(yaw), cos(yaw)))) * SKALA

func _petak(r: Rect2, c: Color) -> void:
	var poli = PackedVector2Array([_titik(r.position.x, r.position.y), _titik(r.end.x, r.position.y), _titik(r.end.x, r.end.y), _titik(r.position.x, r.end.y)])
	for p in Geometry2D.intersect_polygons(poli, lingkaran):
		if p.size() >= 3 and not Geometry2D.triangulate_polygon(p).is_empty():
			draw_colored_polygon(p, c)

# ikon tujuan yang jauh ditempel di tepi peta
func _tepi(p: Vector2) -> Vector2:
	var tengah = Vector2(R + 4, R + 4)
	return tengah + (p - tengah).limit_length(R - 10)

func _tanda(p: Vector2, warna: Color, huruf: String) -> void:
	draw_rect(Rect2(p - Vector2(9, 9), Vector2(18, 18)), Color.BLACK)
	draw_rect(Rect2(p - Vector2(7, 7), Vector2(14, 14)), warna)
	draw_string(get_theme_default_font(), p + Vector2(-9, 5), huruf, HORIZONTAL_ALIGNMENT_CENTER, 18, 13, Color.BLACK)

func _draw() -> void:
	if game == null or game.player == null or game.G.S.is_empty():
		return
	var tengah = Vector2(R + 4, R + 4)
	draw_circle(tengah, R + 4, Color.BLACK)
	draw_circle(tengah, R, Color("#858a6c"))          # tanah
	for sisi in [[-16.0, 13.0], [48.0, 13.0]]:
		_petak(Rect2(sisi[0], -2, sisi[1], 66), Color("#6f8c99"))   # sawah berair
	for row in game.ROWS:
		_petak(Rect2(-1, row * game.U - 5.0, 47, 5.0), Color("#a39d88"))   # pekarangan
	for r: Rect2 in game.walls:
		_petak(r, Color("#5f5b50"))
		_petak(r.grow(-0.35), Color("#77725f"))
	for r: Rect2 in game.air:
		_petak(r, Color("#4f8fb5"))
	# jalan: tepi terang lalu aspal gelap
	var jalan_: Array[Rect2] = [Rect2(21, -40, 3, 143)]
	for row in game.ROWS:
		jalan_.append(Rect2(-20, row * game.U, 85, 3))
	for r in jalan_:
		_petak(r.grow(0.3), Color("#c4c0ae"))
	for r in jalan_:
		_petak(r, Color("#47484a"))
	# garis GPS ke tempat kerja yang dipilih
	var tuju: String = game.tujuan_aktif()
	if tuju != "":
		var garis = PackedVector2Array()
		for p in game.rute(game.player.position, game.LOKASI[tuju]):
			garis.append(_titik(p.x, p.z))
		for bagian in Geometry2D.intersect_polyline_with_polygon(garis, lingkaran):
			if bagian.size() >= 2:
				draw_polyline(bagian, Color("#d63bd0"), 4.5, true)
	for sp in game.spots:
		if sp.kind == "kerja":
			var j: Dictionary = game.G.job(sp.job)
			var buka: bool = game.G.S.time >= j.dari and game.G.S.time < j.sampai and not game.G.S.used.has("job" + sp.job)
			if tuju == sp.job:
				_tanda(_tepi(_titik(sp.pos.x, sp.pos.z)), Color("#ffc61e"), "K")
			elif buka and _titik(sp.pos.x, sp.pos.z).distance_to(tengah) < R - 8:
				_tanda(_titik(sp.pos.x, sp.pos.z), Color("#ffc61e"), "K")
			continue
		var k = {"warung": ["W", "#e8a33d"], "rumah": ["R", "#4fbf5f"], "masjid": ["M", "#e9e9e2"], "pos": ["P", "#7ea6d8"]}
		if k.has(sp.kind):
			_tanda(_tepi(_titik(sp.pos.x, sp.pos.z)), Color(k[sp.kind][1]), k[sp.kind][0])
		else:
			var p = _titik(sp.pos.x, sp.pos.z)
			if p.distance_to(tengah) < R - 8:
				draw_rect(Rect2(p - Vector2(5, 5), Vector2(10, 10)), Color.BLACK)
				draw_rect(Rect2(p - Vector2(3.5, 3.5), Vector2(7, 7)), Color("#e0742c"))
	for i in game.marks.size():
		var m: Label3D = game.marks[i]
		if m.text == "":
			continue
		var d: Vector3 = game.doors[i]
		var tagih = m.text.begins_with("TAGIH")
		var cerita = m.text.ends_with("★")
		_tanda(_tepi(_titik(d.x, d.z)), Color("#f2d33c") if cerita else (Color("#d6322b") if tagih else Color("#4fbf5f")), "?" if cerita else ("!" if tagih else "$"))
	# arah utara
	var utara = (_titik(game.player.position.x, game.player.position.z - 100) - tengah).normalized()
	var n_at = tengah + utara * (R - 1)
	draw_circle(n_at, 10, Color.BLACK)
	draw_string(get_theme_default_font(), n_at + Vector2(-9, 5), "N", HORIZONTAL_ALIGNMENT_CENTER, 18, 15, Color.WHITE)
	# pemain
	var ry: float = game.player.rotation.y
	var maju = (_titik(game.player.position.x + sin(ry), game.player.position.z + cos(ry)) - tengah).normalized()
	var samping = maju.orthogonal()
	var panah = PackedVector2Array([tengah + maju * 12, tengah - maju * 8 + samping * 8, tengah - maju * 3, tengah - maju * 8 - samping * 8])
	draw_colored_polygon(panah, Color.WHITE)
	panah.append(panah[0])
	draw_polyline(panah, Color.BLACK, 2.0, true)
	draw_arc(tengah, R + 1, 0, TAU, 64, Color.BLACK, 5.0, true)
