class_name MediumScreen
extends ScrollContainer
## Medio: una sola barra de comodidad y una fila por factor con su zona verde.
## Los números y las curvas están en «Ver datos científicos» (MediumDataScreen).

const ROWS: Array = [
	["calor", "Calor", "calor", "#FBE3DA"], ["acidez", "Acidez", "acidez", "#FBF1C9"], ["sal", "Sal", "sal", "#E3EEF2"],
	["aire", "Aire", "aire", "#E4F0F4"], ["comida", "Comida", "comida", "#F7E9CF"], ["luz", "Luz", "luz", "#FFF3C4"],
]
const T_STEP: float = 2.0

var title_label: Label
var hero: PanelContainer
var pet_box: Control
var gauge: Gauge
var bubble: PanelContainer
var bubble_label: RichTextLabel
var rows: Dictionary = {}
var reward: PanelContainer
var reward_label: Label
var _pet_key: String = ""


class Gauge:
	extends Control
	var value: float = 0.0
	var shown: float = -1.0

	func _process(delta: float) -> void:
		if absf(shown - value) > 0.001 and is_visible_in_tree():
			shown = value if shown < 0.0 else move_toward(shown, value, maxf(0.15, absf(shown - value) * 4.0) * delta)
			queue_redraw()

	func _draw() -> void:
		var w: float = 42.0
		var r: float = minf(size.x * 0.5 - w * 0.5 - 16.0, size.y - w - 60.0)
		var c: Vector2 = Vector2(size.x * 0.5, r + w * 0.5 + 16.0)
		for s: Array in [[0.0, 0.35, Color("#F2C4B5")], [0.35, 0.65, Pal.PEACH], [0.65, 1.0, Pal.GREEN]]:
			var a0: float = PI + PI * float(s[0]) + 0.03
			var a1: float = PI + PI * float(s[1]) - 0.03
			draw_arc(c, r, a0, a1, 40, s[2] as Color, w, true)
			for a: float in [a0, a1]:
				draw_circle(c + Vector2(cos(a), sin(a)) * r, w * 0.5, s[2] as Color)
		for i: int in 11:
			var t: float = PI + PI * float(i) / 10.0
			draw_circle(c + Vector2(cos(t), sin(t)) * r, 4.0, Color(Pal.LINE, 0.35))
		var at: float = PI + PI * clampf(shown, 0.0, 1.0)
		var m: Vector2 = c + Vector2(cos(at), sin(at)) * r
		draw_circle(m, 34.0, Pal.CARD)
		draw_arc(m, 34.0, 0, TAU, 40, Pal.LINE, 6.0, true)
		draw_texture_rect(Art.tex("ico_corazon"), Rect2(m - Vector2(20, 20), Vector2(40, 40)), false, Color.WHITE if shown > 0.95 else Color(1.0, 0.86, 0.62))
		draw_string(Pal.bold(), Vector2(0, c.y - 26), "%d%%" % int(round(clampf(shown, 0.0, 1.0) * 100.0)), HORIZONTAL_ALIGNMENT_CENTER, size.x, 84, Pal.TEXT)
		draw_string(Pal.bold(), Vector2(0, c.y + 22), tr("comodidad"), HORIZONTAL_ALIGNMENT_CENTER, size.x, 32, Pal.MUTED)


class Track:
	extends Control
	var pos: float = 0.5
	var lo: float = 0.3
	var hi: float = 0.7
	var ok: bool = true
	var shown: float = -1.0

	func set_state(p: float, l: float, h: float, good: bool) -> void:
		pos = clampf(p, 0.0, 1.0)
		lo = clampf(l, 0.0, 1.0)
		hi = clampf(h, 0.0, 1.0)
		ok = good
		if shown < 0.0:
			shown = pos
		queue_redraw()

	func _process(delta: float) -> void:
		if absf(shown - pos) > 0.001 and is_visible_in_tree():
			shown = move_toward(shown, pos, maxf(0.3, absf(shown - pos) * 6.0) * delta)
			queue_redraw()

	func _draw() -> void:
		var y: float = size.y * 0.5
		var x0: float = 26.0
		var w: float = size.x - 52.0
		draw_style_box(Pal.box(Pal.TRACK, Pal.LINE, 3, 14, 0), Rect2(x0 - 14, y - 14, w + 28, 28))
		var gx: float = x0 + w * lo - 11.0
		var gw: float = maxf(24.0, w * (hi - lo) + 22.0)
		draw_style_box(Pal.box(Pal.GREEN, Pal.GREEN, 0, 11, 0), Rect2(gx, y - 11, gw, 22))
		var hc: Vector2 = Vector2(gx + gw * 0.5, y)
		draw_texture_rect(Art.tex("ico_corazon"), Rect2(hc - Vector2(13, 13), Vector2(26, 26)), false, Color(1, 1, 1, 0.9))
		var k: Vector2 = Vector2(x0 + w * maxf(shown, 0.0), y)
		draw_circle(k + Vector2(0, 4), 26.0, Color(Pal.LINE, 0.25))
		draw_circle(k, 26.0, Pal.CARD if ok else Pal.AMBER)
		draw_arc(k, 26.0, 0, TAU, 36, Pal.LINE, 5.0, true)
		draw_circle(k + Vector2(-8, -8), 6.0, Color(1, 1, 1, 0.8))


func _ready() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var root: VBoxContainer = Pal.vbox(18)
	add_child(root)
	root.add_child(PlateChips.new())
	var h: HBoxContainer = Pal.hbox(12)
	root.add_child(h)
	title_label = Pal.title("", 58)
	title_label.clip_text = true
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	h.add_child(title_label)
	var data_btn: Button = Pal.chip(tr("Ver datos científicos"), false, func() -> void: Events.navigate.emit("datos", {}), 30)
	data_btn.custom_minimum_size.y = 76
	data_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(data_btn)

	hero = Pal.panel(Color("#EAF5EC"), Pal.LINE, 4, 60, 28)
	root.add_child(hero)
	var hv: VBoxContainer = Pal.vbox(14)
	hero.add_child(hv)
	var top: HBoxContainer = Pal.hbox(10)
	hv.add_child(top)
	pet_box = Control.new()
	pet_box.custom_minimum_size = Vector2(330, 310)
	top.add_child(pet_box)
	gauge = Gauge.new()
	gauge.custom_minimum_size = Vector2(0, 310)
	gauge.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(gauge)
	bubble = Pal.panel(Color("#E3F2E6"), Pal.LINE, 3, 40, 24)
	hv.add_child(bubble)
	bubble_label = RichTextLabel.new()
	bubble_label.bbcode_enabled = true
	bubble_label.fit_content = true
	bubble_label.scroll_active = false
	bubble_label.add_theme_font_size_override("normal_font_size", 37)
	bubble_label.add_theme_font_size_override("bold_font_size", 37)
	bubble_label.add_theme_font_override("bold_font", Pal.bold())
	bubble_label.add_theme_color_override("default_color", Pal.TEXT)
	bubble.add_child(bubble_label)

	for r: Array in ROWS:
		root.add_child(_row(r))

	reward = Pal.panel(Color("#F3E7F6"), Pal.LINE, 3, 40, 18)
	root.add_child(reward)
	var rh: HBoxContainer = Pal.hbox(14)
	rh.alignment = BoxContainer.ALIGNMENT_CENTER
	reward.add_child(rh)
	rh.add_child(Art.img("ico_corazon", 48))
	reward_label = Pal.title("", 36)
	rh.add_child(reward_label)

	var tip: PanelContainer = Pal.panel(Color("#FFF6E3"), Pal.LINE, 2, 40, 22)
	root.add_child(tip)
	var th: HBoxContainer = Pal.hbox(20)
	tip.add_child(th)
	th.add_child(Art.img("ico_foco", 80))
	var tl: Label = Pal.label(tr("Cada especie tiene su propia zona verde. Toca aquí para ver su ficha en la Guía."), 33, Pal.TEXT, true)
	tl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	th.add_child(tl)
	Pal.tap_area(tip, func() -> void:
		if GameState.plate != null:
			Events.navigate.emit("ficha_guia", {"id": GameState.plate.species_id}))

	Events.plate_updated.connect(refresh, CONNECT_DEFERRED)
	visibility_changed.connect(_on_visible)
	refresh()


func _on_visible() -> void:
	if is_visible_in_tree() and GameState.plate != null:
		GameState.unlock_atlas("atl_cardinal")
	refresh()


func _row(r: Array) -> Control:
	var id: String = str(r[0])
	var c: PanelContainer = Pal.panel(Pal.CARD, Color("#C9D3D0"), 3, 44, 16)
	var h: HBoxContainer = Pal.hbox(16)
	c.add_child(h)
	var ic: PanelContainer = PanelContainer.new()
	ic.custom_minimum_size = Vector2(116, 116)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(ic)
	var img: TextureRect = Art.img("ico_" + str(r[2]), 88)
	img.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ic.add_child(img)
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	v.custom_minimum_size = Vector2(196, 0)
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(v)
	v.add_child(Pal.title(tr(str(r[1])), 37))
	var pill: PanelContainer = Pal.pill("", Color("#DDEFE2"), 29)
	v.add_child(pill)
	var t: Track = Track.new()
	t.custom_minimum_size = Vector2(0, 80)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(t)
	h.add_child(_round("ico_copo" if id == "calor" else "", "−", Pal.ICE, _change.bind(id, -1)))
	h.add_child(_round("ico_llama" if id == "calor" else "", "+", Color("#F8DCC4"), _change.bind(id, 1)))
	rows[id] = {"card": c, "icon": img, "icon_bg": ic, "tint": str(r[3]), "pill": pill, "track": t}
	return c


func _round(icon: String, text: String, bg: Color, cb: Callable) -> Button:
	var b: Button = Pal.button("" if icon != "" else text, cb, "", 56)
	b.custom_minimum_size = Vector2(108, 108)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for st: String in ["normal", "hover", "pressed", "hover_pressed"]:
		var sb: StyleBoxFlat = Pal.box(bg if st != "pressed" else bg.darkened(0.08), Pal.LINE, 4, 54, 0)
		if st != "pressed":
			sb.shadow_color = Pal.LINE
			sb.shadow_size = 1
			sb.shadow_offset = Vector2(0, 5)
		b.add_theme_stylebox_override(st, sb)
	if icon != "":
		var t: TextureRect = Art.img(icon, 0)
		b.add_child(t)
		t.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		t.offset_left = 26
		t.offset_top = 26
		t.offset_right = -26
		t.offset_bottom = -26
	return b


func _change(id: String, dir: int) -> void:
	var p: PlateState = GameState.plate
	if p == null:
		return
	if p.in_fridge:
		Events.toast.emit(tr("%s está en el refrigerador: sácala primero para ajustar su medio.") % p.pet_name)
		return
	match id:
		"calor":
			GameState.set_temp(clampf(p.temp_knob + T_STEP * float(dir), 0.0, 80.0))
		"acidez":
			GameState.add_ph(-float(DataDB.balance["ph_gota"]) * float(dir))
		"sal":
			GameState.add_salt(float(DataDB.balance["sal_paso"]) * float(dir))
		"aire":
			if dir > 0:
				GameState.oxygenate()
			else:
				GameState.rest_medium()
		"comida":
			if dir > 0:
				GameState.feed(str(GameState.species()["medio"]))
			else:
				Events.toast.emit(tr("La comida baja sola: %s la usa para crecer.") % p.pet_name)
		"luz":
			_change_light(p, dir)


func _change_light(p: PlateState, dir: int) -> void:
	# De oscuro a claro: apagada, temporizador (si hay lámpara), encendida.
	var order: Array = [PlateState.Light.OFF, PlateState.Light.ON]
	if int(GameState.equipment.get("lampara", 0)) > 0:
		order.insert(1, PlateState.Light.TIMER)
	var i: int = clampi(maxi(0, order.find(p.light_mode)) + dir, 0, order.size() - 1)
	GameState.set_light(int(order[i]))


## Zona verde de una curva: donde el factor vale al menos comodidad_zona. Devuelve [bajo, alto] en 0..1.
func _zone(f: Callable, lo: float, hi: float) -> Array:
	var need: float = float(DataDB.balance.get("comodidad_zona", 0.9))
	var a: float = -1.0
	var b: float = -1.0
	for i: int in 121:
		var t: float = float(i) / 120.0
		if float(f.call(lerpf(lo, hi, t))) >= need:
			if a < 0.0:
				a = t
			b = t
	return [maxf(a, 0.0), maxf(b, 0.0)]


func _row_state(id: String, p: PlateState, sp: Dictionary) -> Dictionary:
	var sim: SimCore = GameState.sim
	match id:
		"calor":
			var lo: float = maxf(0.0, sim.t_min(p, sp) - 6.0)
			var hi: float = sim.t_max(p, sp) + 6.0
			var z: Array = _zone(func(x: float) -> float: return Cardinal.f(x, sim.t_min(p, sp), sim.t_opt(p, sp), sim.t_max(p, sp)), lo, hi)
			var t: float = sim.eff_temp(p)
			return {"pos": (t - lo) / (hi - lo), "lo": z[0], "hi": z[1], "bad": tr("frío") if t < sim.t_opt(p, sp) else tr("calor")}
		"acidez":
			var lo2: float = sim.ph_min(p, sp) - 1.0
			var hi2: float = sim.ph_max(p, sp) + 1.0
			var z2: Array = _zone(func(x: float) -> float: return Cardinal.f(x, sim.ph_min(p, sp), sim.ph_opt(p, sp), sim.ph_max(p, sp)), lo2, hi2)
			# Más a la derecha = más ácido, o sea pH más bajo.
			return {"pos": 1.0 - (p.ph - lo2) / (hi2 - lo2), "lo": 1.0 - float(z2[1]), "hi": 1.0 - float(z2[0]), "bad": tr("falta") if p.ph > sim.ph_opt(p, sp) else tr("mucha")}
		"sal":
			var top: float = maxf(4.0, sim.salt_max(p, sp) * 1.8)
			return {"pos": p.salt / top, "lo": sim.salt_min(p, sp) / top, "hi": sim.salt_max(p, sp) / top, "bad": tr("falta") if p.salt < sim.salt_min(p, sp) else tr("mucha")}
		"aire":
			return {"pos": 0.08 + 0.84 * clampf(p.o2_h / float(DataDB.balance["oxigeno_horas"]), 0.0, 1.0), "lo": 0.0 if str(sp["oxigeno"]) == "aerotolerante" else 0.14, "hi": 1.0, "bad": tr("poco")}
		"comida":
			return {"pos": p.nutrients / 100.0, "lo": float(DataDB.balance.get("comodidad_comida", 40.0)) / 100.0, "hi": 1.0, "bad": tr("hambre") if p.nutrients < 25.0 else tr("poca")}
		"luz":
			return {"pos": {PlateState.Light.OFF: 0.06, PlateState.Light.TIMER: 0.6, PlateState.Light.ON: 0.92}.get(p.light_mode, 0.06), "lo": 0.4, "hi": 1.0, "bad": tr("oscuro")}
	return {}


func refresh() -> void:
	var p: PlateState = GameState.plate
	if p == null or not is_visible_in_tree():
		return
	var sp: Dictionary = GameState.species()
	var just: bool = GameState.check_comfort(p)
	title_label.text = tr("Medio de %s") % p.pet_name
	var f: Dictionary = GameState.comfort_factors(p)
	var worst: String = ""
	for id: String in rows.keys():
		var r: Dictionary = rows[id]
		(r["card"] as Control).visible = f.has(id)
		if not f.has(id):
			continue
		var ok: bool = float(f[id]) >= 0.995
		var s: Dictionary = _row_state(id, p, sp)
		(r["track"] as Track).set_state(float(s["pos"]), float(s["lo"]), float(s["hi"]), ok)
		var pill: PanelContainer = r["pill"]
		(pill.get_child(0) as Label).text = tr("a gusto") if ok else str(s["bad"])
		(pill.get_theme_stylebox("panel") as StyleBoxFlat).bg_color = Color("#DDEFE2") if ok else Pal.PEACH
		((r["card"] as PanelContainer).get_theme_stylebox("panel") as StyleBoxFlat).border_color = Color("#C9D3D0") if ok else Pal.LINE
		var cold: bool = id == "calor" and not ok and str(s["bad"]) == tr("frío")
		(r["icon_bg"] as PanelContainer).add_theme_stylebox_override("panel", Pal.box(Color("#DCEFF6") if cold else Color(str(r["tint"])), Color(0, 0, 0, 0), 0, 58, 14))
		if id == "calor":
			(r["icon"] as TextureRect).texture = Art.tex("ico_frio" if cold else "ico_calor")
		if not ok and (worst == "" or float(f[id]) < float(f[worst])):
			worst = id
			r["bad"] = str(s["bad"])
	var v: float = GameState.comfort(p)
	gauge.value = minf(v, 0.99) if worst != "" else 1.0
	gauge.queue_redraw()
	_speak(p, worst, str(rows[worst].get("bad", "")) if worst != "" else "")
	reward.visible = p.comfort_day == p.day_index() and not p.in_fridge and worst == ""
	if just or reward_label.text == "" or reward.visible:
		reward_label.text = tr("¡%s está a gusto! +%d Vínculo hoy") % [p.pet_name, int(DataDB.balance.get("vinculo_xp_medio", 5))]


func _speak(p: PlateState, worst: String, how: String) -> void:
	var mood: String = "feliz"
	var bold_txt: String = tr("¡Así estoy perfecto!")
	var rest: String = tr("Gracias por cuidarme.")
	var tint: Color = Color("#E3F2E6")
	if p.in_fridge:
		mood = "zzz"
		bold_txt = tr("Zzz… estoy en el refrigerador.")
		rest = tr("Aquí todo está en pausa a 4 °C.")
		tint = Color("#E8F3F7")
	elif p.dormant:
		mood = "zzz"
		bold_txt = tr("Zzz… me dormí un rato.")
		rest = tr("Con comida y todo en la zona verde despierto en un rato.")
		tint = Color("#EEE7F5")
	else:
		match worst:
			"calor":
				if how == tr("frío"):
					mood = "frio"
					bold_txt = tr("Brr… tengo frío.")
					rest = tr("¿Me subes el calor? Toca la llamita hasta la zona verde.")
					tint = Color("#E8F3F7")
				else:
					mood = "calor"
					bold_txt = tr("¡Uf, qué calor!")
					rest = tr("Toca el copito hasta que vuelva a la zona verde.")
					tint = Pal.PEACH
			"acidez":
				mood = "duda"
				bold_txt = tr("Mi medio está muy ácido.") if how == tr("mucha") else tr("Me falta un poco de acidez.")
				rest = tr("Bájala con el − hasta la zona verde.") if how == tr("mucha") else tr("Súbela con el + hasta la zona verde.")
				tint = Color("#FBF1C9")
			"sal":
				mood = "duda"
				bold_txt = tr("Está muy salado para mí.") if how == tr("mucha") else tr("Extraño el mar: me falta sal.")
				rest = tr("Dilúyelo con el −.") if how == tr("mucha") else tr("Agrégala con el +.")
				tint = Color("#E3EEF2")
			"aire":
				mood = "duda"
				bold_txt = tr("Me falta un poco de aire.")
				rest = tr("Agita la placa con el + y respiro mejor.")
				tint = Color("#E4F0F4")
			"comida":
				mood = "hambre"
				bold_txt = tr("Tengo hambre.")
				rest = tr("Dame unas gotas de %s con el +.") % DataDB.medium_name(str(GameState.species()["medio"]))
				tint = Color("#F7E9CF")
			"luz":
				mood = "duda"
				bold_txt = tr("Está muy oscuro.")
				rest = tr("Necesito luz para hacer fotosíntesis: enciéndela con el +.")
				tint = Color("#FFF3C4")
	bubble_label.text = "[center][b]%s[/b] %s[/center]" % [bold_txt, rest]
	(bubble.get_theme_stylebox("panel") as StyleBoxFlat).bg_color = tint
	(hero.get_theme_stylebox("panel") as StyleBoxFlat).bg_color = tint.lerp(Pal.CARD, 0.35)
	var key: String = p.species_id + mood
	if key != _pet_key:
		_pet_key = key
		Pal.clear(pet_box)
		var m: Control = Art.mascot(p.species_id, mood, 310)
		pet_box.add_child(m)
		m.position = Vector2(10, 8)
