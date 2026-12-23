class_name PlateScreen
extends ScrollContainer
## Pantalla Placa: nombre y etapa, 4 medidores, placa animada y acciones.

signal open_tab(tab: String)
signal request_reseed
signal request_cryo

var name_label: Label
var species_label: Label
var stage_label: Label
var stage_bar: MeterCard.Bar
var time_label: Label
var status_label: Label
var hint_panel: PanelContainer
var hint_label: Label
var hint_button: Button
var meters: Dictionary = {}
var plate_view: PlateView
var tray: PanelContainer
var tray_box: HBoxContainer
var secondary: HFlowContainer
var _sec_refresh: float = 0.0


func _ready() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var root: VBoxContainer = Pal.vbox(20)
	add_child(root)
	root.add_child(PlateChips.new())

	hint_panel = Pal.card("HintPanel")
	var hv: VBoxContainer = Pal.vbox(12)
	hint_panel.add_child(hv)
	hint_label = Pal.label("", 36, Pal.TEXT, true)
	hv.add_child(hint_label)
	hint_button = Pal.button(tr("Entendido"), _on_hint_button, "FlatButton", 34)
	hv.add_child(hint_button)
	root.add_child(hint_panel)

	var head: PanelContainer = Pal.card()
	var hvb: VBoxContainer = Pal.vbox(6)
	head.add_child(hvb)
	var row: HBoxContainer = Pal.hbox(12)
	hvb.add_child(row)
	name_label = Pal.title("", Pal.FS_TITLE)
	row.add_child(name_label)
	row.add_child(Pal.spacer())
	time_label = Pal.label("", 30, Pal.MUTED)
	row.add_child(time_label)
	species_label = Pal.label("", 32, Pal.MUTED, true)
	hvb.add_child(species_label)
	stage_label = Pal.label("", 36)
	hvb.add_child(stage_label)
	stage_bar = MeterCard.Bar.new()
	stage_bar.color = Pal.LAVENDER
	stage_bar.custom_minimum_size = Vector2(0, 22)
	hvb.add_child(stage_bar)
	status_label = Pal.label("", 32, Pal.ALERT, true)
	hvb.add_child(status_label)
	root.add_child(head)

	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 16)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_child(grid)
	var defs: Array = [
		["nutrientes", "Nutrientes", Pal.AMBER], ["ambiente", "Ambiente", Pal.WATER],
		["limpieza", "Limpieza", Pal.MINT], ["vinculo", "Vínculo", Pal.LAVENDER],
	]
	for d: Array in defs:
		var m: MeterCard = MeterCard.new(str(d[0]), tr(str(d[1])), d[2] as Color)
		meters[str(d[0])] = m
		grid.add_child(m)

	tray = Pal.card()
	var tv: VBoxContainer = Pal.vbox(10)
	tray.add_child(tv)
	tv.add_child(Pal.label(tr("Arrastra un gotero hasta la placa (o tócalo)."), 32, Pal.MUTED, true))
	tray_box = Pal.hbox(12)
	tv.add_child(tray_box)
	tray.visible = false
	root.add_child(tray)

	plate_view = PlateView.new()
	plate_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	plate_view.custom_minimum_size = Vector2(0, 820)
	plate_view.tapped.connect(_on_plate_tapped)
	plate_view.dropped.connect(_on_dropped)
	root.add_child(plate_view)

	var actions: GridContainer = GridContainer.new()
	actions.columns = 2
	actions.add_theme_constant_override("h_separation", 16)
	actions.add_theme_constant_override("v_separation", 16)
	actions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_child(actions)
	actions.add_child(Pal.icon_button("nutrientes", tr("Alimentar"), _toggle_tray))
	actions.add_child(Pal.icon_button("medio", tr("Ajustar medio"), func() -> void: open_tab.emit("medio")))
	actions.add_child(Pal.icon_button("o2", tr("Agitar"), GameState.oxygenate))
	actions.add_child(Pal.icon_button("asa", tr("Resembrar"), func() -> void: request_reseed.emit()))

	secondary = HFlowContainer.new()
	secondary.add_theme_constant_override("h_separation", 14)
	secondary.add_theme_constant_override("v_separation", 14)
	secondary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_child(secondary)

	var foot: Label = Pal.label(tr("Toca la placa para acariciar (gota de glucosa o luz)."), 28, Pal.MUTED, true)
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(foot)

	Events.plate_updated.connect(refresh, CONNECT_DEFERRED)
	Events.plate_created.connect(refresh, CONNECT_DEFERRED)
	Events.tutorial_changed.connect(func(_s: int) -> void: refresh(), CONNECT_DEFERRED)
	visibility_changed.connect(refresh)
	refresh()


func _process(delta: float) -> void:
	_sec_refresh += delta
	if _sec_refresh >= 1.0 and is_visible_in_tree():
		_sec_refresh = 0.0
		_refresh_time()


func _refresh_time() -> void:
	var p: PlateState = GameState.plate
	if p == null:
		return
	var txt: String = tr("Día %d · %d h") % [p.day_index() + 1, int(fmod(p.t_h, 24.0))]
	if GameState.speed > 1.0:
		txt += " · ×%d" % int(GameState.speed)
	time_label.text = txt


func refresh() -> void:
	var p: PlateState = GameState.plate
	var sim: SimCore = GameState.sim
	_refresh_hint()
	if p == null:
		return
	var sp: Dictionary = GameState.species()
	name_label.text = p.pet_name
	species_label.text = "%s · %s" % [str(sp["nombre_comun"]), str(sp["nombre_cientifico"])]
	stage_label.text = tr("Etapa %d de 5 · %s · %s duplicaciones") % [p.stage, DataDB.stage_name(p.stage), Pal.num(p.d, 1)]
	stage_bar.value = sim.stage_progress(p.d) if not sim.is_mature(p) else 1.0
	stage_bar.queue_redraw()
	_refresh_time()
	status_label.text = _status_text(p, sp)
	status_label.visible = status_label.text != ""

	var m: Dictionary = GameState.meters()
	var s: float = float(m["nutrientes"])
	(meters["nutrientes"] as MeterCard).set_value(str(int(round(s))), s / 100.0,
		tr("Bien") if s >= 60.0 else (tr("Regular") if s >= 25.0 else tr("Bajo: alimenta")), s < 25.0)
	var a: float = float(m["ambiente"])
	(meters["ambiente"] as MeterCard).set_value(str(int(round(a))), a / 100.0, _ambient_hint(p, sp), a < 40.0)
	var c: float = float(m["limpieza"])
	(meters["limpieza"] as MeterCard).set_value(str(int(round(c))), c / 100.0,
		tr("Limpia") if c >= 60.0 else (tr("Regular") if c >= 40.0 else tr("Sucia: resiembra")), c < 40.0)
	(meters["vinculo"] as MeterCard).set_value(tr("Nv %d") % int(m["vinculo"]), float(m["vinculo_prog"]),
		tr("Caricias hoy: %d/5") % p.pets_today, false)

	plate_view.set_plate(p, sp)
	_build_tray()
	_build_secondary(p, sp)


func _status_text(p: PlateState, sp: Dictionary) -> String:
	var sim: SimCore = GameState.sim
	var lines: Array[String] = []
	if sim.is_mature(p):
		lines.append(tr("¡Colonia madura! Ya puedes criopreservarla en tu banco de cepas."))
	if p.in_fridge:
		var left: float = (sim.fridge_limit_h(GameState.equipment) - p.fridge_h) / 24.0
		lines.append(tr("En el refrigerador (4 °C): pausa total. Quedan %s días.") % Pal.num(left, 1))
	if p.dormant:
		lines.append(tr("En latencia (%s). Restablece nutrientes y ambiente: germinará en 30 min de juego.") % str(sp["latencia"]).to_lower())
	elif p.spore_h > 0.0:
		lines.append(tr("Esporulación por estrés: germina sola en un rato."))
	elif p.stress_h > 0.0 and not p.in_fridge:
		lines.append(tr("Atención: condiciones malas. En %s h entrará en latencia.") % Pal.num(maxf(0.0, float(DataDB.balance["latencia_horas"]) - p.stress_h), 1))
	if p.mold:
		lines.append(tr("Moho en el borde: retíralo con el asa (2 h) o resiembra.") if sim.can_remove_mold(p) else tr("Moho en el borde: resiembra para quitarlo."))
	if p.intruders:
		lines.append(tr("Colonias intrusas: resiembra desde la zona limpia."))
	if p.phage:
		lines.append(tr("Bacteriófago: calvas en la colonia. Resiembra."))
	if p.heat_h > 0.0:
		lines.append(tr("Ola de calor: la placa está %d °C más caliente. Baja la perilla o refrigera.") % int(DataDB.balance["ola_calor_extra"]))
	if p.blackout_h > 0.0:
		lines.append(tr("Apagón: la incubadora se enfría a %d °C.") % int(DataDB.balance["temp_ambiente_lab"]))
	if p.wrong_medium_h > 0.0:
		lines.append(tr("Le diste un medio equivocado: el ambiente baja un poco por unas horas."))
	return "\n".join(lines)


func _ambient_hint(p: PlateState, sp: Dictionary) -> String:
	var sim: SimCore = GameState.sim
	var factors: Array = [
		[sim.f_temp(p, sp), tr("Temperatura") + " %s °C" % Pal.num(sim.eff_temp(p), 0)],
		[sim.f_ph(p, sp), "pH %s" % Pal.num(p.ph, 1)],
		[sim.f_salt(p, sp), tr("Sal") + " %s %%" % Pal.num(p.salt, 1)],
		[sim.f_o2(p, sp), tr("Falta oxígeno")],
		[sim.f_light(p, sp), tr("Luz")],
	]
	var worst: Array = factors[0]
	for f: Array in factors:
		if float(f[0]) < float(worst[0]):
			worst = f
	if float(worst[0]) >= 0.95:
		return tr("Cómodo")
	return tr("Revisa: %s") % str(worst[1])


func _build_tray() -> void:
	Pal.clear(tray_box)
	for mid: String in GameState.unlocked_media:
		var d: Dropper = Dropper.new()
		d.medium_id = mid
		d.text = DataDB.medium_name(mid)
		d.custom_minimum_size = Vector2(0, 110)
		d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		d.focus_mode = Control.FOCUS_NONE
		d.add_theme_font_size_override("font_size", 34)
		d.pressed.connect(_on_dropped.bind(mid))
		tray_box.add_child(d)


func _build_secondary(p: PlateState, sp: Dictionary) -> void:
	Pal.clear(secondary)
	var sim: SimCore = GameState.sim
	if sim.is_mature(p):
		secondary.add_child(_small(tr("Criopreservar (-80 °C)"), func() -> void: request_cryo.emit(), "AccentButton"))
	secondary.add_child(_small(tr("Sacar del refrigerador") if p.in_fridge else tr("Refrigerar"), GameState.toggle_fridge))
	if sim.is_phototroph(sp):
		var names: Array = [tr("Luz: apagada"), tr("Luz: encendida"), tr("Luz: temporizador")]
		secondary.add_child(_small(str(names[p.light_mode]), func() -> void: open_tab.emit("medio")))
	if p.mold and sim.can_remove_mold(p):
		secondary.add_child(_small(tr("Retirar moho con el asa"), GameState.remove_mold, "AccentButton"))
	if str(sp["id"]) == "a_fischeri":
		secondary.add_child(_small(tr("Encender la luz") if plate_view.dark else tr("Apagar la luz"), _toggle_dark))
		if plate_view.dark:
			secondary.add_child(_small(tr("Fotografiar"), _photo, "AccentButton"))


func _small(text: String, cb: Callable, variation: String = "FlatButton") -> Button:
	var bt: Button = Pal.button(text, cb, variation, 34)
	bt.custom_minimum_size = Vector2(0, 100)
	return bt


func _toggle_tray() -> void:
	tray.visible = not tray.visible


func _on_dropped(medium_id: String) -> void:
	GameState.feed(medium_id)
	plate_view.react(plate_view.size * 0.5)
	tray.visible = false


func _on_plate_tapped(pos: Vector2) -> void:
	var p: PlateState = GameState.plate
	if p == null:
		return
	if p.dormant or p.in_fridge:
		plate_view.react(pos)
		Events.toast.emit(tr("Ahora no responde: está en pausa."))
		return
	plate_view.react(pos)
	if GameState.pet():
		var sp: Dictionary = GameState.species()
		var how: String = tr("nada hacia la gota") if bool(sp["movil"]) else (tr("brota y hace burbujas") if str(sp["arte"]["forma"]) == "levadura" else tr("responde creciendo"))
		if GameState.sim.is_phototroph(sp):
			how = tr("nada hacia la luz")
		Events.toast.emit(tr("%s %s. Vínculo +1 (%d/5 hoy).") % [p.pet_name, how, p.pets_today])
	else:
		Events.toast.emit(tr("Ya la acariciaste 5 veces hoy."))


func _toggle_dark() -> void:
	plate_view.dark = not plate_view.dark
	call_deferred("refresh")


func _photo() -> void:
	var p: PlateState = GameState.plate
	if p != null and p.stage >= 4:
		GameState.unlock_atlas("atl_quorum")
		Events.toast.emit(tr("¡Foto a oscuras! La colonia densa brilla por detección de quórum."))
	else:
		Events.toast.emit(tr("Aún no brilla: necesita una colonia densa (etapa 4)."))


func _refresh_hint() -> void:
	var p: PlateState = GameState.plate
	var step: int = GameState.tutorial_step
	hint_panel.visible = false
	hint_button.visible = false
	if p == null:
		return
	var sp: Dictionary = GameState.species()
	match step:
		1:
			hint_panel.visible = true
			hint_label.text = tr("Primer cuidado: toca «Alimentar» y arrastra el gotero de %s hasta la placa de %s.") % [DataDB.medium_name(str(sp["medio"])), p.pet_name]
		4:
			hint_panel.visible = true
			hint_button.visible = true
			hint_label.text = tr("Abre el Microscopio para verla de cerca y toca para ver cómo responde. Vuelve 2 o 3 veces al día: crece de verdad mientras no estás.")


func _on_hint_button() -> void:
	if GameState.tutorial_step == 4:
		GameState.set_tutorial(5)
	call_deferred("refresh")
