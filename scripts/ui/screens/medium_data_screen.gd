class_name MediumDataScreen
extends ScrollContainer
## Datos científicos del medio: curvas reales de tolerancia con el valor actual y controles.

var t_curve: CurveView
var t_slider: HSlider
var t_label: Label
var ph_curve: CurveView
var salt_label: Label
var salt_bar: Control
var o2_label: Label
var light_box: VBoxContainer
var light_label: Label
var light_buttons: Array[Button] = []
var s_curve: CurveView
var w_curve: CurveView
var _dragging: bool = false


class SaltBar:
	extends Control
	var lo: float = 0.0
	var hi: float = 1.0
	var cur: float = 0.0
	var top: float = 10.0

	func _draw() -> void:
		var font: Font = get_theme_default_font()
		var w: float = size.x
		var y: float = 20.0
		draw_rect(Rect2(0, y, w, 30), Pal.TRACK)
		var x0: float = w * lo / top
		var x1: float = w * hi / top
		draw_rect(Rect2(x0, y, maxf(6.0, x1 - x0), 30), Pal.MINT)
		draw_rect(Rect2(0, y, w, 30), Pal.LINE, false, 2.0)
		var cx: float = w * clampf(cur / top, 0.0, 1.0)
		draw_line(Vector2(cx, 6), Vector2(cx, 64), Pal.TEXT, 4.0)
		draw_string(font, Vector2(0, 100), "0 %", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Pal.MUTED)
		draw_string(font, Vector2(w - 120, 100), "%s %%" % Pal.num(top, 0), HORIZONTAL_ALIGNMENT_RIGHT, 120, 26, Pal.MUTED)


func _ready() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var root: VBoxContainer = Pal.vbox(20)
	add_child(root)
	root.add_child(Pal.label(tr("Datos científicos"), Pal.FS_TITLE))
	root.add_child(Pal.label(tr("Cada curva es la tolerancia real de tu especie (modelo cardinal). El punto es el valor actual."), 30, Pal.MUTED, true))

	# Temperatura.
	var tc: VBoxContainer = _card(root, "ambiente", tr("Temperatura (perilla de la incubadora)"))
	t_curve = CurveView.new()
	tc.add_child(t_curve)
	t_label = Pal.label("", 34)
	tc.add_child(t_label)
	var tr_row: HBoxContainer = Pal.hbox(12)
	tc.add_child(tr_row)
	tr_row.add_child(_btn("-1", func() -> void: GameState.set_temp(GameState.plate.temp_knob - 1.0)))
	t_slider = HSlider.new()
	t_slider.min_value = 0
	t_slider.max_value = 80
	t_slider.step = 1
	t_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t_slider.custom_minimum_size = Vector2(0, 80)
	t_slider.drag_started.connect(func() -> void: _dragging = true)
	t_slider.drag_ended.connect(_on_t_drag_end)
	t_slider.value_changed.connect(_on_t_preview)
	tr_row.add_child(t_slider)
	tr_row.add_child(_btn("+1", func() -> void: GameState.set_temp(GameState.plate.temp_knob + 1.0)))
	tc.add_child(Pal.label(tr("Cambios de más de 10 °C de golpe bajan el Vínculo."), 28, Pal.MUTED, true))

	# pH.
	var pc: VBoxContainer = _card(root, "medio", tr("pH (gotas de amortiguador)"))
	ph_curve = CurveView.new()
	pc.add_child(ph_curve)
	var pr: HBoxContainer = Pal.hbox(12)
	pc.add_child(pr)
	pr.add_child(_wide(tr("Gota ácida (-0,3)"), func() -> void: GameState.add_ph(-float(DataDB.balance["ph_gota"]))))
	pr.add_child(_wide(tr("Gota básica (+0,3)"), func() -> void: GameState.add_ph(float(DataDB.balance["ph_gota"]))))

	# Sal.
	var sc: VBoxContainer = _card(root, "limpieza", tr("Sal (% NaCl)"))
	salt_label = Pal.label("", 34, Pal.TEXT, true)
	sc.add_child(salt_label)
	salt_bar = SaltBar.new()
	salt_bar.custom_minimum_size = Vector2(0, 110)
	sc.add_child(salt_bar)
	var sr: HBoxContainer = Pal.hbox(12)
	sc.add_child(sr)
	sr.add_child(_wide(tr("Diluir (-0,5 %)"), func() -> void: GameState.add_salt(-float(DataDB.balance["sal_paso"]))))
	sr.add_child(_wide(tr("Agregar sal (+0,5 %)"), func() -> void: GameState.add_salt(float(DataDB.balance["sal_paso"]))))

	# Oxígeno.
	var oc: VBoxContainer = _card(root, "o2", tr("Oxígeno"))
	o2_label = Pal.label("", 34, Pal.TEXT, true)
	oc.add_child(o2_label)
	oc.add_child(_wide(tr("Agitar (oxígeno al 100 % por 8 h)"), GameState.oxygenate))

	# Luz.
	light_box = _card(root, "luz", tr("Luz"))
	light_label = Pal.label("", 34, Pal.TEXT, true)
	light_box.add_child(light_label)
	var lr: HBoxContainer = Pal.hbox(12)
	light_box.add_child(lr)
	var names: Array = [tr("Apagada"), tr("Encendida"), tr("Temporizador")]
	for i: int in 3:
		var b: Button = _wide(str(names[i]), GameState.set_light.bind(i))
		light_buttons.append(b)
		lr.add_child(b)

	# Nutrientes y desechos.
	var nc: VBoxContainer = _card(root, "nutrientes", tr("Nutrientes: f(S) = S ÷ (10 + S)"))
	s_curve = CurveView.new()
	nc.add_child(s_curve)
	var wc: VBoxContainer = _card(root, "limpieza", tr("Desechos: f(W) = 1 - (W ÷ 100)²"))
	w_curve = CurveView.new()
	wc.add_child(w_curve)

	Events.plate_updated.connect(refresh)
	visibility_changed.connect(_on_visible)
	refresh()


func _on_visible() -> void:
	if is_visible_in_tree() and GameState.plate != null:
		GameState.unlock_atlas("atl_cardinal")
	refresh()


func _card(root: VBoxContainer, glyph: String, title: String) -> VBoxContainer:
	var c: PanelContainer = Pal.card()
	var v: VBoxContainer = Pal.vbox(12)
	c.add_child(v)
	var h: HBoxContainer = Pal.hbox(14)
	h.add_child(Glyph.make(glyph, 56))
	h.add_child(Pal.label(title, 38, Pal.TEXT, true))
	v.add_child(h)
	root.add_child(c)
	return v


func _btn(text: String, cb: Callable) -> Button:
	var b: Button = Pal.button(text, cb, "FlatButton", 36)
	b.custom_minimum_size = Vector2(110, 100)
	return b


func _wide(text: String, cb: Callable) -> Button:
	var b: Button = Pal.button(text, cb, "", 32)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(0, 104)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return b


func _on_t_preview(v: float) -> void:
	if _dragging and GameState.plate != null:
		t_label.text = tr("Perilla: %d °C (suelta para aplicar)") % int(v)


func _on_t_drag_end(_changed: bool) -> void:
	_dragging = false
	if GameState.plate != null:
		GameState.set_temp(t_slider.value)


func refresh() -> void:
	var p: PlateState = GameState.plate
	if p == null or not is_visible_in_tree():
		return
	var sim: SimCore = GameState.sim
	var sp: Dictionary = GameState.species()
	var tmin: float = sim.t_min(p, sp)
	var topt: float = sim.t_opt(p, sp)
	var tmax: float = sim.t_max(p, sp)
	t_curve.configure(maxf(0.0, tmin - 6.0), tmax + 6.0, func(x: float) -> float: return Cardinal.f(x, tmin, topt, tmax),
		sim.eff_temp(p), "°C", [[tmin, "mín %d" % int(tmin)], [topt, "ópt %d" % int(topt)], [tmax, "máx %d" % int(tmax)]])
	if not _dragging:
		t_slider.set_value_no_signal(p.temp_knob)
		var extra: String = ""
		if p.in_fridge:
			extra = tr(" · en el refrigerador: 4 °C")
		elif p.heat_h > 0.0:
			extra = tr(" · ola de calor: +%d °C") % int(DataDB.balance["ola_calor_extra"])
		elif p.blackout_h > 0.0:
			extra = tr(" · apagón")
		t_label.text = tr("Perilla: %d °C · óptimo %d °C") % [int(p.temp_knob), int(topt)] + extra

	var pmin: float = sim.ph_min(p, sp)
	var popt: float = sim.ph_opt(p, sp)
	var pmax: float = sim.ph_max(p, sp)
	ph_curve.configure(maxf(0.0, pmin - 1.0), minf(14.0, pmax + 1.0), func(x: float) -> float: return Cardinal.f(x, pmin, popt, pmax),
		p.ph, "", [[pmin, "mín " + Pal.num(pmin, 1)], [popt, "ópt " + Pal.num(popt, 1)], [pmax, "máx " + Pal.num(pmax, 1)]], 1)

	var smin: float = sim.salt_min(p, sp)
	var smax: float = sim.salt_max(p, sp)
	var sb: SaltBar = salt_bar as SaltBar
	sb.lo = smin
	sb.hi = smax
	sb.cur = p.salt
	sb.top = maxf(10.0, ceil((smax + 3.0) / 5.0) * 5.0)
	sb.queue_redraw()
	var ok: bool = sim.f_salt(p, sp) > 0.0
	var req: String = tr(" (la necesita)") if bool(sp["sal"]["requiere"]) else ""
	var verif: String = tr(" · dato por verificar") if bool(sp["sal"]["por_verificar"]) else ""
	salt_label.text = tr("Ahora: %s %% · tolera %s-%s %%%s%s · %s") % [Pal.num(p.salt, 1), Pal.num(smin, 1), Pal.num(smax, 1), req, verif, tr("bien") if ok else tr("¡fuera de rango: no crece!")]

	var o2t: String = str(sp["oxigeno"])
	var type_txt: String = {"aerobio": tr("Aerobio: necesita oxígeno."), "facultativo": tr("Anaerobio facultativo: crece mejor con oxígeno."), "aerotolerante": tr("Aerotolerante: no usa oxígeno.")}.get(o2t, "")
	var lvl: int = int(GameState.equipment.get("agitador", 0))
	var state: String = tr("Oxigenado: quedan %s h.") % Pal.num(p.o2_h, 1) if p.o2_h > 0.0 else tr("Sin agitar: el oxígeno bajó.")
	if lvl >= 1:
		state += " " + tr("El agitador orbital lo mantiene solo.")
	o2_label.text = type_txt + " " + state

	var photo: bool = sim.is_phototroph(sp)
	(light_box.get_parent() as Control).visible = true
	if photo:
		var cyc: String = "%d:%d" % [int(sp["luz"]["horas_luz"]), int(sp["luz"]["horas_oscuridad"])]
		light_label.text = tr("Hace fotosíntesis: necesita luz (ciclo %s). Sin luz casi no crece; con luz constante el ambiente baja un poco.") % cyc
		var lamp: int = int(GameState.equipment.get("lampara", 0))
		for i: int in light_buttons.size():
			light_buttons[i].visible = true
			light_buttons[i].disabled = i == PlateState.Light.TIMER and lamp < 1
			light_buttons[i].theme_type_variation = "AccentButton" if p.light_mode == i else ""
		if lamp < 1:
			light_label.text += " " + tr("El temporizador requiere la lámpara (zona Equipo).")
	else:
		light_label.text = tr("No hace fotosíntesis: la luz no le afecta.")
		for b: Button in light_buttons:
			b.visible = false

	s_curve.configure(0.0, 100.0, func(x: float) -> float: return Cardinal.monod(x, float(DataDB.balance["ks_nutrientes"])),
		p.nutrients, "%", [[0.0, "0"], [50.0, "50"], [100.0, "100"]])
	w_curve.configure(0.0, 100.0, func(x: float) -> float: return Cardinal.waste(x),
		p.waste, "%", [[0.0, "0"], [50.0, "50"], [100.0, "100"]])
