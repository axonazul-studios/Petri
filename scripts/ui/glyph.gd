class_name Glyph
extends Control
## Íconos dibujados con trazos (contorno uniforme, estilo moderno).

var kind: String = "placa":
	set(v):
		kind = v
		queue_redraw()


static func make(k: String, px: float) -> Glyph:
	var g: Glyph = Glyph.new()
	g.kind = k
	g.custom_minimum_size = Vector2(px, px)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return g


func _draw() -> void:
	var s: float = minf(size.x, size.y)
	var c: Vector2 = size * 0.5
	var lw: float = maxf(2.0, s * 0.07)
	var ln: Color = Pal.LINE
	match kind:
		"nutrientes":
			var pts: PackedVector2Array = PackedVector2Array()
			pts.append(c + Vector2(0, -0.44 * s))
			var cc: Vector2 = c + Vector2(0, 0.1 * s)
			for i: int in 21:
				var a: float = -PI / 3.0 + (PI * 5.0 / 3.0) * float(i) / 20.0
				pts.append(cc + Vector2(cos(a), sin(a)) * 0.3 * s)
			draw_colored_polygon(pts, Pal.AMBER)
			pts.append(pts[0])
			draw_polyline(pts, ln, lw, true)
		"ambiente":
			var stem: Rect2 = Rect2(c + Vector2(-0.09 * s, -0.42 * s), Vector2(0.18 * s, 0.55 * s))
			draw_rect(stem, Pal.CARD)
			draw_rect(Rect2(stem.position + Vector2(0, stem.size.y * 0.5), Vector2(stem.size.x, stem.size.y * 0.5)), Pal.AMBER)
			draw_rect(stem, ln, false, lw)
			draw_circle(c + Vector2(0, 0.24 * s), 0.17 * s, Pal.AMBER)
			draw_arc(c + Vector2(0, 0.24 * s), 0.17 * s, 0, TAU, 24, ln, lw, true)
		"limpieza":
			var star: PackedVector2Array = PackedVector2Array()
			for i: int in 8:
				var a: float = -PI / 2.0 + TAU * float(i) / 8.0
				var r: float = 0.44 * s if i % 2 == 0 else 0.14 * s
				star.append(c + Vector2(cos(a), sin(a)) * r)
			draw_colored_polygon(star, Pal.WATER)
			star.append(star[0])
			draw_polyline(star, ln, lw, true)
		"vinculo":
			for dx: float in [-0.14, 0.14]:
				draw_circle(c + Vector2(dx * s, 0), 0.25 * s, Pal.MINT)
			for dx: float in [-0.14, 0.14]:
				draw_arc(c + Vector2(dx * s, 0), 0.25 * s, 0, TAU, 28, ln, lw, true)
		"creditos":
			var hexa: PackedVector2Array = PackedVector2Array()
			for i: int in 6:
				var a: float = PI / 6.0 + TAU * float(i) / 6.0
				hexa.append(c + Vector2(cos(a), sin(a)) * 0.42 * s)
			draw_colored_polygon(hexa, Pal.AMBER)
			hexa.append(hexa[0])
			draw_polyline(hexa, ln, lw, true)
			draw_circle(c, 0.12 * s, Pal.CARD)
			draw_arc(c, 0.12 * s, 0, TAU, 18, ln, lw * 0.7, true)
		"placa":
			draw_circle(c, 0.44 * s, Pal.GLASS)
			draw_circle(c, 0.34 * s, Color("#E6D3A3"))
			draw_arc(c, 0.44 * s, 0, TAU, 32, ln, lw, true)
			draw_circle(c + Vector2(-0.1, -0.08) * s, 0.08 * s, Color.WHITE)
			draw_circle(c + Vector2(0.12, 0.08) * s, 0.06 * s, Color.WHITE)
		"microscopio":
			draw_line(c + Vector2(-0.32, 0.4) * s, c + Vector2(0.32, 0.4) * s, ln, lw * 1.4, true)
			draw_line(c + Vector2(0.15, 0.4) * s, c + Vector2(0.15, -0.05) * s, ln, lw, true)
			draw_arc(c + Vector2(0.0, -0.05) * s, 0.15 * s, -PI / 2.0, PI / 2.0, 10, ln, lw, true)
			draw_line(c + Vector2(-0.22, -0.42) * s, c + Vector2(0.02, 0.1) * s, ln, lw * 2.2, true)
			draw_line(c + Vector2(-0.3, 0.12) * s, c + Vector2(0.1, 0.12) * s, Pal.WATER, lw * 1.2, true)
		"medio":
			for i: int in 3:
				var y: float = (-0.28 + 0.28 * float(i)) * s
				draw_line(c + Vector2(-0.4 * s, y), c + Vector2(0.4 * s, y), ln, lw, true)
				var kx: float = [-0.15, 0.2, -0.05][i] * s
				draw_circle(c + Vector2(kx, y), 0.09 * s, Pal.AMBER)
				draw_arc(c + Vector2(kx, y), 0.09 * s, 0, TAU, 16, ln, lw * 0.8, true)
		"bitacora":
			var r: Rect2 = Rect2(c + Vector2(-0.34, -0.42) * s, Vector2(0.68, 0.84) * s)
			draw_rect(r, Pal.LAVENDER)
			draw_rect(r, ln, false, lw)
			draw_line(r.position + Vector2(0.14 * s, 0), r.position + Vector2(0.14 * s, r.size.y), ln, lw, true)
			for i: int in 3:
				var y: float = r.position.y + (0.22 + 0.18 * float(i)) * s
				draw_line(Vector2(r.position.x + 0.24 * s, y), Vector2(r.end.x - 0.08 * s, y), ln, lw * 0.6, true)
		"laboratorio":
			var fl: PackedVector2Array = PackedVector2Array([
				c + Vector2(-0.1, -0.42) * s, c + Vector2(0.1, -0.42) * s, c + Vector2(0.1, -0.1) * s,
				c + Vector2(0.36, 0.4) * s, c + Vector2(-0.36, 0.4) * s, c + Vector2(-0.1, -0.1) * s])
			draw_colored_polygon(fl, Pal.CARD)
			var liquid: PackedVector2Array = PackedVector2Array([
				c + Vector2(-0.22, 0.12) * s, c + Vector2(0.22, 0.12) * s, c + Vector2(0.36, 0.4) * s, c + Vector2(-0.36, 0.4) * s])
			draw_colored_polygon(liquid, Pal.MINT)
			fl.append(fl[0])
			draw_polyline(fl, ln, lw, true)
		"frio":
			for i: int in 3:
				var a: float = PI / 2.0 + PI * float(i) / 3.0
				var v: Vector2 = Vector2(cos(a), sin(a)) * 0.42 * s
				draw_line(c - v, c + v, Pal.WATER.darkened(0.3), lw, true)
			draw_circle(c, 0.08 * s, Pal.CARD)
		"luz":
			draw_circle(c, 0.2 * s, Pal.AMBER)
			draw_arc(c, 0.2 * s, 0, TAU, 20, ln, lw, true)
			for i: int in 8:
				var a: float = TAU * float(i) / 8.0
				var d1: Vector2 = Vector2(cos(a), sin(a))
				draw_line(c + d1 * 0.3 * s, c + d1 * 0.44 * s, ln, lw, true)
		"o2":
			for b: Array in [[-0.16, 0.14, 0.18], [0.18, -0.02, 0.14], [-0.02, -0.28, 0.1]]:
				var pos: Vector2 = c + Vector2(float(b[0]), float(b[1])) * s
				draw_circle(pos, float(b[2]) * s, Pal.WATER.lightened(0.3))
				draw_arc(pos, float(b[2]) * s, 0, TAU, 18, ln, lw * 0.8, true)
		"asa":
			draw_line(c + Vector2(0.36, 0.4) * s, c + Vector2(-0.12, -0.08) * s, ln, lw * 1.2, true)
			draw_arc(c + Vector2(-0.22, -0.2) * s, 0.16 * s, 0, TAU, 20, ln, lw, true)
		"camara":
			var body: Rect2 = Rect2(c + Vector2(-0.42, -0.24) * s, Vector2(0.84, 0.6) * s)
			draw_rect(body, Pal.WATER.lightened(0.3))
			draw_rect(body, ln, false, lw)
			draw_circle(c + Vector2(0, 0.06) * s, 0.17 * s, Pal.CARD)
			draw_arc(c + Vector2(0, 0.06) * s, 0.17 * s, 0, TAU, 20, ln, lw, true)
		"candado":
			var bodyr: Rect2 = Rect2(c + Vector2(-0.28, -0.04) * s, Vector2(0.56, 0.44) * s)
			draw_arc(c + Vector2(0, -0.08) * s, 0.18 * s, PI, TAU, 14, ln, lw, true)
			draw_rect(bodyr, Pal.DISABLED)
			draw_rect(bodyr, ln, false, lw)
		_:
			draw_arc(c, 0.4 * s, 0, TAU, 24, ln, lw, true)
