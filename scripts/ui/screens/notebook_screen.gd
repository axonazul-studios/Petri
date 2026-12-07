class_name NotebookScreen
extends ScrollContainer
## Bitácora: curva de crecimiento, proyectos, banco de cepas y Atlas.

signal show_dialog(title: String, body: String)

var tab: String = "curva"
var tab_buttons: Dictionary = {}
var content: VBoxContainer


func _ready() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var root: VBoxContainer = Pal.vbox(20)
	add_child(root)
	root.add_child(Pal.label(tr("Bitácora"), Pal.FS_TITLE))
	var tabs: HBoxContainer = Pal.hbox(10)
	root.add_child(tabs)
	for t: Array in [["curva", "Curva"], ["proyectos", "Proyectos"], ["banco", "Banco"], ["atlas", "Atlas"]]:
		var b: Button = Pal.button(tr(str(t[1])), _set_tab.bind(str(t[0])), "FlatButton", 32)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 96)
		tabs.add_child(b)
		tab_buttons[str(t[0])] = b
	content = Pal.vbox(18)
	root.add_child(content)
	Events.plate_updated.connect(_maybe_refresh, CONNECT_DEFERRED)
	Events.atlas_unlocked.connect(func(_id: String) -> void: _maybe_refresh(), CONNECT_DEFERRED)
	Events.project_completed.connect(func(_id: String) -> void: _maybe_refresh(), CONNECT_DEFERRED)
	visibility_changed.connect(refresh)
	refresh()


func _set_tab(t: String) -> void:
	tab = t
	call_deferred("refresh")


func _maybe_refresh() -> void:
	if is_visible_in_tree() and tab != "atlas":
		refresh()


func refresh() -> void:
	if not is_visible_in_tree():
		return
	for k: String in tab_buttons.keys():
		(tab_buttons[k] as Button).theme_type_variation = "" if k == tab else "FlatButton"
	Pal.clear(content)
	match tab:
		"curva":
			_curve()
		"proyectos":
			_projects()
		"banco":
			_bank()
		"atlas":
			_atlas()


func _curve() -> void:
	var p: PlateState = GameState.plate
	if p == null:
		content.add_child(Pal.label(tr("No hay placa activa."), 34, Pal.MUTED, true))
		return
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


func _bank() -> void:
	var mult: float = (GameState.credit_mult() - 1.0) * 100.0
	content.add_child(Pal.label(tr("Banco de cepas a -80 °C: %d de 16 · bono de Créditos +%s %%") % [GameState.bank.size(), Pal.num(mult, 0)], 34, Pal.TEXT, true))
	if GameState.bank.is_empty():
		content.add_child(Pal.label(tr("Aún está vacío. Lleva una colonia hasta madura (22 duplicaciones) y criopreservala: se guarda para siempre con su nombre, rasgos y mutaciones."), 32, Pal.MUTED, true))
		return
	for e: Variant in GameState.bank:
		var entry: Dictionary = e
		var sp: Dictionary = DataDB.sp(str(entry["especie"]))
		var c: PanelContainer = Pal.card()
		var v: VBoxContainer = Pal.vbox(6)
		c.add_child(v)
		v.add_child(Pal.label(str(entry["nombre"]), 40))
		v.add_child(Pal.label("%s · %s" % [str(sp.get("nombre_comun", "")), str(sp.get("nombre_cientifico", ""))], 30, Pal.MUTED, true))
		var muts: Array = entry.get("mutaciones", [])
		var mt: String = tr("sin mutaciones")
		if not muts.is_empty():
			var names: Array[String] = []
			for m: Variant in muts:
				names.append(str(DataDB.mutations.get(str(m), {}).get("nombre", m)))
			mt = ", ".join(names)
		v.add_child(Pal.label(tr("Madura en %s días · %d latencias · Vínculo %d · %s · %s") % [Pal.num(float(entry["dias"]), 1), int(entry["latencias"]), int(entry["vinculo"]), mt, str(entry["fecha"])], 30, Pal.TEXT, true))
		content.add_child(c)


func _atlas() -> void:
	content.add_child(Pal.label(tr("Láminas: %d de %d") % [GameState.atlas.size(), DataDB.atlas_order.size()], 34))
	for id: String in DataDB.atlas_order:
		var a: Dictionary = DataDB.atlas[id]
		var unlocked: bool = GameState.atlas.has(id)
		var c: PanelContainer = Pal.card()
		var h: HBoxContainer = Pal.hbox(16)
		c.add_child(h)
		h.add_child(Glyph.make("bitacora" if unlocked else "candado", 64))
		var v: VBoxContainer = Pal.vbox(4)
		h.add_child(v)
		if unlocked:
			v.add_child(Pal.label(str(a["titulo"]), 38, Pal.TEXT, true))
			v.add_child(Pal.label(str(a["subtitulo"]), 28, Pal.MUTED, true))
			var b: Button = Pal.button(tr("Leer"), func() -> void: show_dialog.emit(str(a["titulo"]), str(a["texto"]) + "\n\n" + tr("Ilustración y texto pendientes de revisión científica.")), "FlatButton", 30)
			b.custom_minimum_size = Vector2(180, 90)
			h.add_child(b)
		else:
			v.add_child(Pal.label("???", 38, Pal.MUTED))
			v.add_child(Pal.label(tr("Cómo: %s") % str(a["como"]), 28, Pal.MUTED, true))
		content.add_child(c)
