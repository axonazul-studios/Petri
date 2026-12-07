extends Control
## Escena principal: barra superior, pantallas, barra de navegación y capas (avisos, diálogos,
## inicio y resiembra). La lógica del juego vive en GameState.

const TABS: Array = [
	["placa", "Placa", "placa"], ["microscopio", "Microscopio", "microscopio"], ["medio", "Medio", "medio"],
	["bitacora", "Bitácora", "bitacora"], ["laboratorio", "Lab", "laboratorio"],
]

var screens: Dictionary = {}
var nav_buttons: Dictionary = {}
var current_tab: String = "placa"
var credits_label: Label
var overlay: Control
var toast_panel: PanelContainer
var toast_label: Label
var toast_queue: Array[String] = []
var toast_time: float = 0.0
var onboarding_open: bool = false
var dialog_open: Control = null
var reseed_open: ReseedGame = null
var _shot_path: String = ""
var _shot_timer: float = -1.0


func _ready() -> void:
	theme = Pal.build_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_tree().set_quit_on_go_back(false)
	_build_layout()

	var args: Dictionary = _parse_args()
	if args.has("demo"):
		SaveManager.disabled = true
		_setup_demo(args)
	else:
		SaveManager.load_game()

	Events.toast.connect(_queue_toast)
	Events.credits_changed.connect(func(v: int) -> void: credits_label.text = str(v))
	Events.tutorial_changed.connect(_on_tutorial, CONNECT_DEFERRED)
	Events.plate_updated.connect(_on_plate_updated, CONNECT_DEFERRED)
	credits_label.text = str(GameState.credits)

	if GameState.plate == null and not args.has("demo"):
		_open_onboarding(GameState.tutorial_step == 0 and GameState.bank.is_empty())
	_switch(str(args.get("screen", "placa")))
	if str(args.get("open", "")) == "reseed":
		_open_reseed()
	if args.has("dark"):
		(screens["placa"] as PlateScreen).plate_view.dark = true
	if args.has("shot"):
		_shot_path = str(args["shot"])
		_shot_timer = 1.5


func _parse_args() -> Dictionary:
	var out: Dictionary = {}
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.trim_prefix("--").split("=", true, 1)
		out[kv[0]] = kv[1] if kv.size() > 1 else "1"
	return out


func _setup_demo(args: Dictionary) -> void:
	GameState.reset_new_game()
	if args.get("demo") == "onboarding":
		_open_onboarding(true)
		return
	var sid: String = str(args.get("species", "b_subtilis"))
	GameState.start_plate(sid, str(args.get("name", "Heno")))
	GameState.plate.d = float(args.get("d", "9.5"))
	GameState.plate.last_floor_d = int(GameState.plate.d)
	GameState.plate.stage = GameState.sim.stage_for(GameState.plate.d)
	GameState.plate.nutrients = float(args.get("s", "64"))
	GameState.plate.waste = float(args.get("w", "28"))
	GameState.plate.bond_level = 3
	GameState.plate.bond_xp = 9.0
	GameState.plate.t_h = 70.0
	GameState.plate.dormant = args.has("dormant")
	GameState.plate.mold = args.has("mold")
	GameState.plate.mold_t = GameState.plate.t_h
	GameState.credits = 480
	GameState.tutorial_step = 5
	for i: int in 70:
		GameState.plate.history.append([float(i), GameState.plate.d * float(i) / 70.0, 100.0 - fmod(float(i) * 7.0, 60.0), float(i) * 0.4])
	GameState.atlas.assign(["atl_b_subtilis", "atl_cardinal", "atl_monod", "atl_curva"])
	Events.plate_updated.emit()


# ---------------------------------------------------------------- layout

func _build_layout() -> void:
	var bg: ColorRect = ColorRect.new()
	bg.color = Pal.BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var safe: MarginContainer = MarginContainer.new()
	safe.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var m: Vector4 = _safe_margins()
	safe.add_theme_constant_override("margin_left", int(m.x))
	safe.add_theme_constant_override("margin_top", int(m.y))
	safe.add_theme_constant_override("margin_right", int(m.z))
	safe.add_theme_constant_override("margin_bottom", int(m.w))
	add_child(safe)

	var col: VBoxContainer = VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	safe.add_child(col)

	var top: PanelContainer = Pal.card("BarPanel")
	var th: HBoxContainer = Pal.hbox(12)
	top.add_child(th)
	var title: Label = Pal.label("Petri", 60)
	th.add_child(title)
	th.add_child(Pal.spacer())
	th.add_child(Glyph.make("creditos", 56))
	credits_label = Pal.label("0", 44)
	th.add_child(credits_label)
	col.add_child(top)

	var body: MarginContainer = MarginContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for side: String in ["left", "right", "top", "bottom"]:
		body.add_theme_constant_override("margin_" + side, 28 if side in ["left", "right"] else 16)
	col.add_child(body)
	screens["placa"] = PlateScreen.new()
	screens["microscopio"] = MicroscopeScreen.new()
	screens["medio"] = MediumScreen.new()
	screens["bitacora"] = NotebookScreen.new()
	screens["laboratorio"] = LabScreen.new()
	for k: String in screens.keys():
		var s: Control = screens[k]
		s.visible = false
		body.add_child(s)
	(screens["placa"] as PlateScreen).open_tab.connect(_switch)
	(screens["placa"] as PlateScreen).request_reseed.connect(_open_reseed)
	(screens["placa"] as PlateScreen).request_cryo.connect(_confirm_cryo)
	(screens["bitacora"] as NotebookScreen).show_dialog.connect(func(t: String, b: String) -> void: show_dialog(t, b, [tr("Cerrar")], Callable()))
	(screens["laboratorio"] as LabScreen).confirm_reset.connect(_confirm_reset)

	var nav: PanelContainer = Pal.card("BarPanel")
	var nh: HBoxContainer = Pal.hbox(4)
	nav.add_child(nh)
	for t: Array in TABS:
		var b: Button = Button.new()
		b.theme_type_variation = "NavButton"
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0, 150)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_switch.bind(str(t[0])))
		var v: VBoxContainer = VBoxContainer.new()
		v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var g: Glyph = Glyph.make(str(t[2]), 64)
		g.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(g)
		var l: Label = Pal.label(tr(str(t[1])), 26)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(l)
		b.add_child(v)
		nh.add_child(b)
		nav_buttons[str(t[0])] = b
	col.add_child(nav)

	overlay = Control.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(overlay)

	toast_panel = Pal.card("HintPanel")
	toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_label = Pal.label("", 34, Pal.TEXT, true)
	toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_panel.add_child(toast_label)
	toast_panel.visible = false
	add_child(toast_panel)


func _safe_margins() -> Vector4:
	if not OS.has_feature("mobile"):
		return Vector4.ZERO
	var screen: Vector2 = Vector2(DisplayServer.screen_get_size())
	var safe_r: Rect2 = Rect2(DisplayServer.get_display_safe_area())
	var vp: Vector2 = get_viewport_rect().size
	if screen.x <= 0.0 or screen.y <= 0.0:
		return Vector4.ZERO
	var k: Vector2 = vp / screen
	return Vector4(safe_r.position.x * k.x, safe_r.position.y * k.y,
		(screen.x - safe_r.end.x) * k.x, (screen.y - safe_r.end.y) * k.y)


func _switch(tab: String) -> void:
	if not screens.has(tab):
		tab = "placa"
	current_tab = tab
	for k: String in screens.keys():
		(screens[k] as Control).visible = k == tab
		(nav_buttons[k] as Button).set_pressed_no_signal(k == tab)


# ---------------------------------------------------------------- avisos

func _queue_toast(text: String) -> void:
	if toast_queue.size() >= 5:
		toast_queue.pop_front()
	toast_queue.append(text)


func _process(delta: float) -> void:
	if _shot_timer > 0.0:
		_shot_timer -= delta
		if _shot_timer <= 0.0:
			_take_shot()
	if toast_time > 0.0:
		toast_time -= delta
		if toast_time <= 0.4:
			toast_panel.modulate.a = maxf(0.0, toast_time / 0.4)
		if toast_time <= 0.0:
			toast_panel.visible = false
	elif not toast_queue.is_empty():
		var text: String = toast_queue.pop_front()
		toast_label.text = text
		toast_panel.visible = true
		toast_panel.modulate.a = 1.0
		var w: float = size.x - 80.0
		toast_panel.custom_minimum_size = Vector2(w, 0)
		toast_panel.size = Vector2(w, 0)
		toast_panel.position = Vector2(40, _safe_margins().y + 140)
		toast_time = clampf(2.0 + float(text.length()) * 0.035, 2.5, 6.0)


func _take_shot() -> void:
	var img: Image = get_viewport().get_texture().get_image()
	img.save_png(_shot_path)

	print("Captura guardada: ", _shot_path)
	get_tree().quit()


func show_dialog(title: String, body: String, buttons: Array, cb: Callable) -> void:
	if dialog_open != null:
		dialog_open.queue_free()
	var layer: Control = Control.new()
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim: ColorRect = ColorRect.new()
	dim.color = Color(0.1, 0.15, 0.13, 0.45)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(center)
	var panel: PanelContainer = Pal.card()
	panel.custom_minimum_size = Vector2(minf(size.x - 80.0, 960.0), 0)
	center.add_child(panel)
	var v: VBoxContainer = Pal.vbox(22)
	panel.add_child(v)
	v.add_child(Pal.label(title, 50, Pal.TEXT, true))
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(0, minf(1200.0, 90.0 + float(body.length()) * 0.9))
	v.add_child(scroll)
	scroll.add_child(Pal.label(body, 36, Pal.TEXT, true))
	var h: HBoxContainer = Pal.hbox(14)
	v.add_child(h)
	for i: int in buttons.size():
		var b: Button = Pal.button(str(buttons[i]), _on_dialog_button.bind(layer, i, cb), "AccentButton" if i == buttons.size() - 1 else "FlatButton", 36)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(b)
	overlay.add_child(layer)
	dialog_open = layer


func _on_dialog_button(layer: Control, index: int, cb: Callable) -> void:
	layer.queue_free()
	if dialog_open == layer:
		dialog_open = null
	if cb.is_valid():
		cb.call(index)


# ---------------------------------------------------------------- flujo

func _open_onboarding(first_time: bool) -> void:
	if onboarding_open:
		return
	onboarding_open = true
	var ob: Onboarding = Onboarding.new()
	ob.first_time = first_time
	ob.done.connect(_on_onboarding_done)
	overlay.add_child(ob)


func _on_onboarding_done(species_id: String, pet_name: String) -> void:
	onboarding_open = false
	GameState.start_plate(species_id, pet_name)
	_switch("placa")


func _on_tutorial(step: int) -> void:
	if step == 2:
		var sp: Dictionary = GameState.species()
		var body: String = "\n\n".join([
			tr("Nutrientes: el medio que come. Bájalo y crece más lento; en cero entra en latencia."),
			tr("Ambiente: qué tan cómodas son la temperatura, el pH, la sal, el oxígeno y la luz para su especie."),
			tr("Limpieza: los desechos frenan el crecimiento. Resiembra en medio nuevo cuando se ensucie."),
			tr("Vínculo: sube cuando la cuidas y la acaricias (máx. 5 caricias al día)."),
		])
		show_dialog(tr("Tus 4 medidores"), body + "\n\n" + tr("%s duplica cada %s h de juego cuando todo está bien.") % [GameState.plate.pet_name, Pal.num(float(sp["td_juego_h"]), 1)], [tr("¡Listo!")], func(_i: int) -> void:
			GameState.set_tutorial(3)
			GameState.tutorial_division()
			GameState.set_tutorial(4))


func _on_plate_updated() -> void:
	credits_label.text = str(GameState.credits)
	if GameState.plate == null and not onboarding_open:
		_open_onboarding(false)


func _open_reseed() -> void:
	if GameState.plate == null or reseed_open != null:
		return
	if GameState.plate.in_fridge:
		Events.toast.emit(tr("Primero saca la placa del refrigerador."))
		return
	var g: ReseedGame = ReseedGame.new()
	g.plate = GameState.plate
	g.sp = GameState.species()
	g.finished.connect(func(cont: bool) -> void: GameState.reseed(cont))
	g.tree_exited.connect(func() -> void:
		reseed_open = null
		GameState.paused_by_ui = false)
	GameState.paused_by_ui = true
	reseed_open = g
	overlay.add_child(g)


func _confirm_cryo() -> void:
	var p: PlateState = GameState.plate
	if p == null:
		return
	show_dialog(tr("Criopreservar a %s") % p.pet_name,
		tr("La colonia madura se congela a -80 °C y queda en tu banco de cepas para siempre, con su nombre, rasgos y mutaciones. Después eliges una nueva cepa."),
		[tr("Todavía no"), tr("Criopreservar")], func(i: int) -> void:
			if i == 1:
				GameState.cryopreserve())


func _confirm_reset() -> void:
	show_dialog(tr("Borrar partida"), tr("Se borrará tu placa, tu banco de cepas y tu progreso. No se puede deshacer."),
		[tr("Cancelar"), tr("Borrar")], func(i: int) -> void:
			if i == 1:
				SaveManager.delete_save()
				GameState.reset_new_game()
				_switch("placa")
				Events.plate_updated.emit())


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if dialog_open != null:
			dialog_open.queue_free()
			dialog_open = null
		elif reseed_open != null:
			reseed_open.queue_free()
		elif current_tab != "placa":
			_switch("placa")
		else:
			SaveManager.save_game()
			get_tree().quit()
