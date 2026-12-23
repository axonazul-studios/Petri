class_name NotebookScreen
extends ScrollContainer
## Bitácora: curva de crecimiento, proyectos, Atlas (28 láminas) y Guía de cuidados.

const TABS: Array = [["curva", "Curva"], ["proyectos", "Proyectos"], ["atlas", "Atlas"], ["guia", "Guía"]]

var tab: String = "curva"
var atlas_kind: String = "organismo"
var tabs_box: VBoxContainer
var content: VBoxContainer


func _ready() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var root: VBoxContainer = Pal.vbox(22)
	add_child(root)
	root.add_child(Pal.title(tr("Bitácora"), 58))
	tabs_box = Pal.vbox(0)
	root.add_child(tabs_box)
	content = Pal.vbox(20)
	root.add_child(content)
	Events.plate_updated.connect(_maybe_refresh, CONNECT_DEFERRED)
	Events.atlas_unlocked.connect(func(_id: String) -> void: refresh(), CONNECT_DEFERRED)
	Events.project_completed.connect(func(_id: String) -> void: _maybe_refresh(), CONNECT_DEFERRED)
	visibility_changed.connect(refresh)


func open(args: Dictionary) -> void:
	tab = str(args.get("tab", tab))
	atlas_kind = str(args.get("kind", atlas_kind))
	if args.has("tab"):
		scroll_vertical = 0
	refresh()


func _set_tab(t: String) -> void:
	tab = t
	scroll_vertical = 0
	call_deferred("refresh")


func _maybe_refresh() -> void:
	if is_visible_in_tree() and tab in ["curva", "proyectos"]:
		refresh()


func refresh() -> void:
	if not is_visible_in_tree():
		return
	Pal.clear(tabs_box)
	var items: Array = TABS.map(func(t: Array) -> Array: return [t[0], tr(str(t[1]))])
	tabs_box.add_child(IncubatorScreen.tab_bar(items, tab, _set_tab))
	Pal.clear(content)
	match tab:
		"curva":
			_curve()
		"proyectos":
			_projects()
		"atlas":
			_atlas()
		"guia":
			_guide()


func _curve() -> void:
	var p: PlateState = GameState.plate
	if p == null:
		content.add_child(Pal.label(tr("No hay placa activa."), 34, Pal.MUTED, true))
		return
	content.add_child(PlateChips.new())
	var c: PanelContainer = Pal.card()
	var v: VBoxContainer = Pal.vbox(12)
	c.add_child(v)
	v.add_child(Pal.label(tr("Curva de crecimiento de %s") % p.pet_name, 38))
	var chart: GrowthChart = GrowthChart.new()
	chart.set_history(p.history)
	v.add_child(chart)
	var sp: Dictionary = GameState.species()
	var sim: SimCore = GameState.sim
	var lines: Array[String] = [
		tr("Duplicaciones: %s de %d") % [Pal.num(p.d, 1), int(DataDB.balance["duplicaciones_totales"])],
		tr("Tiempo de duplicación en el juego: %s h (real: %d min)") % [Pal.num(sim.td(p, sp), 2), int(sp["td_real_min"])],
		tr("Ritmo actual: %s duplicaciones por hora") % Pal.num(sim.doublings_per_hour(p, sp), 3),
		tr("Latencias en esta generación: %d · Resiembras: %d") % [p.latencies, p.reseeds],
	]
	if not p.mutations.is_empty():
		var names: Array[String] = []
		for m: String in p.mutations:
			names.append(str(DataDB.mutations.get(m, {}).get("nombre", m)))
		lines.append(tr("Mutaciones: %s") % ", ".join(names))
	v.add_child(Pal.label("\n".join(lines), 32, Pal.TEXT, true))
	content.add_child(c)
	var tip: Label = Pal.label(tr("Las líneas punteadas marcan el paso a cada etapa (3, 8, 13, 18 y 22 duplicaciones)."), 28, Pal.MUTED, true)
	content.add_child(tip)


func _projects() -> void:
	content.add_child(Pal.label(tr("Proyectos activos: %d de 2") % GameState.projects_active.size(), 34))
	for id: String in DataDB.project_order:
		var pr: Dictionary = DataDB.projects[id]
		var c: PanelContainer = Pal.card()
		var v: VBoxContainer = Pal.vbox(8)
		c.add_child(v)
		var h: HBoxContainer = Pal.hbox(10)
		v.add_child(h)
		h.add_child(Pal.label(str(pr["nombre"]), 40))
		h.add_child(Pal.spacer())
		var state: String
		if GameState.projects_done.has(id):
			state = tr("Completado")
		elif GameState.projects_active.has(id):
			state = tr("Activo")
		elif not bool(pr.get("en_juego", false)):
			state = tr("Versión 1.0")
		else:
			state = tr("Disponible")
		h.add_child(Pal.label(state, 30, Pal.MUTED))
		v.add_child(Pal.label(tr("Reto: %s") % str(pr["reto"]), 32, Pal.TEXT, true))
		v.add_child(Pal.label(tr("Premio: %s") % str(pr["recompensa"]), 30, Pal.MUTED, true))
		if GameState.project_available(id) and GameState.projects_active.size() < 2:
			var b: Button = Pal.button(tr("Activar"), _activate.bind(id), "", 32)
			b.custom_minimum_size = Vector2(0, 96)
			v.add_child(b)
		content.add_child(c)


func _activate(id: String) -> void:
	GameState.activate_project(id)
	call_deferred("refresh")


# ---------------------------------------------------------------- atlas

func _atlas() -> void:
	var total: int = DataDB.atlas_order.size()
	var h: HBoxContainer = Pal.hbox(12)
	content.add_child(h)
	h.add_child(Pal.title(tr("Atlas"), 46))
	h.add_child(Pal.spacer())
	h.add_child(Pal.title(tr("%d de %d láminas") % [GameState.atlas.size(), total], 34))
	var bar: MeterCard.Bar = MeterCard.Bar.new()
	bar.color = Pal.MINT
	bar.value = float(GameState.atlas.size()) / float(maxi(1, total))
	bar.custom_minimum_size = Vector2(0, 32)
	content.add_child(bar)
	var items: Array = []
	for k: Array in [["organismo", tr("Organismos")], ["concepto", tr("Conceptos")]]:
		var ids: Array[String] = DataDB.atlas_ids(str(k[0]))
		var have: int = ids.filter(func(id: String) -> bool: return GameState.atlas.has(id)).size()
		items.append([k[0], "%s · %d/%d" % [str(k[1]), have, ids.size()]])
	content.add_child(IncubatorScreen.tab_bar(items, atlas_kind, func(k: String) -> void:
		atlas_kind = k
		call_deferred("refresh")))
	content.add_child(Pal.label(tr("Una lámina por especie: se guarda desde el microscopio.") if atlas_kind == "organismo" else tr("Se ganan cuidando: la primera vez que vives cada cosa."), 32, Pal.MUTED, true))
	var g: GridContainer = Pal.grid(4, 18)
	content.add_child(g)
	for id: String in DataDB.atlas_ids(atlas_kind):
		g.add_child(_atlas_card(id))
	content.add_child(Pal.label(tr("Toca una lámina para leerla. Las que tienen «?» te dicen cómo conseguirlas."), 32, Pal.MUTED, true))


func _atlas_card(id: String) -> Control:
	var has: bool = GameState.atlas.has(id)
	var c: PanelContainer = Pal.panel(Color("#FFFDF8") if has else Color("#EFE8DC"), Pal.LINE if has else Color(Pal.LINE, 0.4), 3 if has else 2, 36, 14)
	c.custom_minimum_size = Vector2(0, 286)
	var v: VBoxContainer = Pal.vbox(6)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	c.add_child(v)
	if has:
		var im: TextureRect = Art.img(id, 160)
		im.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(im)
	else:
		var q: Label = Pal.title("?", 84)
		q.add_theme_color_override("font_color", Color(Pal.LINE, 0.35))
		q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		q.custom_minimum_size = Vector2(0, 160)
		q.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		v.add_child(q)
	var l: Label = Pal.title(str(DataDB.atlas[id]["corto"]) if has else tr("Por descubrir"), 26, true)
	if not has:
		l.add_theme_color_override("font_color", Pal.MUTED)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	if has and GameState.atlas_new.has(id):
		var n: PanelContainer = Pal.pill(tr("Nueva"), Pal.AMBER, 24)
		n.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(n)
	Pal.tap_area(c, func() -> void: Events.navigate.emit("lamina", {"id": id}))
	return c


# ---------------------------------------------------------------- guía

func _guide() -> void:
	var h: HBoxContainer = Pal.hbox(12)
	content.add_child(h)
	h.add_child(Pal.title(tr("Guía de cuidados"), 46))
	h.add_child(Pal.spacer())
	h.add_child(Pal.label(tr("%d de %d especies") % [DataDB.guide.size(), DataDB.species_order.size()], 32, Pal.MUTED))
	content.add_child(Pal.label(tr("Siempre disponible. Cada especie se agrega cuando llega al juego."), 32, Pal.MUTED, true))
	for id: String in DataDB.species_order:
		content.add_child(_guide_row(id))


func _guide_row(id: String) -> Control:
	var sp: Dictionary = DataDB.sp(id)
	var open_it: bool = DataDB.guide.has(id)
	var c: PanelContainer = Pal.panel(Pal.CARD if open_it else Color("#EFE8DC"), Pal.LINE if open_it else Color(Pal.LINE, 0.4), 3 if open_it else 2, 42, 18)
	var h: HBoxContainer = Pal.hbox(22)
	c.add_child(h)
	if open_it:
		h.add_child(Art.mascot(id, "", 130))
	else:
		h.add_child(Art.locked_mascot(id, 130))
	var v: VBoxContainer = Pal.vbox(10)
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(v)
	var t: Label = Pal.title(str(sp["nombre_comun"]), 38, true)
	v.add_child(t)
	if not open_it:
		t.add_theme_color_override("font_color", Pal.MUTED)
		v.add_child(Pal.label(tr("Llega en una versión futura"), 30, Pal.MUTED, true))
		return c
	var f: HFlowContainer = HFlowContainer.new()
	f.add_theme_constant_override("h_separation", 10)
	f.add_theme_constant_override("v_separation", 8)
	v.add_child(f)
	for ch: Variant in DataDB.guide[id]["chips"]:
		f.add_child(Pal.pill(str(ch), Pal.BG, 28))
	var ar: Label = Pal.title("›", 60)
	ar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(ar)
	Pal.tap_area(c, func() -> void: Events.navigate.emit("ficha_guia", {"id": id}))
	return c
