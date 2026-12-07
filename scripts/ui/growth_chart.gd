class_name GrowthChart
extends Control
## Curva de crecimiento de la generación: duplicaciones y nutrientes contra días.

var history: Array = []
var thresholds: Array = [3, 8, 13, 18, 22]


func _ready() -> void:
	custom_minimum_size = Vector2(0, 640)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_history(h: Array) -> void:
	history = h
	queue_redraw()


func _draw() -> void:
	var font: Font = get_theme_default_font()
	var pad: Vector2 = Vector2(70, 50)
	var w: float = size.x - pad.x - 20.0
	var h: float = size.y - pad.y * 2.0
	var origin: Vector2 = Vector2(pad.x, size.y - pad.y)
	draw_rect(Rect2(Vector2(pad.x, pad.y), Vector2(w, h)), Color(Pal.TRACK, 0.35))
	var max_d: float = 24.0
	var max_t: float = 48.0
	for e: Variant in history:
		max_t = maxf(max_t, float((e as Array)[0]))
	max_t = ceil(max_t / 24.0) * 24.0
	for th: Variant in thresholds:
		var y: float = origin.y - h * float(th) / max_d
		draw_dashed_line(Vector2(origin.x, y), Vector2(origin.x + w, y), Color(Pal.LINE, 0.4), 2.0, 10.0)
		draw_string(font, Vector2(4, y + 10), str(int(th)), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Pal.MUTED)
	var days: int = int(max_t / 24.0)
	var step: int = maxi(1, int(ceil(float(days) / 8.0)))
	for dday: int in range(0, days + 1, step):
		var x: float = origin.x + w * float(dday) * 24.0 / max_t
		draw_line(Vector2(x, origin.y), Vector2(x, origin.y + 8), Pal.LINE, 2.0)
		draw_string(font, Vector2(x - 30, origin.y + 38), "d%d" % dday, HORIZONTAL_ALIGNMENT_CENTER, 60, 24, Pal.MUTED)
	if history.size() >= 2:
		var pd: PackedVector2Array = PackedVector2Array()
		var ps: PackedVector2Array = PackedVector2Array()
		for e: Variant in history:
			var row: Array = e
			var x2: float = origin.x + w * float(row[0]) / max_t
			pd.append(Vector2(x2, origin.y - h * float(row[1]) / max_d))
			ps.append(Vector2(x2, origin.y - h * float(row[2]) / 100.0))
		draw_polyline(ps, Color(Pal.AMBER.darkened(0.2), 0.8), 3.0, true)
		draw_polyline(pd, Pal.LINE, 5.0, true)
	else:
		draw_string(font, Vector2(origin.x + 20, origin.y - h * 0.5), tr("Aún no hay datos: vuelve en una hora de juego."), HORIZONTAL_ALIGNMENT_LEFT, w - 40, 28, Pal.MUTED)
	draw_line(origin, origin + Vector2(w, 0), Pal.LINE, 2.0)
	draw_line(origin, origin - Vector2(0, h), Pal.LINE, 2.0)
	draw_line(Vector2(pad.x + 10, 22), Vector2(pad.x + 50, 22), Pal.LINE, 5.0)
	draw_string(font, Vector2(pad.x + 60, 32), tr("Duplicaciones"), HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Pal.TEXT)
	draw_line(Vector2(pad.x + 330, 22), Vector2(pad.x + 370, 22), Pal.AMBER.darkened(0.2), 3.0)
	draw_string(font, Vector2(pad.x + 380, 32), tr("Nutrientes (%)"), HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Pal.TEXT)
