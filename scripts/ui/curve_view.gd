class_name CurveView
extends Control
## Curva real de tolerancia f(x) con el valor actual marcado.

var x0: float = 0.0
var x1: float = 1.0
var fn: Callable
var current: float = 0.0
var unit: String = ""
var marks: Array = []  ## [[x, texto], ...]
var decimals: int = 0


func _ready() -> void:
	custom_minimum_size = Vector2(0, 300)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func configure(a: float, b: float, f: Callable, cur: float, u: String, m: Array, dec: int = 0) -> void:
	x0 = a
	x1 = b
	fn = f
	current = cur
	unit = u
	marks = m
	decimals = dec
	queue_redraw()


func _draw() -> void:
	if not fn.is_valid():
		return
	var font: Font = get_theme_default_font()
	var pad_l: float = 16.0
	var pad_b: float = 56.0
	var pad_t: float = 44.0
	var w: float = size.x - pad_l * 2.0
	var h: float = size.y - pad_b - pad_t
	var origin: Vector2 = Vector2(pad_l, size.y - pad_b)
	draw_rect(Rect2(Vector2(pad_l, pad_t), Vector2(w, h)), Color(Pal.TRACK, 0.4))
	var pts: PackedVector2Array = PackedVector2Array()
	var fill: PackedVector2Array = PackedVector2Array()
	fill.append(origin)
	var n: int = 120
	for i: int in n + 1:
		var x: float = lerpf(x0, x1, float(i) / float(n))
		var y: float = clampf(float(fn.call(x)), 0.0, 1.0)
		var p: Vector2 = origin + Vector2(w * float(i) / float(n), -h * y)
		pts.append(p)
		fill.append(p)
	fill.append(origin + Vector2(w, 0))
	draw_colored_polygon(fill, Color(Pal.MINT, 0.6))
	draw_polyline(pts, Pal.LINE, 4.0, true)
	draw_line(origin, origin + Vector2(w, 0), Pal.LINE, 2.0)
	for m: Variant in marks:
		var mk: Array = m
		var mx: float = float(mk[0])
		if mx < x0 or mx > x1:
			continue
		var px: float = origin.x + w * (mx - x0) / (x1 - x0)
		draw_line(Vector2(px, origin.y), Vector2(px, origin.y + 10), Pal.LINE, 2.0)
		draw_string(font, Vector2(px - 60, origin.y + 44), str(mk[1]), HORIZONTAL_ALIGNMENT_CENTER, 120, 26, Pal.MUTED)
	var cx: float = origin.x + w * clampf((current - x0) / (x1 - x0), 0.0, 1.0)
	var cy: float = clampf(float(fn.call(current)), 0.0, 1.0)
	draw_line(Vector2(cx, pad_t - 6), Vector2(cx, origin.y), Pal.TEXT, 3.0)
	draw_circle(Vector2(cx, origin.y - h * cy), 12.0, Pal.AMBER)
	draw_arc(Vector2(cx, origin.y - h * cy), 12.0, 0, TAU, 20, Pal.LINE, 3.0, true)
	var txt: String = "%s %s · f = %s" % [Pal.num(current, decimals), unit, Pal.num(cy, 2)]
	var tx: float = clampf(cx - 160.0, pad_l, size.x - 340.0)
	draw_string(font, Vector2(tx, pad_t - 14), txt, HORIZONTAL_ALIGNMENT_LEFT, 340, 28, Pal.TEXT)
