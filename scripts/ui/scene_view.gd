class_name SceneView
extends Control
## Escena dibujada del laboratorio (Archivo, Mesa o Equipo) con sus objetos tocables.
## Las medidas están en el lienzo de diseño de 390 × 420 (ver Art.POS).

signal tapped(id: String)
signal swiped(dir: int)

const EQUIP_ORDER: Array[String] = ["lampara", "dosificador", "bomba", "camara", "campana", "refrigerador", "agitador"]
const EQUIP_LABEL_POS: Dictionary = {
	"lampara": Vector2(58, 22), "dosificador": Vector2(149, 30), "bomba": Vector2(236, 46), "camara": Vector2(330, 34),
	"campana": Vector2(290, 122), "refrigerador": Vector2(62, 142), "agitador": Vector2(155, 212),
}


class Front:
	extends Control
	var view: SceneView = null

	func _draw() -> void:
		view.draw_front(self)


var zone: String = "mesa":
	set(v):
		zone = v
		_sync()
var glow_id: String = ""
var front: Front
var dish: PlateView
var _press: Vector2 = Vector2(-9999, -9999)
var _time: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	clip_contents = true
	dish = PlateView.new()
	dish.mini = true
	add_child(dish)
	front = Front.new()
	front.view = self
	front.mouse_filter = Control.MOUSE_FILTER_IGNORE
	front.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(front)
	resized.connect(_sync)
	Events.plate_updated.connect(_sync, CONNECT_DEFERRED)
	_sync()


func k() -> float:
	return size.x / Art.DESIGN_W


func _sync() -> void:
	if dish == null:
		return
	custom_minimum_size.y = round(size.x * Art.DESIGN_H / Art.DESIGN_W)
	var p: PlateState = GameState.pedestal()
	dish.visible = zone == "mesa" and p != null
	if p != null:
		dish.set_plate(p, DataDB.sp(p.species_id))
	dish.position = Vector2(178.0 - 32.0, 234.0 - 32.0) * k()
	dish.size = Vector2(64, 64) * k()
	queue_redraw()
	front.queue_redraw()


func _process(delta: float) -> void:
	if glow_id != "" and is_visible_in_tree():
		_time += delta
		front.queue_redraw()


## Objetos que se pueden tocar en la zona actual: id -> rectángulo de diseño.
func hotspots() -> Dictionary:
	match zone:
		"archivo":
			return {"proyectos": Rect2(16, 112, 148, 124), "bitacora": Rect2(186, 90, 190, 154)}
		"equipo":
			var out: Dictionary = {}
			for id: String in EQUIP_ORDER:
				out[id] = Art.POS["eqx_" + id]
			return out
	return {"microscopio": Rect2(14, 150, 110, 150), "pedestal": Rect2(128, 186, 100, 120), "incubadora": Rect2(256, 130, 126, 172)}


func _gui_input(event: InputEvent) -> void:
	if not event is InputEventMouseButton:
		return
	var mb: InputEventMouseButton = event
	if mb.button_index != MOUSE_BUTTON_LEFT:
		return
	if mb.pressed:
		_press = mb.global_position
		return
	var mov: Vector2 = mb.global_position - _press
	if absf(mov.x) > 140.0 and absf(mov.x) > absf(mov.y) * 1.8:
		swiped.emit(-1 if mov.x > 0.0 else 1)
		return
	if mov.length() > 24.0 or not GameState.interactive:
		return
	var at: Vector2 = mb.position / k()
	for id: String in hotspots().keys():
		if (hotspots()[id] as Rect2).has_point(at):
			tapped.emit(id)
			return


func _sprite(id: String) -> void:
	var r: Rect2 = Art.POS[id]
	draw_texture_rect(Art.tex(id), Rect2(r.position * k(), r.size * k()), false)


func _draw() -> void:
	match zone:
		"archivo":
			_sprite("esc_archivo")
		"equipo":
			_sprite("esc_fondo")
			_sprite("esc_repisa_equipo")
			for id: String in EQUIP_ORDER:
				_sprite(("eq_" if int(GameState.equipment.get(id, 0)) > 0 else "eqx_") + id)
		_:
			for id: String in ["esc_fondo", "esc_ventana", "esc_repisa", "esc_corcho", "esc_microscopio", "esc_incubadora"]:
				_sprite(id)
			_draw_cork_photo()
			_sprite("esc_pedestal")
			if GameState.pedestal() != null:
				for i: int in 4:
					draw_circle(Vector2(178, 234) * k(), (32.0 + 3.5 * float(i)) * k(), Color(Pal.AMBER, 0.09))


## Foto del microscopio que se eligió para el corcho.
func _draw_cork_photo() -> void:
	if GameState.cork_photo == "":
		return
	var t: Texture2D = PhotoStore.texture(GameState.cork_photo)
	if t == null:
		return
	var s: float = 38.0 * k()
	draw_set_transform(Vector2(317, 61) * k(), -0.08, Vector2.ONE)
	draw_rect(Rect2(-s * 0.5 - 6.0, -s * 0.5 - 6.0, s + 12.0, s + 12.0), Color("#FFFDF8"))
	draw_texture_rect(t, Rect2(-s * 0.5, -s * 0.5, s, s), false)
	draw_rect(Rect2(-s * 0.5 - 6.0, -s * 0.5 - 6.0, s + 12.0, s + 12.0), Pal.LINE, false, 3.0)
	draw_circle(Vector2(0, -s * 0.5), 3.4 * k(), Pal.AMBER)
	draw_arc(Vector2(0, -s * 0.5), 3.4 * k(), 0, TAU, 20, Pal.LINE, 3.0, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# ---------------------------------------------------------------- capa de encima

func draw_front(on: Control) -> void:
	match zone:
		"archivo":
			if GameState.interactive:
				_chip(on, Vector2(90, 114), tr("Proyectos"))
				_chip(on, Vector2(280, 84), tr("Bitácora"))
		"equipo":
			for id: String in EQUIP_ORDER:
				var q: Dictionary = DataDB.equipment[id]
				var lvl: int = int(GameState.equipment.get(id, 0))
				var short: String = str(q["nombre"]).split(" ")[0]
				_chip(on, EQUIP_LABEL_POS[id], "%s · %d/%d" % [short, lvl, int(q["niveles"])] if lvl > 0 else short, 24, lvl <= 0)
		_:
			var p: PlateState = GameState.pedestal()
			if GameState.interactive:
				_chip(on, Vector2(66, 122), tr("Microscopio"))
				_chip(on, Vector2(318, 122), tr("Incubadora"))
			if p != null:
				_chip(on, Vector2(178, 284), p.pet_name)
				if GameState.alert_for(p) != "":
					_badge(on, Vector2(206, 206))
			else:
				var c: Vector2 = Vector2(178, 234) * k()
				for i: int in 14:
					var a: float = TAU * float(i) / 14.0
					on.draw_arc(c, 32.0 * k(), a, a + TAU / 28.0, 5, Pal.LINE, 5.0, true)
				_chip(on, Vector2(178, 178), tr("Coloca una placa aquí"))
			if _incubator_alert():
				_badge(on, Vector2(370, 150))
	if glow_id != "" and hotspots().has(glow_id):
		var r: Rect2 = hotspots()[glow_id]
		var rr: Rect2 = Rect2(r.position * k(), r.size * k())
		var pulse: float = 0.5 + 0.5 * sin(_time * 3.2)
		for i: int in 6:
			var g: float = float(i) * 6.0 * (0.8 + 0.5 * pulse)
			var st: StyleBoxFlat = Pal.box(Color(0, 0, 0, 0), Color(Color("#FFD27A"), 0.34 - 0.05 * float(i)), 10, 50 + int(g), 0)
			st.draw_center = false
			on.draw_style_box(st, rr.grow(g))
		var edge: StyleBoxFlat = Pal.box(Color(0, 0, 0, 0), Pal.AMBER, 8, 50, 0)
		edge.draw_center = false
		on.draw_style_box(edge, rr)


func _incubator_alert() -> bool:
	for p: PlateState in GameState.plates:
		if p.uid != GameState.pedestal_uid and GameState.alert_for(p) != "":
			return true
	return false


func _chip(on: Control, center: Vector2, text: String, fs: int = 28, dim: bool = false) -> void:
	var font: Font = Pal.bold()
	var w: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 36.0
	var c: Vector2 = center * k()
	c.x = clampf(c.x, w * 0.5 + 8.0, size.x - w * 0.5 - 8.0)
	var r: Rect2 = Rect2(c - Vector2(w * 0.5, float(fs) * 0.9), Vector2(w, float(fs) * 1.8))
	on.draw_style_box(Pal.box(Pal.CARD if not dim else Pal.TRACK, Pal.LINE, 3, 24, 0), r)
	on.draw_string(font, Vector2(r.position.x + 18.0, c.y + float(fs) * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Pal.TEXT if not dim else Pal.MUTED)


func _badge(on: Control, center: Vector2) -> void:
	var c: Vector2 = center * k()
	on.draw_circle(c, 20.0 * k(), Color(Pal.AMBER, 0.35))
	on.draw_circle(c, 12.0 * k(), Pal.AMBER)
	on.draw_arc(c, 12.0 * k(), 0, TAU, 32, Pal.LINE, 5.0, true)
	on.draw_string(Pal.bold(), c + Vector2(-20, 14), "!", HORIZONTAL_ALIGNMENT_CENTER, 40, 40, Pal.TEXT)
