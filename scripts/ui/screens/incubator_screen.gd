class_name IncubatorScreen
extends ScrollContainer
## Incubadora abierta: Estante (6 ranuras) y Cajón a −80 °C (banco de cepas).

var tab: String = "estante"
var content: VBoxContainer
var selected: int = 0
var _timer: float = 0.0


func _ready() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content = Pal.vbox(26)
	add_child(content)
	Events.plate_updated.connect(refresh, CONNECT_DEFERRED)
	visibility_changed.connect(refresh)


func open(args: Dictionary) -> void:
	tab = str(args.get("tab", "estante"))
	selected = clampi(selected, 0, maxi(0, GameState.bank.size() - 1))
	refresh()


func refresh() -> void:
	if not is_visible_in_tree():
		return
	Pal.clear(content)
	content.add_child(tab_bar([["estante", tr("Estante")], ["cajon", tr("Cajón · −80 °C")]], tab, _set_tab))
	if tab == "cajon":
		_drawer()
	else:
		_shelf()


static func tab_bar(items: Array, current: String, cb: Callable) -> Control:
	var pill: PanelContainer = Pal.panel(Pal.CARD, Pal.LINE, 3, 54, 10)
	var h: HBoxContainer = Pal.hbox(8)
	pill.add_child(h)
	for it: Array in items:
		var on: bool = str(it[0]) == current
		var b: Button = Pal.button(str(it[1]), cb.bind(str(it[0])), "", 34)
		b.custom_minimum_size = Vector2(0, 100)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for st: String in ["normal", "hover"]:
			b.add_theme_stylebox_override(st, Pal.box(Pal.MINT if on else Color(0, 0, 0, 0), Pal.LINE if on else Color(0, 0, 0, 0), 3 if on else 0, 42, 4))
		h.add_child(b)
	return pill


func _set_tab(t: String) -> void:
	tab = t
	call_deferred("refresh")


func _shelf() -> void:
	var h: HBoxContainer = Pal.hbox(12)
	content.add_child(h)
	h.add_child(Pal.title(tr("Incubadora"), 58))
	h.add_child(Pal.spacer())
	h.add_child(Pal.label(tr("%d de %d ranuras") % [GameState.plates.size(), GameState.slot_count()], 32, Pal.MUTED))
	var box: PanelContainer = Pal.panel(Pal.GLASS, Pal.LINE, 5, 64, 30)
	content.add_child(box)
	var g: GridContainer = Pal.grid(2, 28)
	box.add_child(g)
	var open_n: int = GameState.slot_count()
	for i: int in int(DataDB.balance.get("ranuras_total", 6)):
		if i < open_n:
			var p: PlateState = GameState.plate_in_slot(i)
			g.add_child(_plate_card(p) if p != null else _free_card())
		else:
			g.add_child(_locked_card(i - open_n))
	content.add_child(Pal.label(tr("Toca una caja para ver su ficha. Cada placa conserva la temperatura que le pusiste."), 30, Pal.MUTED, true))


func _cell(bg: Color, border: Color, dashed: bool = false) -> Array:
	var c: PanelContainer = Pal.panel(bg, border, 0 if dashed else 3, 46, 20)
	c.custom_minimum_size = Vector2(0, 430)
	var v: VBoxContainer = Pal.vbox(8)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	c.add_child(v)
	return [c, v]


func _center_label(v: VBoxContainer, text: String, fs: int, col: Color, wrap: bool = true) -> Label:
	var l: Label = Pal.label(text, fs, col, wrap)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	return l


func _plate_card(p: PlateState) -> Control:
	var a: Array = _cell(Color(1, 1, 1, 0.4), Pal.LINE)
	var v: VBoxContainer = a[1]
	var sp: Dictionary = DataDB.sp(p.species_id)
	var alert: String = GameState.alert_for(p)
	var tags: HBoxContainer = Pal.hbox(8)
	tags.custom_minimum_size = Vector2(0, 48)
	v.add_child(tags)
	if p.uid == GameState.pedestal_uid:
		tags.add_child(Pal.pill(tr("En pedestal"), Pal.MINT, 24))
	tags.add_child(Pal.spacer())
	if alert != "":
		tags.add_child(Pal.pill("!", Pal.AMBER, 30))
	var dish: PlateView = PlateView.new()
	dish.mini = true
	dish.custom_minimum_size = Vector2(0, 230)
	dish.set_plate(p, sp)
	v.add_child(dish)
	var pl: PanelContainer = Pal.pill(p.pet_name, Pal.CARD, 34)
	pl.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(pl)
	_center_label(v, str(sp["nombre_cientifico"]), 28, Pal.MUTED)
	var state: String = alert.substr(0, 1).to_upper() + alert.substr(1) if alert != "" else (tr("A 4 °C, en pausa") if p.in_fridge else tr("Día %d · %d °C · bien") % [p.day_index() + 1, int(p.temp_knob)])
	_center_label(v, state, 28, Pal.ALERT if alert != "" else Pal.MUTED)
	Pal.tap_area(a[0], func() -> void: Events.navigate.emit("ficha", {"uid": p.uid}))
	return a[0]


class DashCircle:
	extends Control
	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var r: float = minf(size.x, size.y) * 0.5 - 6.0
		draw_circle(c, r, Pal.CARD)
		for i: int in 22:
			var a: float = TAU * float(i) / 22.0
			draw_arc(c, r, a, a + TAU / 40.0, 5, Pal.LINE, 5.0, true)
		draw_line(c + Vector2(-34, 0), c + Vector2(34, 0), Pal.LINE, 8.0, true)
		draw_line(c + Vector2(0, -34), c + Vector2(0, 34), Pal.LINE, 8.0, true)


func _free_card() -> Control:
	var a: Array = _cell(Color(0, 0, 0, 0), Pal.LINE, true)
	var v: VBoxContainer = a[1]
	var d: DashCircle = DashCircle.new()
	d.custom_minimum_size = Vector2(0, 230)
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(d)
	var pl: PanelContainer = Pal.pill(tr("Libre"), Pal.CARD, 34)
	pl.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(pl)
	_center_label(v, tr("Siembra una cepa nueva"), 28, Pal.MUTED)
	Pal.tap_area(a[0], func() -> void: Events.request_new_plate.emit())
	return a[0]


func _locked_card(order: int) -> Control:
	var a: Array = _cell(Pal.DISABLED, Color("#A9B1AD"))
	var v: VBoxContainer = a[1]
	var info: Dictionary = GameState.locked_slot_info(order)
	var lock: Glyph = Glyph.make("candado", 96)
	lock.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(lock)
	var t: Label = _center_label(v, tr("Ranura bloqueada"), 32, Pal.MUTED)
	t.add_theme_font_override("font", Pal.bold())
	_center_label(v, str(info.get("texto", "")), 28, Pal.MUTED)
	var cost: int = int(info.get("costo", 0))
	if cost > 0:
		if bool(info["listo"]):
			var b: Button = Pal.button(tr("Abrir · %d") % cost, GameState.buy_slot, "", 30)
			b.custom_minimum_size = Vector2(0, 90)
			v.add_child(b)
		else:
			_center_label(v, tr("y %d Créditos") % cost, 28, Pal.MUTED)
	return a[0]


# ---------------------------------------------------------------- cajón

class Tube:
	extends Control
	var cap: Color = Pal.AMBER
	var empty: bool = false

	func _draw() -> void:
		var c: Vector2 = Vector2(size.x * 0.5, 0)
		if empty:
			var st: StyleBoxFlat = Pal.box(Color(0, 0, 0, 0), Color(Pal.LINE, 0.5), 3, 16, 0)
			st.draw_center = false
			draw_style_box(st, Rect2(c + Vector2(-17, 28), Vector2(34, 84)))
			return
		draw_style_box(Pal.box(Color("#E4EEF3"), Pal.LINE, 4, 17, 0), Rect2(c + Vector2(-19, 26), Vector2(38, 88)))
		draw_style_box(Pal.box(Color("#E6D3A3"), Color(0, 0, 0, 0), 0, 11, 0), Rect2(c + Vector2(-12, 72), Vector2(24, 36)))
		draw_style_box(Pal.box(cap, Pal.LINE, 4, 8, 0), Rect2(c + Vector2(-23, 4), Vector2(46, 28)))


func _drawer() -> void:
	var h: HBoxContainer = Pal.hbox(12)
	content.add_child(h)
	h.add_child(Pal.title(tr("Banco de cepas"), 58))
	h.add_child(Pal.spacer())
	var t80: PanelContainer = Pal.pill("−80 °C", Color("#33463F"), 34)
	(t80.get_child(0) as Label).add_theme_color_override("font_color", Color("#9FD3F0"))
	h.add_child(t80)
	var mult: float = (GameState.credit_mult() - 1.0) * 100.0
	content.add_child(Pal.label(tr("%d de %d · bono de Créditos +%s %%") % [GameState.bank.size(), GameState.BANK_MAX, Pal.num(mult, 0)], 34, Pal.MUTED, true))
	var box: PanelContainer = Pal.panel(Color("#E4EEF3"), Pal.LINE, 5, 54, 26)
	content.add_child(box)
	var g: GridContainer = Pal.grid(4, 20)
	box.add_child(g)
	for i: int in GameState.BANK_MAX:
		var has: bool = i < GameState.bank.size()
		var c: PanelContainer
		if has:
			var on: bool = i == selected
			c = Pal.panel(Pal.MINT if on else Pal.CARD, Pal.LINE, 7 if on else 3, 38, 10)
		else:
			c = Pal.panel(Color(1, 1, 1, 0.25), Color(Pal.LINE, 0.35), 2, 38, 10)
		c.custom_minimum_size = Vector2(0, 196)
		var v: VBoxContainer = Pal.vbox(6)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		c.add_child(v)
		var tube: Tube = Tube.new()
		tube.custom_minimum_size = Vector2(0, 120)
		tube.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tube.empty = not has
		v.add_child(tube)
		if has:
			var e: Dictionary = GameState.bank[i]
			tube.cap = _cap_color(str(e["especie"]))
			var l: Label = Pal.label(str(e["nombre"]), 26)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.clip_text = true
			l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			v.add_child(l)
			Pal.tap_area(c, _select.bind(i))
		g.add_child(c)
	if GameState.bank.is_empty():
		content.add_child(Pal.label(tr("Aún está vacío. Lleva una colonia hasta madura (22 duplicaciones) y guárdala: se conserva para siempre con su nombre, rasgos y mutaciones."), 34, Pal.MUTED, true))
	elif selected < GameState.bank.size():
		_bank_card(selected)


static func _cap_color(sid: String) -> Color:
	return {"b_subtilis": Pal.AMBER, "s_cerevisiae": Pal.LAVENDER, "c_reinhardtii": Color("#A9DA8E"), "a_fischeri": Color("#7FE0D0")}.get(sid, Pal.WATER)


func _select(i: int) -> void:
	selected = i
	call_deferred("refresh")


func _bank_card(i: int) -> void:
	var entry: Dictionary = GameState.bank[i]
	var sp: Dictionary = DataDB.sp(str(entry["especie"]))
	var c: PanelContainer = Pal.panel(Pal.CARD, Pal.LINE, 3, 48, 34)
	content.add_child(c)
	var v: VBoxContainer = Pal.vbox(14)
	c.add_child(v)
	v.add_child(Pal.title(str(entry["nombre"]), 48))
	v.add_child(Pal.label("%s · %s" % [str(sp.get("nombre_comun", "")), str(sp.get("nombre_cientifico", ""))], 32, Pal.MUTED, true))
	var muts: Array = entry.get("mutaciones", [])
	var mt: String = tr("sin mutaciones")
	if not muts.is_empty():
		var names: Array[String] = []
		for m: Variant in muts:
			names.append(str(DataDB.mutations.get(str(m), {}).get("nombre", m)))
		mt = ", ".join(names)
	v.add_child(Pal.label(tr("Maduró en %s días · %d latencias · Vínculo %d · %s · %s") % [Pal.num(float(entry["dias"]), 1), int(entry["latencias"]), int(entry["vinculo"]), mt, Pal.date(str(entry["fecha"]))], 32, Pal.TEXT, true))
	var b: Button = Pal.button(tr("Descongelar en ranura libre"), _thaw.bind(i), "", 36)
	b.disabled = GameState.free_slot() < 0
	v.add_child(b)
	var note: String = tr("No hay ranuras libres. Guarda una placa madura o abre otra ranura.") if GameState.free_slot() < 0 else tr("Pasa al estante, en la ranura libre. Una copia sigue congelada.")
	var l: Label = Pal.label(note, 30, Pal.MUTED, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)


func _thaw(i: int) -> void:
	if GameState.thaw(i):
		tab = "estante"
		call_deferred("refresh")
