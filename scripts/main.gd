extends Control
## Escena principal: barra superior, pantallas, barra de navegación y capas (avisos, diálogos,
## inicio y resiembra). La lógica del juego vive en GameState.

## Barra de abajo: destino, texto, ícono y pantalla que abre.
const TABS: Array = [
	["placa", "Placa", "ico_placa"], ["microscopio", "Microscopio", "ico_microscopio"], ["medio", "Medio", "ico_medio"],
	["bitacora", "Bitácora", "ico_bitacora"], ["equipo", "Equipo", "ico_equipo"],
]
## Nombre de cada pantalla (para «‹ volver») y botón de la barra que queda marcado.
const SCREENS: Dictionary = {
	"mesa": ["Mesa", ""], "placa": ["Placa", "placa"], "microscopio": ["Microscopio", "microscopio"], "foto": ["Modo foto", "microscopio"],
	"galeria": ["Galería", "microscopio"], "medio": ["Medio", "medio"], "datos": ["Datos científicos", "medio"], "bitacora": ["Bitácora", "bitacora"],
	"lamina": ["Lámina", "bitacora"], "ficha_guia": ["Guía", "bitacora"], "incubadora": ["Incubadora", ""], "ficha": ["Ficha", ""],
	"aparato": ["Aparato", "equipo"], "lista_equipo": ["Lista de equipo", "equipo"], "ajustes": ["Ajustes", ""],
}
const NEEDS_PLATE: Array = ["placa", "microscopio", "foto", "medio", "datos"]

var screens: Dictionary = {}
var nav_buttons: Dictionary = {}
var current: String = "mesa"
var stack: Array = []  ## pantallas anteriores: [nombre, argumentos]
var current_args: Dictionary = {}
var credits_label: Label
var brand: Label
var back_btn: Button
var gear_btn: Button
var top_bar: PanelContainer
var body: MarginContainer
var overlay: Control
var notice: Notice
var onboarding_open: Onboarding = null
var dialog_open: Control = null
var sheet_open: BottomSheet = null
var reseed_open: ReseedGame = null
var _shot_path: String = ""
var _shot_timer: float = -1.0


func _enter_tree() -> void:
	get_tree().node_added.connect(_let_scroll)


func _ready() -> void:
	theme = Pal.build_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_tree().set_quit_on_go_back(false)
	_build_layout()

	Events.toast.connect(func(text: String) -> void: notice.push({"text": text}))
	Events.offline_report.connect(_on_offline_report)
	Events.atlas_moment.connect(_on_atlas_moment)
	Events.credits_changed.connect(func(v: int) -> void: credits_label.text = str(v))
	Events.tutorial_changed.connect(_on_tutorial, CONNECT_DEFERRED)
	Events.plate_updated.connect(_on_plate_updated, CONNECT_DEFERRED)
	Events.navigate.connect(go)
	Events.go_back.connect(back)
	Events.request_new_plate.connect(func() -> void: _open_onboarding(false, true))

	var args: Dictionary = _parse_args()
	if args.has("demo"):
		SaveManager.disabled = true
		_setup_demo(args)
	else:
		SaveManager.load_game()
	credits_label.text = str(GameState.credits)

	if GameState.plates.is_empty() and GameState.bank.is_empty() and not args.has("demo"):
		_open_onboarding(GameState.tutorial_step == 0, false)
	go(str(args.get("screen", "mesa")), _demo_screen_args(args))
	match str(args.get("open", "")):
		"reseed":
			_open_reseed()
		"sembrar":
			_open_onboarding(false, true)
		"nombre":
			_open_onboarding(false, true)
			onboarding_open._choose("s_cerevisiae")
		"conteo":
			(screens["microscopio"] as MicroscopeScreen)._start_count()
		"nueva":
			_on_atlas_moment("atl_b_subtilis")
		"foto":
			(screens["foto"] as PhotoScreen).take_photo.call_deferred()
	if args.has("dark"):
		(screens["placa"] as PlateScreen).plate_view.dark = true
	if args.has("demo") and not args.has("report"):
		notice.queue.clear()
	if args.has("report"):
		notice.queue.clear()
		GameState.catch_up(18000.0)
		if args["report"] == "abierto":
			_on_notice_more(notice.queue.pop_front())
	if args.has("shot"):
		_shot_path = str(args["shot"])
		_shot_timer = float(args.get("wait", "1.5"))


func _parse_args() -> Dictionary:
	var out: Dictionary = {}
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.trim_prefix("--").split("=", true, 1)
		out[kv[0]] = kv[1] if kv.size() > 1 else "1"
	return out


## Partida de muestra para capturas y pruebas: no se guarda.
func _setup_demo(args: Dictionary) -> void:
	GameState.reset_new_game()
	if args.get("demo") == "onboarding":
		_open_onboarding(true, false)
		return
	GameState.tutorial_step = 5
	GameState.lab_tutorial = int(args.get("tutorial", "0"))
	var sid: String = str(args.get("species", "b_subtilis"))
	GameState.start_plate(sid, str(args.get("name", "Heno")))
	var p: PlateState = GameState.plate
	_demo_plate(p, float(args.get("d", "9.5")), float(args.get("s", "64")), float(args.get("w", "28")))
	p.dormant = args.has("dormant")
	p.mold = args.has("mold")
	p.mold_t = p.t_h
	GameState.credits = int(args.get("credits", "480"))
	if args.has("micro"):
		GameState.equipment["microscopio"] = int(args["micro"])
	if args.has("equip"):
		for id: String in str(args["equip"]).split(","):
			GameState.equipment[id] = 1
	if args.has("lab"):
		GameState.reached_stage3 = true
		GameState.unlocked_species.append("a_fischeri")
		GameState.bank = [
			{"nombre": "Heno I", "especie": "b_subtilis", "mutaciones": [], "dias": 7.5, "latencias": 0, "vinculo": 6, "fecha": "2026-12-12"},
			{"nombre": "Clami", "especie": "c_reinhardtii", "mutaciones": [], "dias": 9.1, "latencias": 1, "vinculo": 5, "fecha": "2026-12-19"},
		]
		GameState.start_plate("s_cerevisiae", "Brote")
		_demo_plate(GameState.plate, 6.2, 18.0, 35.0)
		GameState.start_plate("a_fischeri", "Luma")
		_demo_plate(GameState.plate, 15.0, 70.0, 20.0)
		GameState.observe(p)
	if args.has("empty"):
		GameState.pedestal_uid = 0
	GameState.atlas.assign(["atl_b_subtilis", "atl_cardinal", "atl_monod", "atl_curva", "atl_endospora"])
	GameState.atlas_info["atl_b_subtilis"] = {"fecha": "2026-12-12", "placa": "Heno", "aumento": 40}
	Events.plate_updated.emit()


func _demo_plate(p: PlateState, d: float, s: float, w: float) -> void:
	p.d = d
	p.last_floor_d = int(d)
	p.stage = GameState.sim.stage_for(d)
	p.nutrients = s
	p.waste = w
	p.bond_level = 3
	p.bond_xp = 9.0
	p.t_h = 70.0
	for i: int in 70:
		p.history.append([float(i), d * float(i) / 70.0, 100.0 - fmod(float(i) * 7.0, 60.0), float(i) * 0.4])


func _demo_screen_args(args: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for k: String in ["tab", "id", "kind", "zone", "light", "stain"]:
		if args.has(k):
			out[k] = args[k]
	if args.has("uid"):
		out["uid"] = int(args["uid"])
	if args.has("zoom"):
		out["zoom"] = float(args["zoom"])
	return out


## Todo lo que está dentro de una lista deja pasar el arrastre para poder deslizar desde cualquier punto.
## Se exceptúan los controles que usan el arrastre ellos mismos.
func _let_scroll(n: Node) -> void:
	if not n is Control:
		return
	var c: Control = n
	if c is ScrollContainer:
		(c as ScrollContainer).scroll_deadzone = 24
		return
	if c.mouse_filter != Control.MOUSE_FILTER_STOP or c is Range or c is LineEdit or c is MicroscopeView or c is Dropper:
		return
	var up: Node = c.get_parent()
	while up != null and up != self:
		if up is ScrollContainer:
			c.mouse_filter = Control.MOUSE_FILTER_PASS
			return
		up = up.get_parent()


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
	_build_top(col)

	body = MarginContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(body)
	screens["mesa"] = HomeScreen.new()
	screens["placa"] = PlateScreen.new()
	screens["microscopio"] = MicroscopeScreen.new()
	screens["foto"] = PhotoScreen.new()
	screens["galeria"] = GalleryScreen.new()
	screens["medio"] = MediumScreen.new()
	screens["datos"] = MediumDataScreen.new()
	screens["bitacora"] = NotebookScreen.new()
	screens["lamina"] = SheetScreen.new()
	screens["ficha_guia"] = GuideScreen.new()
	screens["incubadora"] = IncubatorScreen.new()
	screens["ficha"] = DishScreen.new()
	screens["aparato"] = DeviceScreen.new()
	screens["lista_equipo"] = EquipmentScreen.new()
	screens["ajustes"] = SettingsScreen.new()
	for k: String in screens.keys():
		var s: Control = screens[k]
		s.visible = false
		body.add_child(s)
	(screens["mesa"] as HomeScreen).zone_changed.connect(func(_z: String) -> void: _sync_bars())
	(screens["placa"] as PlateScreen).open_tab.connect(func(t: String) -> void: go(t, {}))
	(screens["placa"] as PlateScreen).request_reseed.connect(_open_reseed)
	(screens["placa"] as PlateScreen).request_cryo.connect(_confirm_cryo)
	(screens["ajustes"] as SettingsScreen).confirm_reset.connect(_confirm_reset)
	(screens["galeria"] as GalleryScreen).confirm.connect(func(t: String, b: String, yes: String, cb: Callable) -> void:
		show_dialog(t, b, [tr("Cancelar"), yes], func(i: int) -> void:
			if i == 1:
				cb.call()))
	_build_nav(col)

	overlay = Control.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(overlay)
	notice = Notice.new()
	notice.more.connect(_on_notice_more)
	add_child(notice)


func _build_top(col: VBoxContainer) -> void:
	top_bar = Pal.card("BarPanel")
	col.add_child(top_bar)
	var th: HBoxContainer = Pal.hbox(12)
	th.custom_minimum_size = Vector2(0, 116)
	top_bar.add_child(th)
	brand = Pal.title("  Petri", 64)
	brand.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	th.add_child(brand)
	back_btn = Pal.button("", back, "NavButton", 42)
	back_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	back_btn.add_theme_font_override("font", Pal.bold())
	th.add_child(back_btn)
	th.add_child(Pal.spacer())
	th.add_child(Art.img("ico_moneda", 60))
	credits_label = Pal.label("0", 46)
	credits_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	th.add_child(credits_label)
	gear_btn = Pal.button("", func() -> void: go("ajustes", {}), "NavButton")
	gear_btn.custom_minimum_size = Vector2(112, 112)
	var gi: TextureRect = Art.img("ico_engrane", 0)
	gear_btn.add_child(gi)
	gi.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	gi.offset_left = 22
	gi.offset_top = 22
	gi.offset_right = -22
	gi.offset_bottom = -22
	th.add_child(gear_btn)
	th.add_child(Control.new())


func _build_nav(col: VBoxContainer) -> void:
	var nav: PanelContainer = Pal.card("BarPanel")
	var nh: HBoxContainer = Pal.hbox(4)
	nav.add_child(nh)
	for t: Array in TABS:
		var b: Button = Button.new()
		b.theme_type_variation = "NavButton"
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0, 156)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_on_nav.bind(str(t[0])))
		var v: VBoxContainer = VBoxContainer.new()
		v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var g: TextureRect = Art.img(str(t[2]), 72)
		g.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(g)
		var l: Label = Pal.label(tr(str(t[1])), 29)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(l)
		b.add_child(v)
		nh.add_child(b)
		nav_buttons[str(t[0])] = b
	col.add_child(nav)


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


# ---------------------------------------------------------------- navegación

func _on_nav(tab: String) -> void:
	# La barra de abajo siempre deja la Mesa a un «volver» de distancia.
	stack = []
	if tab == "equipo":
		_show("mesa", {"zone": "equipo"})
		return
	stack = [["mesa", {}]]
	if not _show(tab, {}):
		_sync_bars()


## Abre una pantalla y recuerda la anterior para poder volver.
func go(screen: String, args: Dictionary = {}) -> void:
	if screen == "equipo":
		screen = "mesa"
		args = {"zone": "equipo"}
	if not screens.has(screen):
		screen = "mesa"
	if screen == "mesa":
		stack = []
	else:
		# Si la pantalla ya está más abajo en el camino, se regresa a ella en vez de apilar vueltas.
		var seen: int = -1
		for i: int in stack.size():
			if stack[i][0] == screen:
				seen = i
		if seen >= 0:
			stack = stack.slice(0, seen)
		elif current != screen:
			stack.append([current, current_args])
	if not _show(screen, args):
		stack.pop_back()


func back() -> void:
	if stack.is_empty():
		if current != "mesa":
			_show("mesa", {})
		return
	var prev: Array = stack.pop_back()
	if not _show(str(prev[0]), prev[1] as Dictionary):
		back()


func _show(screen: String, args: Dictionary) -> bool:
	if screen in NEEDS_PLATE and GameState.plate == null:
		if onboarding_open == null:
			notice.push({"text": tr("Primero siembra una cepa en la incubadora.")})
			stack = []
			_show("incubadora", {})
			return true
		return false
	current = screen
	current_args = args.duplicate()
	var full: bool = screen == "mesa"
	for side: String in ["left", "right", "top", "bottom"]:
		body.add_theme_constant_override("margin_" + side, 0 if full else (36 if side in ["left", "right"] else 20))
	for k: String in screens.keys():
		(screens[k] as Control).visible = k == screen
	var s: Control = screens[screen]
	if s.has_method("open"):
		s.call("open", args)
	_sync_bars()
	return true


func _sync_bars() -> void:
	if back_btn == null or nav_buttons.size() < TABS.size():
		return
	var home: bool = current == "mesa"
	brand.visible = home
	gear_btn.visible = home
	back_btn.visible = not home
	var prev: String = str(stack[-1][0]) if not stack.is_empty() else "mesa"
	back_btn.text = "‹  " + tr(str(SCREENS[prev][0]))
	var mark: String = str(SCREENS[current][1])
	if home and (screens["mesa"] as HomeScreen).zone == "equipo":
		mark = "equipo"
	for k: String in nav_buttons.keys():
		(nav_buttons[k] as Button).set_pressed_no_signal(k == mark)


# ---------------------------------------------------------------- avisos

func _process(delta: float) -> void:
	if _shot_timer > 0.0:
		_shot_timer -= delta
		if _shot_timer <= 0.0:
			_take_shot()
	if notice.visible:
		var w: float = size.x - 56.0
		var y: float = top_bar.global_position.y + top_bar.size.y + 16.0
		if current == "mesa":
			y = (screens["mesa"] as HomeScreen).scroll.global_position.y + 16.0
		notice.position = Vector2(28, y)
		notice.size = Vector2(w, 0)


func _on_offline_report(report: Dictionary) -> void:
	var items: Array = report["items"]
	if items.is_empty():
		return
	# La franja cuenta lo más urgente; el resto está en «Ver más».
	var first: Dictionary = items[0]
	for it: Dictionary in items:
		if bool(it["alert"]):
			first = it
			break
	var text: String = str(first["title"])
	notice.push({"text": tr("Mientras no estabas, %s.") % text, "color": first["color"], "items": items, "hours": report["hours"]})


func _on_notice_more(n: Dictionary) -> void:
	if n.has("go"):
		go(str(n["go"]), n["args"] as Dictionary)
		return
	if not n.has("items"):
		_open_sheet(BottomSheet.make(tr("Aviso"), "", [{"color": n.get("color", Pal.WATER), "sub": n["text"]}], [[tr("Listo"), Callable(), ""]]))
		return
	var buttons: Array = []
	for it: Dictionary in n["items"]:
		var p: PlateState = GameState.plate_by_uid(int(it["uid"]))
		if bool(it["alert"]) and p != null:
			buttons.append([tr("Ir con %s") % p.pet_name, func() -> void:
				GameState.observe(p)
				go("placa", {}), ""])
			break
	buttons.append([tr("Listo"), Callable(), "FlatButton" if not buttons.is_empty() else ""])
	var h: float = float(n["hours"])
	var ago: String = tr("hace %d h") % int(round(h)) if h < 48.0 else tr("hace %d días") % int(round(h / 24.0))
	_open_sheet(BottomSheet.make(tr("Mientras no estabas"), ago, n["items"], buttons))


func _open_sheet(s: BottomSheet) -> void:
	if sheet_open != null:
		sheet_open.queue_free()
	sheet_open = s
	s.closed.connect(func() -> void:
		if sheet_open == s:
			sheet_open = null)
	overlay.add_child(s)


## Una lámina de organismo se celebra en grande; las de concepto llegan como aviso.
func _on_atlas_moment(id: String) -> void:
	var a: Dictionary = DataDB.atlas[id]
	if str(a["tipo"]) != "organismo":
		notice.push({"text": tr("Nueva lámina en el Atlas: %s") % str(a["corto"]), "color": Pal.LAVENDER, "go": "lamina", "args": {"id": id}})
		return
	var layer: Control = _dialog_layer()
	var v: VBoxContainer = layer.get_meta("box")
	var tag: PanelContainer = Pal.pill(tr("¡Nueva!"), Pal.AMBER, 36)
	tag.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(tag)
	var im: TextureRect = Art.img(id, 460)
	im.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(im)
	var t: Label = Pal.title(str(a["titulo"]), 54, true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var sub: Label = Pal.label(tr("Se guardó en tu Atlas. Ya tienes %d de %d láminas.") % [GameState.atlas.size(), DataDB.atlas_order.size()], 36, Pal.MUTED, true)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)
	_dialog_buttons(layer, v, [tr("Seguir mirando"), tr("Ver lámina")], func(i: int) -> void:
		if i == 1:
			go("lamina", {"id": id}))


func _take_shot() -> void:
	var img: Image = get_viewport().get_texture().get_image()
	img.save_png(_shot_path)
	print("Captura guardada: ", _shot_path)
	get_tree().quit()


## Capa oscura con una tarjeta en el centro; el contenido va en su metadato «box».
func _dialog_layer() -> Control:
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
	var panel: PanelContainer = Pal.panel(Pal.CARD, Pal.LINE, 4, 54, 44)
	panel.custom_minimum_size = Vector2(minf(size.x - 80.0, 960.0), 0)
	center.add_child(panel)
	var v: VBoxContainer = Pal.vbox(22)
	panel.add_child(v)
	layer.set_meta("box", v)
	overlay.add_child(layer)
	dialog_open = layer
	return layer


func _dialog_buttons(layer: Control, v: VBoxContainer, buttons: Array, cb: Callable) -> void:
	var h: HBoxContainer = Pal.hbox(18)
	v.add_child(h)
	for i: int in buttons.size():
		var b: Button = Pal.button(str(buttons[i]), _on_dialog_button.bind(layer, i, cb), "" if i == buttons.size() - 1 else "FlatButton", 36)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(b)


func show_dialog(title: String, text: String, buttons: Array, cb: Callable) -> void:
	var layer: Control = _dialog_layer()
	var v: VBoxContainer = layer.get_meta("box")
	v.add_child(Pal.title(title, 50, true))
	var sc: ScrollContainer = ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	var l: Label = Pal.label(text, 36, Pal.TEXT, true)
	l.resized.connect(func() -> void: sc.custom_minimum_size.y = minf(l.size.y, 1300.0))
	sc.add_child(l)
	_dialog_buttons(layer, v, buttons, cb)


func _on_dialog_button(layer: Control, index: int, cb: Callable) -> void:
	layer.queue_free()
	if dialog_open == layer:
		dialog_open = null
	if cb.is_valid():
		cb.call(index)


# ---------------------------------------------------------------- flujo

func _open_onboarding(first_time: bool, can_cancel: bool) -> void:
	if onboarding_open != null:
		return
	var ob: Onboarding = Onboarding.new()
	onboarding_open = ob
	ob.first_time = first_time
	ob.can_cancel = can_cancel
	ob.done.connect(_on_onboarding_done)
	ob.cancelled.connect(func() -> void: onboarding_open = null)
	overlay.add_child(ob)


func _on_onboarding_done(species_id: String, pet_name: String) -> void:
	var extra: bool = onboarding_open != null and onboarding_open.can_cancel
	onboarding_open = null
	GameState.start_plate(species_id, pet_name)
	if extra:
		go("ficha", {"uid": GameState.plate.uid})
	else:
		go("mesa", {"zone": "mesa"})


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
	if GameState.plate == null and current in NEEDS_PLATE:
		stack = []
		_show("mesa", {"zone": "mesa"})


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
		tr("La colonia madura se congela a −80 °C y queda para siempre en el cajón de la incubadora, con su nombre, rasgos y mutaciones. Su ranura queda libre para una cepa nueva."),
		[tr("Todavía no"), tr("Criopreservar")], func(i: int) -> void:
			if i == 1:
				GameState.cryopreserve()
				stack = []
				go("incubadora", {"tab": "cajon"}))


func _confirm_reset() -> void:
	show_dialog(tr("Borrar partida"), tr("Se borrarán tus placas, tu banco de cepas, tus fotos y tu progreso. No se puede deshacer."),
		[tr("Cancelar"), tr("Borrar")], func(i: int) -> void:
			if i == 1:
				SaveManager.delete_save()
				PhotoStore.remove_all()
				GameState.reset_new_game()
				go("mesa", {"zone": "mesa"})
				Events.credits_changed.emit(0)
				Events.plate_updated.emit()
				_open_onboarding(true, false))


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if dialog_open != null:
			dialog_open.queue_free()
			dialog_open = null
		elif sheet_open != null:
			sheet_open.close()
		elif reseed_open != null:
			reseed_open.queue_free()
		elif onboarding_open != null and onboarding_open.can_cancel:
			onboarding_open.cancel()
		elif current != "mesa" and onboarding_open == null:
			back()
		else:
			SaveManager.save_game()
			get_tree().quit()
