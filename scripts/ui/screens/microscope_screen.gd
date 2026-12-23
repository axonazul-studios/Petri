class_name MicroscopeScreen
extends ScrollContainer
## Microscopio: objetivos, luces y tinciones por nivel, conteo de células, foto y guardar lámina.

## valor, texto, nivel del microscopio que lo abre
const OBJECTIVES: Array = [[10.0, "10x", 1], [40.0, "40x", 1], [100.0, "100x", 2]]
const LIGHTS: Array = [["blanca", "Blanca", 1], ["oscuro", "Campo oscuro", 3], ["azul", "Fluor. azul", 4], ["verde", "Fluor. verde", 4]]
const STAINS: Array = [["", "Sin tinción", 1], ["gram", "Gram", 2], ["esporas", "Esporas", 3]]

var view: MicroscopeView
var controls: VBoxContainer
var card_box: VBoxContainer
var actions: GridContainer
var objective: float = 40.0
var _setup_key: String = ""
var _controls_key: String = ""
var _count_result: Dictionary = {}


func _ready() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var root: VBoxContainer = Pal.vbox(18)
	add_child(root)
	root.add_child(Pal.title(tr("Microscopio"), 58))
	root.add_child(PlateChips.new())
	var frame: PanelContainer = Pal.panel(Color("#1E2A27"), Color("#1E2A27"), 0, 40, 12)
	root.add_child(frame)
	view = MicroscopeView.new()
	view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	view.phototaxis_seconds.connect(_on_phototaxis)
	view.touched.connect(_on_touched)
	view.count_changed.connect(func(_n: int) -> void: _build_card())
	frame.add_child(view)
	controls = Pal.vbox(12)
	root.add_child(controls)
	card_box = Pal.vbox(16)
	root.add_child(card_box)
	actions = Pal.grid(2, 16)
	root.add_child(actions)
	root.add_child(Pal.label(tr("Las imágenes son ilustraciones con tamaños aproximados, no micrografías."), 28, Pal.MUTED, true))
	Events.plate_updated.connect(refresh, CONNECT_DEFERRED)
	Events.plate_created.connect(refresh, CONNECT_DEFERRED)
	visibility_changed.connect(_on_visibility)
	refresh()


func _on_visibility() -> void:
	if not is_visible_in_tree() and view != null and view.counting:
		_stop_count()
	refresh()


func open(args: Dictionary) -> void:
	objective = float(args.get("zoom", objective))
	view.light = str(args.get("light", view.light))
	view.stain = str(args.get("stain", view.stain))
	refresh()


func level() -> int:
	return int(GameState.equipment.get("microscopio", 1))


func refresh() -> void:
	var p: PlateState = GameState.plate
	if p == null or not is_visible_in_tree():
		return
	var sp: Dictionary = GameState.species()
	var key: String = "%d:%d:%s" % [p.uid, p.stage, p.dormant]
	if key != _setup_key or view.plate != p:
		if view.counting and view.plate != p:
			_stop_count()
		view.setup(p, sp)
		_setup_key = key
	view.zoom = objective
	view.show_labels = GameState.show_labels
	var ckey: String = "%d:%d:%s:%s:%s:%s:%s" % [p.uid, level(), objective, view.light, view.stain, view.counting, GameState.show_labels]
	if ckey != _controls_key:
		_controls_key = ckey
		_build_controls()
	_build_card()
	view.queue_redraw()


func _build_controls() -> void:
	Pal.clear(controls)
	if not view.counting:
		_chip_row(tr("Objetivo"), OBJECTIVES, objective, func(v: Variant) -> void: objective = float(v))
	_chip_row(tr("Luz"), LIGHTS, view.light, func(v: Variant) -> void:
		view.light = str(v)
		if view.light != "blanca":
			view.stain = "")
	_chip_row(tr("Tinción"), STAINS, view.stain, func(v: Variant) -> void:
		view.stain = str(v)
		if view.stain != "":
			view.light = "blanca")
	Pal.clear(actions)
	if view.counting:
		actions.add_child(_action("placa", tr("Otro campo"), _start_count, "FlatButton"))
		actions.add_child(_action("limpieza", tr("Terminar conteo"), _stop_count, ""))
	else:
		actions.add_child(_action("placa", tr("Contar células"), _start_count, ""))
		actions.add_child(_action("camara", tr("Modo foto"), _open_photo, ""))
		actions.add_child(_action("bitacora", tr("Guardar lámina"), _save_sheet, "AccentButton"))
		actions.add_child(_action("medio", tr("Quitar etiquetas") if GameState.show_labels else tr("Poner etiquetas"), _toggle_labels, "FlatButton"))


func _action(glyph: String, text: String, cb: Callable, variation: String) -> Button:
	return Pal.icon_button(glyph, text, cb, variation, 34)


func _chip_row(title: String, items: Array, current: Variant, setter: Callable) -> void:
	controls.add_child(Pal.label(title, 30, Pal.MUTED))
	var f: HFlowContainer = HFlowContainer.new()
	f.add_theme_constant_override("h_separation", 14)
	f.add_theme_constant_override("v_separation", 12)
	controls.add_child(f)
	for it: Array in items:
		var need: int = int(it[2])
		var open: bool = level() >= need
		var b: Button = Pal.chip(tr(str(it[1])) if open else "%s · %s" % [tr(str(it[1])), tr("nivel %d") % need], it[0] == current, func() -> void:
			if level() < need:
				Events.toast.emit(tr("Se abre con el microscopio nivel %d. Mejóralo en Equipo.") % need)
				return
			setter.call(it[0])
			call_deferred("refresh"))
		if not open:
			b.modulate = Color(1, 1, 1, 0.55)
		f.add_child(b)


# ---------------------------------------------------------------- tarjeta

func _build_card() -> void:
	Pal.clear(card_box)
	var p: PlateState = GameState.plate
	if p == null:
		return
	if view.counting:
		_count_card()
		return
	var info: Array = _explain(p, GameState.species())
	var c: PanelContainer = Pal.panel(Pal.CARD, Pal.LINE, 3, 40, 26)
	card_box.add_child(c)
	var h: HBoxContainer = Pal.hbox(20)
	c.add_child(h)
	var dot: Panel = Panel.new()
	dot.custom_minimum_size = Vector2(44, 44)
	dot.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	dot.add_theme_stylebox_override("panel", Pal.box(info[2] as Color, Pal.LINE, 3, 14, 0))
	h.add_child(dot)
	var v: VBoxContainer = Pal.vbox(8)
	h.add_child(v)
	v.add_child(Pal.title(str(info[0]), 38, true))
	v.add_child(Pal.label(str(info[1]), 34, Pal.MUTED, true))
	if level() >= 4 and view.light in ["azul", "verde"]:
		v.add_child(Pal.title(tr("Viabilidad: %d %% de células vivas") % int(round((1.0 - view.dead_fraction()) * 100.0)), 34, true))
	if GameState.projects_active.has("fototaxis") and p.species_id == "c_reinhardtii":
		var l: Label = Pal.label("", 32, Pal.TEXT, true)
		l.name = "Fototaxis"
		l.text = _phototaxis_text(GameState.phototaxis_s)
		v.add_child(l)


## Título, explicación y color de muestra según la luz y la tinción.
func _explain(p: PlateState, sp: Dictionary) -> Array:
	var alga: bool = bool(sp["luz"]["fotosintetico"])
	match view.light:
		"oscuro":
			return [tr("Todo brilla sobre negro"), tr("La luz entra de lado: solo se ve la que rebota en las células. Resalta bordes y flagelos."), Color("#CFF3EA")]
		"azul":
			if alga:
				return [tr("La clorofila brilla roja"), tr("Con luz azul, la clorofila del cloroplasto devuelve luz roja. Así se ve dónde hace fotosíntesis cada alga."), Color("#FF7A7A")]
			return [tr("Las vivas brillan verdes"), tr("Un colorante verde entra en todas las células vivas. Las que casi no se ven están muertas."), Color("#4FE08A")]
		"verde":
			return [tr("Solo brillan las muertas"), tr("El colorante rojo no puede cruzar la membrana de una célula viva. Compara con la luz azul para saber cuántas siguen vivas."), Color("#FF5A46")]
	match view.stain:
		"gram":
			match view.gram_kind():
				"pos":
					if str(sp["arte"]["forma"]) == "levadura":
						return [tr("La levadura también se tiñe morada"), tr("No es una bacteria, pero su pared gruesa retiene el cristal violeta igual que las Gram positivas."), Color("#7E5AA8")]
					return [tr("Morada: Gram positiva"), tr("Su pared gruesa atrapa el cristal violeta y no lo suelta al lavar con alcohol."), Color("#7E5AA8")]
				"neg":
					return [tr("Rosa: Gram negativa"), tr("Su pared delgada pierde el violeta con el alcohol y toma el color rosa de la safranina."), Color("#E7899F")]
			return [tr("Aquí Gram no dice mucho"), tr("Esta tinción separa bacterias por su pared. Un alga no se clasifica así."), Pal.TRACK]
		"esporas":
			if p.species_id == "b_subtilis":
				return [tr("Verde: endosporas"), tr("El verde de malaquita entra con calor y se queda en la espora. Las células activas quedan rosas."), Color("#3FA67C")]
			return [tr("Sin endosporas"), tr("Esta especie no las forma: todas las células quedan rosas."), Color("#EC9FAE")]
	return [tr("Luz blanca"), _live_info(p, sp), Color("#F6F1E4")]


func _live_info(p: PlateState, sp: Dictionary) -> String:
	if p.in_fridge:
		return tr("En el refrigerador nada se mueve: a 4 °C todo se detiene.")
	if p.dormant:
		return tr("En latencia (%s): sin movimiento ni crecimiento hasta que mejore el medio.") % str(sp["latencia"]).to_lower()
	if objective <= 10.0:
		return tr("A 10x se ve el borde de la colonia. Cambia a 40x para ver las células.")
	match str(sp["arte"]["forma"]):
		"bacilo":
			return tr("Toca y mantén: tu dedo es una gota de glucosa. Las bacterias nadan hacia ella con carreras y giros (quimiotaxis).")
		"vibrio":
			return tr("Toca y mantén: nadan rápido hacia la gota con su flagelo polar. En etapa 4 la colonia brilla (quórum).")
		"levadura":
			return tr("La levadura no tiene flagelos: no nada. Al tocarla verás crecer los brotes y burbujas de CO₂.")
		"alga_biflagelada":
			return tr("Mantén el dedo: es luz. El alga gira y nada hacia ella con sus dos flagelos (fototaxis).")
	return ""


# ---------------------------------------------------------------- conteo

func _start_count() -> void:
	_count_result = {}
	view.start_count()
	scroll_vertical = 0
	call_deferred("refresh")


func _stop_count() -> void:
	_count_result = {}
	view.stop_count()
	call_deferred("refresh")


func _count_card() -> void:
	var c: PanelContainer = Pal.panel(Pal.CARD, Pal.LINE, 3, 40, 26)
	card_box.add_child(c)
	var v: VBoxContainer = Pal.vbox(14)
	c.add_child(v)
	var h: HBoxContainer = Pal.hbox(12)
	v.add_child(h)
	h.add_child(Pal.title(tr("Contar células"), 40))
	h.add_child(Pal.spacer())
	h.add_child(Pal.title(tr("Tocadas: %d") % view.count_tapped(), 36))
	if _count_result.is_empty():
		v.add_child(Pal.label(tr("Toca cada célula dentro del cuadro. Luego se multiplica por las veces que el cuadro cabe en el campo (×%s) para estimar el total, como en una cámara de conteo.") % Pal.num(view.count_factor(), 1), 34, Pal.MUTED, true))
		var b: Button = Pal.button(tr("Calcular"), _finish_count, "AccentButton", 38)
		b.disabled = view.count_tapped() == 0
		v.add_child(b)
		return
	v.add_child(Pal.label(tr("Tu estimación: %d · total real: %d") % [int(_count_result["est"]), int(_count_result["real"])], 36, Pal.TEXT, true))
	v.add_child(Pal.label(str(_count_result["msg"]), 34, Pal.MUTED, true))
	if int(_count_result["prize"]) > 0:
		v.add_child(Pal.pill(tr("+%d Créditos") % int(_count_result["prize"]), Pal.GREEN, 34))


func _finish_count() -> void:
	var tapped: int = view.count_tapped()
	var inside: int = view.count_real_in()
	var est: int = int(round(float(tapped) * view.count_factor()))
	var left: int = int(DataDB.balance.get("conteos_por_dia", 3)) - GameState.counts_today
	var prize: int = GameState.report_count(tapped, inside)
	var msg: String
	if tapped == inside:
		msg = tr("¡Contaste las %d del cuadro! El cuadro es una muestra: por eso la estimación no siempre es igual al total.") % inside
	else:
		msg = tr("En el cuadro había %d y tocaste %d. Otro campo te da otra muestra: el promedio se acerca más.") % [inside, tapped]
	if left <= 0:
		msg += " " + tr("Ya ganaste los premios de conteo de hoy.")
	_count_result = {"est": est, "real": view.count_cells.size(), "msg": msg, "prize": prize}
	call_deferred("_build_card")


# ---------------------------------------------------------------- acciones

func _open_photo() -> void:
	Events.navigate.emit("foto", {"light": view.light, "stain": view.stain, "zoom": maxf(objective, 40.0)})


func _toggle_labels() -> void:
	GameState.show_labels = not GameState.show_labels
	GameState.dirty = true
	call_deferred("refresh")


func _save_sheet() -> void:
	var p: PlateState = GameState.plate
	if p == null:
		return
	var id: String = "atl_" + p.species_id
	if GameState.atlas.has(id):
		Events.navigate.emit("lamina", {"id": id})
		return
	GameState.unlock_atlas(id, p, int(objective))


func _on_touched() -> void:
	var p: PlateState = GameState.plate
	if p == null or p.dormant or p.in_fridge:
		return
	if GameState.pet():
		Events.toast.emit(tr("Vínculo +1 (%d/5 hoy).") % p.pets_today)


func _phototaxis_text(s: float) -> String:
	return tr("Proyecto Fototaxis: mantén el dedo 10 s mientras el alga te sigue (%s s).") % Pal.num(s, 1)


func _on_phototaxis(s: float) -> void:
	GameState.report_phototaxis(s)
	var l: Label = card_box.find_child("Fototaxis", true, false) as Label
	if l != null:
		l.text = _phototaxis_text(s)
