class_name HomeScreen
extends VBoxContainer
## Laboratorio: selector de zona (Archivo · Mesa · Equipo), escena y panel de abajo.

signal zone_changed(zone: String)

const ZONES: Array = [["archivo", "Archivo"], ["mesa", "Mesa"], ["equipo", "Equipo"]]
const TUTORIAL: Array = [
	{"zona": "mesa", "id": "pedestal", "titulo": "Esta es tu placa en el pedestal", "texto": "Lo que brilla se puede tocar. Toca la placa para cuidar a %s."},
	{"zona": "mesa", "id": "incubadora", "titulo": "La incubadora guarda tus placas", "texto": "Ábrela para ver todas tus cajas. Cuando una necesite atención, aquí aparecerá un aviso."},
	{"zona": "mesa", "id": "microscopio", "titulo": "Mira de cerca en el microscopio", "texto": "Cambia el aumento y la luz, cuenta células y toma fotos. Ahí también guardas láminas para tu Atlas."},
	{"zona": "archivo", "id": "bitacora", "titulo": "Tu cuaderno está en el Archivo", "texto": "En la Bitácora están la curva de crecimiento, tus proyectos, el Atlas y la Guía para cuidar a cada especie."},
	{"zona": "equipo", "id": "refrigerador", "titulo": "Aquí viven tus aparatos", "texto": "Las siluetas son aparatos que aún no tienes. Se compran con los Créditos que ganas cuidando."},
]

var zone: String = "mesa"
var zone_buttons: Dictionary = {}
var scroll: ScrollContainer
var view: SceneView
var panel: VBoxContainer
var prev_btn: Button
var next_btn: Button


func _ready() -> void:
	add_theme_constant_override("separation", 0)
	var strip: PanelContainer = PanelContainer.new()
	var st: StyleBoxFlat = Pal.box(Pal.WALL, Pal.WALL, 0, 0, 0)
	st.content_margin_left = 44
	st.content_margin_right = 44
	st.content_margin_top = 14
	st.content_margin_bottom = 18
	strip.add_theme_stylebox_override("panel", st)
	add_child(strip)
	var pill: PanelContainer = Pal.panel(Pal.CARD, Pal.LINE, 3, 58, 10)
	strip.add_child(pill)
	var h: HBoxContainer = Pal.hbox(8)
	pill.add_child(h)
	for z: Array in ZONES:
		var b: Button = Pal.button(tr(str(z[1])), set_zone.bind(str(z[0])), "", 36)
		b.custom_minimum_size = Vector2(0, 92)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.toggle_mode = true
		b.add_theme_stylebox_override("normal", Pal.box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 48, 4))
		b.add_theme_stylebox_override("hover", Pal.box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 48, 4))
		b.add_theme_stylebox_override("pressed", Pal.box(Pal.MINT, Pal.LINE, 3, 48, 4))
		b.add_theme_stylebox_override("hover_pressed", Pal.box(Pal.MINT, Pal.LINE, 3, 48, 4))
		h.add_child(b)
		zone_buttons[str(z[0])] = b

	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(scroll)
	var col: VBoxContainer = Pal.vbox(0)
	scroll.add_child(col)
	view = SceneView.new()
	view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	view.tapped.connect(_on_tapped)
	view.swiped.connect(_step_zone)
	col.add_child(view)
	prev_btn = _arrow("‹", -1)
	next_btn = _arrow("›", 1)
	view.add_child(prev_btn)
	view.add_child(next_btn)
	view.resized.connect(_place_arrows)

	var m: MarginContainer = MarginContainer.new()
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side: String in ["left", "right"]:
		m.add_theme_constant_override("margin_" + side, 44)
	m.add_theme_constant_override("margin_top", 32)
	m.add_theme_constant_override("margin_bottom", 32)
	col.add_child(m)
	panel = Pal.vbox(24)
	m.add_child(panel)

	Events.plate_updated.connect(refresh, CONNECT_DEFERRED)
	Events.credits_changed.connect(func(_v: int) -> void: refresh(), CONNECT_DEFERRED)
	Events.lab_tutorial_changed.connect(func(_s: int) -> void: _apply_tutorial(), CONNECT_DEFERRED)
	visibility_changed.connect(refresh)
	set_zone("mesa")


func _arrow(text: String, dir: int) -> Button:
	var b: Button = Pal.button(text, _step_zone.bind(dir), "", 64)
	b.add_theme_stylebox_override("normal", Pal.box(Pal.CARD, Pal.LINE, 3, 62, 0))
	b.add_theme_stylebox_override("hover", Pal.box(Pal.CARD, Pal.LINE, 3, 62, 0))
	b.add_theme_stylebox_override("pressed", Pal.box(Pal.MINT, Pal.LINE, 3, 62, 0))
	b.custom_minimum_size = Vector2(122, 122)
	b.size = Vector2(122, 122)
	return b


func _place_arrows() -> void:
	var y: float = 336.0 * view.k()
	prev_btn.position = Vector2(22, y)
	next_btn.position = Vector2(view.size.x - 144, y)


func _step_zone(dir: int) -> void:
	var ids: Array = ZONES.map(func(z: Array) -> String: return str(z[0]))
	var i: int = ids.find(zone) + dir
	if i >= 0 and i < ids.size():
		set_zone(ids[i])


func set_zone(z: String) -> void:
	zone = z
	for id: String in zone_buttons.keys():
		(zone_buttons[id] as Button).set_pressed_no_signal(id == z)
	view.zone = z
	prev_btn.visible = z != "archivo"
	next_btn.visible = z != "equipo"
	scroll.scroll_vertical = 0
	zone_changed.emit(z)
	call_deferred("refresh")


func open(args: Dictionary) -> void:
	if args.has("zone"):
		set_zone(str(args["zone"]))
	_apply_tutorial()


func _apply_tutorial() -> void:
	var step: int = GameState.lab_tutorial
	if step >= 1 and step <= TUTORIAL.size() and GameState.plate != null:
		var z: String = str(TUTORIAL[step - 1]["zona"])
		if zone != z:
			set_zone(z)
	refresh()


func _set_step(step: int) -> void:
	GameState.lab_tutorial = step if step <= TUTORIAL.size() else 0
	GameState.dirty = true
	SaveManager.request_save()
	if GameState.lab_tutorial == 0:
		set_zone("mesa")
	Events.lab_tutorial_changed.emit(GameState.lab_tutorial)


func _on_tapped(id: String) -> void:
	var step: int = GameState.lab_tutorial
	if step >= 1 and step <= TUTORIAL.size() and str(TUTORIAL[step - 1]["id"]) == id:
		_set_step(step + 1)
	match id:
		"pedestal":
			if GameState.pedestal() != null:
				GameState.observe(GameState.pedestal())
				Events.navigate.emit("placa", {})
			else:
				Events.navigate.emit("incubadora", {})
		"incubadora":
			Events.navigate.emit("incubadora", {})
		"microscopio":
			Events.navigate.emit("microscopio", {})
		"proyectos":
			Events.navigate.emit("bitacora", {"tab": "proyectos"})
		"bitacora":
			Events.navigate.emit("bitacora", {"tab": "curva"})
		_:
			Events.navigate.emit("aparato", {"id": id})


func refresh() -> void:
	if not is_visible_in_tree():
		return
	Pal.clear(panel)
	var step: int = GameState.lab_tutorial
	view.glow_id = ""
	view.front.queue_redraw()
	if step >= 1 and step <= TUTORIAL.size() and GameState.plate != null:
		var t: Dictionary = TUTORIAL[step - 1]
		if zone == str(t["zona"]):
			view.glow_id = str(t["id"])
			_tutorial_card(step, t)
			return
	match zone:
		"archivo":
			_archive_panel()
		"equipo":
			_equipment_panel()
		_:
			_bench_panel()


func _tutorial_card(step: int, t: Dictionary) -> void:
	var c: PanelContainer = Pal.panel(Pal.CARD, Pal.AMBER, 6, 50, 34)
	var sb: StyleBoxFlat = c.get_theme_stylebox("panel") as StyleBoxFlat
	sb.shadow_color = Color("#F6D9A8")
	sb.shadow_size = 12
	panel.add_child(c)
	var v: VBoxContainer = Pal.vbox(20)
	c.add_child(v)
	var h: HBoxContainer = Pal.hbox(10)
	v.add_child(h)
	h.add_child(Pal.label(tr("Tutorial · paso %d de %d") % [step, TUTORIAL.size()], 30, Pal.MUTED))
	h.add_child(Pal.spacer())
	for i: int in TUTORIAL.size():
		var dot: Panel = Panel.new()
		dot.custom_minimum_size = Vector2(56 if i == step - 1 else 22, 22)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		dot.add_theme_stylebox_override("panel", Pal.box(Pal.AMBER if i < step else Pal.TRACK, Pal.LINE, 2, 11, 0))
		h.add_child(dot)
	v.add_child(Pal.title(tr(str(t["titulo"])), 42, true))
	var txt: String = tr(str(t["texto"]))
	if txt.contains("%s"):
		var p: PlateState = GameState.pedestal() if GameState.pedestal() != null else GameState.plate
		txt = txt % p.pet_name
	v.add_child(Pal.label(txt, 34, Pal.TEXT, true))
	var br: HBoxContainer = Pal.hbox(20)
	v.add_child(br)
	br.add_child(_btn(tr("Saltar tutorial"), func() -> void: _set_step(99), "FlatButton"))
	br.add_child(_btn(tr("Siguiente") if step < TUTORIAL.size() else tr("Terminar"), func() -> void: _set_step(step + 1)))


func _btn(text: String, cb: Callable, variation: String = "") -> Button:
	var b: Button = Pal.button(text, cb, variation, 34)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return b


func _head(title: String, right: String) -> void:
	var h: HBoxContainer = Pal.hbox(12)
	h.add_child(Pal.title(title, 54))
	h.add_child(Pal.spacer())
	h.add_child(Pal.label(right, 32, Pal.MUTED))
	panel.add_child(h)


func _bench_panel() -> void:
	var p: PlateState = GameState.pedestal()
	if p != null:
		_head(p.pet_name, tr("En el pedestal · Día %d") % (p.day_index() + 1))
		if not GameState.interactive:
			panel.add_child(Pal.label(tr("Usa los botones para todo:"), 34, Pal.MUTED, true))
		var row: HBoxContainer = Pal.hbox(20)
		panel.add_child(row)
		row.add_child(_btn(tr("Cuidar"), _on_tapped.bind("pedestal")))
		row.add_child(_btn(tr("Incubadora"), _on_tapped.bind("incubadora"), "FlatButton"))
		row.add_child(_btn(tr("Microscopio"), _on_tapped.bind("microscopio"), "FlatButton"))
	else:
		panel.add_child(Pal.title(tr("El pedestal está vacío"), 54, true))
		panel.add_child(Pal.label(tr("Abre la incubadora, elige una placa y toca «Poner en pedestal» para tenerla siempre a la vista."), 34, Pal.MUTED, true))
		panel.add_child(_btn(tr("Abrir incubadora"), _on_tapped.bind("incubadora")))
	for q: PlateState in GameState._sorted_plates():
		var a: String = GameState.alert_for(q)
		if a != "":
			panel.add_child(alert_row(q, a))


static func alert_row(q: PlateState, text: String) -> Control:
	var c: PanelContainer = Pal.panel(Pal.PEACH, Pal.LINE, 3, 40, 18)
	var h: HBoxContainer = Pal.hbox(22)
	c.add_child(h)
	var dot: PanelContainer = Pal.pill("!", Pal.AMBER, 34)
	h.add_child(dot)
	var l: Label = Pal.label("%s %s (%s)" % [q.pet_name, text, GameState.where_text(q)], 34, Pal.TEXT, true)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(l)
	var see: Label = Pal.title(TranslationServer.translate("Ver"), 34)
	see.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(see)
	Pal.tap_area(c, func() -> void:
		if q.uid == GameState.pedestal_uid:
			GameState.observe(q)
			Events.navigate.emit("placa", {})
		else:
			Events.navigate.emit("ficha", {"uid": q.uid}))
	return c


func _archive_panel() -> void:
	panel.add_child(Pal.title(tr("Archivo"), 54))
	panel.add_child(Pal.label(tr("Tu cuaderno de laboratorio: curva de crecimiento, proyectos, Atlas y Guía. Las cepas congeladas están en el cajón de la incubadora."), 34, Pal.MUTED, true))
	var row: HBoxContainer = Pal.hbox(20)
	panel.add_child(row)
	row.add_child(_btn(tr("Bitácora"), func() -> void: Events.navigate.emit("bitacora", {"tab": "curva"})))
	row.add_child(_btn(tr("Proyectos"), func() -> void: Events.navigate.emit("bitacora", {"tab": "proyectos"}), "FlatButton"))
	var row2: HBoxContainer = Pal.hbox(20)
	panel.add_child(row2)
	row2.add_child(_btn(tr("Atlas"), func() -> void: Events.navigate.emit("bitacora", {"tab": "atlas"}), "FlatButton"))
	row2.add_child(_btn(tr("Guía"), func() -> void: Events.navigate.emit("bitacora", {"tab": "guia"}), "FlatButton"))


func _equipment_panel() -> void:
	_head(tr("Equipo"), tr("%d Créditos") % GameState.credits)
	panel.add_child(Pal.label(tr("Toca un aparato para mejorarlo. Las siluetas punteadas son aparatos que aún no tienes."), 34, Pal.MUTED, true))
	panel.add_child(_btn(tr("Ver lista de equipo"), func() -> void: Events.navigate.emit("lista_equipo", {}), "FlatButton"))
