class_name PetaMini
extends Control
# Peta mini bulat ala game dunia terbuka: ikut berputar bersama kamera.

const R := 92.0
const SKALA := 3.3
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
	draw_circle(p, 9.5, Color(0, 0, 0, 0.85))
	draw_circle(p, 8.0, warna)
	draw_string(get_theme_default_font(), p + Vector2(-9, 5), huruf, HORIZONTAL_ALIGNMENT_CENTER, 18, 13, Color("#1b120a"))

func _draw() -> void:
	if game == null or game.player == null or game.G.S.is_empty():
		return
	var tengah = Vector2(R + 4, R + 4)
	draw_circle(tengah, R + 4, Color(0, 0, 0, 0.8))
	draw_circle(tengah, R, Color("#4d6b35"))
	_petak(Rect2(21, -40, 3, 143), Color("#8b8b92"))
	for row in game.ROWS:
		var z: float = row * game.U
		_petak(Rect2(-1, z - 1.5, 47, 1.5), Color("#c9bd9c"))
		_petak(Rect2(-20, z, 85, 3), Color("#8b8b92"))
	for r: Rect2 in game.walls:
		_petak(r, Color("#d9a066"))
	for sp in game.spots:
		var k = {"warung": ["W", "#ffb03a"], "rumah": ["R", "#6fe38a"], "masjid": ["M", "#7fe0d0"], "pos": ["P", "#c9a5ff"]}
		if k.has(sp.kind):
			_tanda(_tepi(_titik(sp.pos.x, sp.pos.z)), Color(k[sp.kind][1]), k[sp.kind][0])
		else:
			var p = _titik(sp.pos.x, sp.pos.z)
			if p.distance_to(tengah) < R - 8:
				draw_circle(p, 4.5, Color("#ff8fc4"))
	for i in game.marks.size():
		var m: Label3D = game.marks[i]
		if m.text == "":
			continue
		var d: Vector3 = game.doors[i]
		var tagih = m.text.begins_with("TAGIH")
		var cerita = m.text.ends_with("★")
		_tanda(_tepi(_titik(d.x, d.z)), Color("#6fe3ff") if cerita else (Color("#ff5a47") if tagih else Color("#ffd94a")), "★" if cerita else ("!" if tagih else "$"))
	# arah utara
	var utara = (_titik(game.player.position.x, game.player.position.z - 100) - tengah).normalized()
	_tanda(tengah + utara * (R - 2), Color.WHITE, "U")
	# pemain
	var ry: float = game.player.rotation.y
	var maju = (_titik(game.player.position.x + sin(ry), game.player.position.z + cos(ry)) - tengah).normalized()
	var samping = maju.orthogonal()
	var panah = PackedVector2Array([tengah + maju * 12, tengah - maju * 8 + samping * 8, tengah - maju * 3, tengah - maju * 8 - samping * 8])
	draw_colored_polygon(panah, Color.WHITE)
	panah.append(panah[0])
	draw_polyline(panah, Color.BLACK, 1.5, true)
	draw_arc(tengah, R, 0, TAU, 64, Color("#f2c14e"), 2.5, true)
