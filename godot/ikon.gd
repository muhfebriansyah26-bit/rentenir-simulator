class_name Ikon
extends Control
# Ikon digambar sendiri, supaya tajam di semua layar dan tidak bergantung pada font.

var nama = ""
var warna = Color.WHITE

func _init(n := "", c := Color.WHITE) -> void:
	nama = n
	warna = c
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	var u = minf(size.x, size.y) / 24.0
	draw_set_transform((size - Vector2(24, 24) * u) / 2.0, 0.0, Vector2(u, u))
	var c: Color = warna
	var w = 2.0
	var line = func(pts: Array): draw_polyline(PackedVector2Array(pts), c, w, true)
	var box = func(x, y, bw, bh): draw_rect(Rect2(x, y, bw, bh), c, false, w)
	var ring = func(x, y, r): draw_arc(Vector2(x, y), r, 0, TAU, 32, c, w, true)
	var dot = func(x, y, r): draw_circle(Vector2(x, y), r, c)
	match nama:
		"misi":
			ring.call(12, 12, 9)
			ring.call(12, 12, 5)
			dot.call(12, 12, 2)
		"hp":
			box.call(7, 3, 10, 18)
			line.call([Vector2(10.5, 18), Vector2(13.5, 18)])
		"toko":
			box.call(5, 9, 14, 12)
			draw_arc(Vector2(12, 9), 4.5, PI, TAU, 20, c, w, true)
		"gudang":
			box.call(4, 8, 16, 12)
			line.call([Vector2(3, 8), Vector2(12, 3), Vector2(21, 8)])
			line.call([Vector2(9, 13), Vector2(15, 13)])
		"menu":
			ring.call(12, 12, 4)
			for i in 8:
				var d = Vector2.from_angle(i * TAU / 8)
				draw_line(Vector2(12, 12) + d * 6.5, Vector2(12, 12) + d * 9.5, c, 3.0, true)
		"chat":
			box.call(4, 5, 16, 11)
			line.call([Vector2(8, 16), Vector2(7, 20), Vector2(12, 16)])
			for x in [8.5, 12.0, 15.5]:
				dot.call(x, 10.5, 1.1)
		"bank":
			line.call([Vector2(3, 9), Vector2(12, 3.5), Vector2(21, 9), Vector2(3, 9)])
			for x in [6.0, 10.0, 14.0, 18.0]:
				line.call([Vector2(x, 11), Vector2(x, 17)])
			line.call([Vector2(3, 20), Vector2(21, 20)])
		"anak":
			ring.call(9, 8, 3.5)
			draw_arc(Vector2(9, 20), 6.5, PI, TAU, 20, c, w, true)
			ring.call(17, 9, 2.5)
			draw_arc(Vector2(17, 19), 4.5, PI * 1.25, TAU, 12, c, w, true)
		"makan":
			draw_arc(Vector2(12, 12), 8, 0, PI, 24, c, w, true)
			line.call([Vector2(3, 12), Vector2(21, 12)])
			for x in [8.0, 12.0, 16.0]:
				line.call([Vector2(x, 9), Vector2(x + 1.5, 6.5), Vector2(x, 4)])
		"kerja":
			box.call(4, 8, 16, 12)
			line.call([Vector2(9, 8), Vector2(9, 4), Vector2(15, 4), Vector2(15, 8)])
			line.call([Vector2(4, 13), Vector2(20, 13)])
		"kabar":
			box.call(5, 4, 14, 16)
			for y in [9.0, 12.5, 16.0]:
				line.call([Vector2(8, y), Vector2(16, y)])
		"kembali":
			line.call([Vector2(15, 5), Vector2(8, 12), Vector2(15, 19)])
		"rumah":
			line.call([Vector2(3, 12), Vector2(12, 4), Vector2(21, 12)])
			box.call(6, 12, 12, 8)
		"tutup":
			line.call([Vector2(6, 6), Vector2(18, 18)])
			line.call([Vector2(18, 6), Vector2(6, 18)])
		"tambah":
			line.call([Vector2(5, 12), Vector2(19, 12)])
			line.call([Vector2(12, 5), Vector2(12, 19)])
		"kurang":
			line.call([Vector2(5, 12), Vector2(19, 12)])
		"putar_kiri", "putar_kanan":
			var f = 1.0 if nama == "putar_kanan" else -1.0
			draw_arc(Vector2(12, 12), 7.5, -PI / 2 + 0.5 * f, -PI / 2 + (TAU - 0.9) * f, 32, c, w, true)
			var tip = Vector2(12, 12) + Vector2.from_angle(-PI / 2 + 0.5 * f) * 7.5
			line.call([tip + Vector2(5 * f, -1), tip, tip + Vector2(1 * f, -5)])
		"energi":
			draw_colored_polygon(PackedVector2Array([Vector2(14, 2), Vector2(5, 13), Vector2(11, 13), Vector2(9, 22), Vector2(19, 10), Vector2(13, 10)]), c)
		"nama":
			var pts = PackedVector2Array()
			for i in 10:
				pts.append(Vector2(12, 12.5) + Vector2.from_angle(-PI / 2 + i * TAU / 10) * (10.0 if i % 2 == 0 else 4.4))
			draw_colored_polygon(pts, c)
		"polisi":
			draw_colored_polygon(PackedVector2Array([Vector2(4, 5), Vector2(12, 2), Vector2(20, 5), Vector2(18, 16), Vector2(12, 22), Vector2(6, 16)]), c)
		"dosa":
			draw_colored_polygon(PackedVector2Array([Vector2(13, 2), Vector2(18, 11), Vector2(19, 16), Vector2(16, 21), Vector2(12, 22), Vector2(7, 20), Vector2(5, 15), Vector2(8, 9), Vector2(10, 12)]), c)
