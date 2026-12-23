class_name DeviceScreen
extends ScrollContainer
## Ficha de un aparato: dibujo, nivel, qué hace ahora, qué hará y el botón de mejora.

var id: String = "refrigerador"
var content: VBoxContainer


func _ready() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content = Pal.vbox(26)
	add_child(content)
	Events.credits_changed.connect(func(_v: int) -> void: refresh(), CONNECT_DEFERRED)
	Events.plate_updated.connect(refresh, CONNECT_DEFERRED)


func open(args: Dictionary) -> void:
	id = str(args.get("id", id))
	refresh()


func refresh() -> void:
	if not is_visible_in_tree():
		return
	Pal.clear(content)
	var q: Dictionary = DataDB.equipment[id]
	var lvl: int = int(GameState.equipment.get(id, 0))
	var maxl: int = int(q["niveles"])
	var frame: PanelContainer = Pal.panel(Pal.WALL, Pal.LINE, 3, 54, 40)
	content.add_child(frame)
	var tex_id: String = {"microscopio": "esc_microscopio", "incubadora": "esc_incubadora"}.get(id, ("eq_" if lvl > 0 else "eqx_") + id)
	var pic: TextureRect = Art.img(tex_id, 0)
	pic.custom_minimum_size = Vector2(0, 560)
	frame.add_child(pic)
	var h: HBoxContainer = Pal.hbox(12)
	content.add_child(h)
	h.add_child(Pal.title(str(q["nombre"]), 56, true))
	var ll: Label = Pal.label(tr("nivel %d de %d") % [lvl, maxl] if lvl > 0 else tr("aún no lo tienes"), 34, Pal.MUTED)
	ll.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(ll)
	var bars: HBoxContainer = Pal.hbox(16)
	content.add_child(bars)
	for i: int in maxl:
		var b: Panel = Panel.new()
		b.custom_minimum_size = Vector2(0, 32)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_stylebox_override("panel", Pal.box(Pal.MINT if i < lvl else Pal.TRACK, Pal.LINE, 3, 16, 0))
		bars.add_child(b)
	var c: PanelContainer = Pal.panel(Pal.CARD, Pal.LINE, 3, 44, 32)
	content.add_child(c)
	var v: VBoxContainer = Pal.vbox(16)
	c.add_child(v)
	var per: Array = q.get("por_nivel", [])
	v.add_child(Pal.label(str(q["efecto"]) + ".", 34, Pal.MUTED, true))
	if lvl > 0 and lvl <= per.size():
		v.add_child(_pair(tr("Ahora"), str(per[lvl - 1])))
	if lvl < maxl and lvl < per.size():
		v.add_child(_pair(tr("Nivel %d") % (lvl + 1), str(per[lvl])))
	if lvl < maxl:
		var cost: int = DataDB.equipment_cost(lvl + 1)
		var bt: Button = Pal.button((tr("Mejorar · %d Créditos") if lvl > 0 else tr("Comprar · %d Créditos")) % cost, func() -> void: GameState.buy_equipment(id))
		bt.disabled = GameState.credits < cost
		content.add_child(bt)
		if bt.disabled:
			var miss: Label = Pal.label(tr("Te faltan %d Créditos.") % (cost - GameState.credits), 32, Pal.MUTED, true)
			miss.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			content.add_child(miss)
	else:
		var mx: Button = Pal.button(tr("Ya está al máximo"), func() -> void: pass)
		mx.disabled = true
		content.add_child(mx)
	if id == "refrigerador" and lvl > 0:
		_fridge_buttons()
	if id == "microscopio":
		content.add_child(Pal.button(tr("Usar el microscopio"), func() -> void: Events.navigate.emit("microscopio", {}), "FlatButton"))


func _pair(head: String, text: String) -> Control:
	var h: HBoxContainer = Pal.hbox(14)
	var l: Label = Pal.title(head + ":", 34)
	l.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	h.add_child(l)
	h.add_child(Pal.label(text, 34, Pal.TEXT, true))
	return h


func _fridge_buttons() -> void:
	for p: PlateState in GameState._sorted_plates():
		var text: String = tr("Sacar a %s del refrigerador") % p.pet_name if p.in_fridge else tr("Pausar a %s aquí") % p.pet_name
		content.add_child(Pal.button(text, func() -> void:
			GameState.observe(p)
			GameState.toggle_fridge(), "FlatButton", 36))
