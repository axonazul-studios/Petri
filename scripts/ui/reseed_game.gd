class_name ReseedGame
extends Control
## Minijuego de resiembra (20 s): tomar muestra de la zona limpia con el asa y estriar
## en la placa nueva sin tocar el borde caliente.

signal finished(contaminated: bool)

const TIME_LIMIT: float = 20.0
const GRID: int = 10
const GOAL: float = 0.32

var plate: PlateState
var sp: Dictionary
var phase: int = 0  ## 0 = tomar muestra, 1 = estriar
var time_left: float = TIME_LIMIT
var dirty_sample: bool = false
var hot_touch: bool = false
var hot_flash: float = 0.0
var drawing: bool = false
var visited: Dictionary = {}
var total_cells: int = 0
var path: Array = []  ## segmentos (PackedVector2Array)
var message: String = ""
var done: bool = false
var cancel_btn: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	message = tr("1. Toca la zona limpia (verde) de tu placa para cargar el asa.")
	cancel_btn = Pal.button(tr("Cancelar"), _cancel, "FlatButton")
	cancel_btn.custom_minimum_size = Vector2(300, 100)
	add_child(cancel_btn)
	for gx: int in GRID:
		for gy: int in GRID:
			var u: Vector2 = (Vector2(gx, gy) + Vector2(0.5, 0.5)) / float(GRID) * 2.0 - Vector2.ONE
			if u.length() <= 0.86:
				total_cells += 1


func _old_center() -> Vector2:
	return Vector2(size.x * 0.5, 470)


func _old_r() -> float:
	return minf(size.x * 0.3, 240.0)


func _new_center() -> Vector2:
	return Vector2(size.x * 0.5, minf(size.y - 520.0, 1320.0))


func _new_r() -> float:
	return minf(size.x * 0.42, 430.0)


func _clean_zone() -> Vector2:
	return _old_center() + Vector2(-0.35, -0.3) * _old_r()


func _dirty_zone() -> Vector2:
	return _old_center() + Vector2(0.45, 0.35) * _old_r()


func _process(delta: float) -> void:
	if done:
		return
	cancel_btn.position = Vector2(size.x - 340, size.y - 150)
	time_left -= delta
	hot_flash = maxf(0.0, hot_flash - delta)
	if time_left <= 0.0:
		_finish(tr("Se acabó el tiempo: la placa nueva quedó con poca estría."))
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if done:
		return
	var pos: Vector2 = Vector2.ZERO
	var pressed: bool = false
	var moving: bool = false
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		pos = mb.position
		pressed = mb.pressed
		drawing = mb.pressed
		if mb.pressed and phase == 1:
			path.append(PackedVector2Array())
	elif event is InputEventMouseMotion:
		pos = (event as InputEventMouseMotion).position
		moving = drawing
	else:
		return
	accept_event()
	if phase == 0 and pressed:
		var contaminated_plate: bool = plate.mold or plate.intruders or plate.phage
		if pos.distance_to(_clean_zone()) <= _old_r() * 0.32:
			phase = 1
			message = tr("2. Estría en zigzag sobre la placa nueva. ¡No toques el borde caliente!")
		elif pos.distance_to(_old_center()) <= _old_r():
			phase = 1
			if contaminated_plate or pos.distance_to(_dirty_zone()) <= _old_r() * 0.3:
				dirty_sample = true
				message = tr("Tomaste muestra de una zona contaminada. Estría de todos modos…")
			else:
				message = tr("2. Estría en zigzag sobre la placa nueva. ¡No toques el borde caliente!")
		return
	if phase == 1 and (pressed or moving):
		var u: Vector2 = (pos - _new_center()) / _new_r()
		if u.length() > 1.0:
			return
		if u.length() > 0.9:
			if not hot_touch:
				message = tr("¡Tocaste el borde caliente! Eso contamina la resiembra.")
			hot_touch = true
			hot_flash = 0.6
			return
		if path.is_empty():
			path.append(PackedVector2Array())
		var seg: PackedVector2Array = path[path.size() - 1]
		seg.append(pos)
		path[path.size() - 1] = seg
		var g: Vector2i = Vector2i(int((u.x + 1.0) * 0.5 * float(GRID)), int((u.y + 1.0) * 0.5 * float(GRID)))
		visited[g] = true
		if coverage() >= GOAL:
			_finish(tr("¡Estría completa!"))


func coverage() -> float:
	if total_cells == 0:
		return 0.0
	return float(visited.size()) / float(total_cells)


func _finish(msg: String) -> void:
	done = true
	message = msg
	queue_redraw()
	await get_tree().create_timer(0.9).timeout
	finished.emit(dirty_sample or hot_touch)
	queue_free()


func _cancel() -> void:
	done = true
	queue_free()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Pal.BG)
	var font: Font = get_theme_default_font()
	draw_string(font, Vector2(40, 90), tr("Resiembra"), HORIZONTAL_ALIGNMENT_LEFT, -1, 60, Pal.TEXT)
	draw_string(font, Vector2(40, 150), message, HORIZONTAL_ALIGNMENT_LEFT, size.x - 80, 32, Pal.TEXT)
	# Barra de tiempo.
	var tw: float = size.x - 80
	draw_rect(Rect2(40, 180, tw, 22), Pal.TRACK)
	draw_rect(Rect2(40, 180, tw * clampf(time_left / TIME_LIMIT, 0, 1), 22), Pal.AMBER)
	draw_string(font, Vector2(40, 238), tr("Tiempo: %d s") % int(ceil(maxf(time_left, 0.0))), HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Pal.MUTED)

	# Placa vieja.
	var oc: Vector2 = _old_center()
	var orad: float = _old_r()
	draw_circle(oc, orad, Pal.GLASS)
	draw_circle(oc, orad * 0.9, Color(str(DataDB.media.get(plate.medium_id, {}).get("color", "#E6D3A3"))))
	var col: Color = Color(str(sp["arte"]["color"]))
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = plate.rng_seed
	for i: int in 30:
		var a: float = rng.randf_range(0, TAU)
		var p: Vector2 = oc + Vector2(cos(a), sin(a)) * rng.randf_range(0.1, 0.8) * orad * 0.9
		draw_circle(p, rng.randf_range(6, 16), col)
		draw_arc(p, 8, 0, TAU, 10, col.darkened(0.4), 1.5, true)
	draw_circle(_dirty_zone(), orad * 0.26, Color("#6F8F6A", 0.55))
	draw_string(font, _dirty_zone() + Vector2(-60, orad * 0.26 + 34), tr("desechos"), HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Pal.MUTED)
	draw_circle(_clean_zone(), orad * 0.3, Color(Pal.MINT, 0.5))
	draw_arc(_clean_zone(), orad * 0.3, 0, TAU, 40, Color("#2F6B4F"), 5.0, true)
	draw_string(font, _clean_zone() + Vector2(-80, -orad * 0.3 - 14), tr("zona limpia"), HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color("#2F5B45"))
	draw_arc(oc, orad, 0, TAU, 64, Pal.LINE, 4.0, true)

	# Placa nueva con borde caliente.
	var nc: Vector2 = _new_center()
	var nr: float = _new_r()
	draw_circle(nc, nr, Color("#E0703E", 0.35 + 0.5 * hot_flash))
	draw_circle(nc, nr * 0.9, Color(str(DataDB.media.get(str(sp["medio"]), {}).get("color", "#E6D3A3"))))
	draw_arc(nc, nr, 0, TAU, 80, Pal.LINE, 4.0, true)
	draw_arc(nc, nr * 0.9, 0, TAU, 80, Color("#B4532A"), 3.0, true)
	draw_string(font, nc + Vector2(-110, -nr - 16), tr("borde caliente"), HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Pal.ALERT)
	for seg: Variant in path:
		var s: PackedVector2Array = seg
		if s.size() >= 2:
			draw_polyline(s, Color(col.darkened(0.3), 0.9), 10.0, true)
	draw_string(font, nc + Vector2(-nr, nr + 50), tr("Estría: %d %%") % int(round(minf(coverage() / GOAL, 1.0) * 100.0)), HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Pal.TEXT)
