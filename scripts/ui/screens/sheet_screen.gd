class_name SheetScreen
extends ScrollContainer
## Una lámina del Atlas: abierta (dibujo y texto) o por descubrir (cómo conseguirla).

var id: String = ""
var content: VBoxContainer


func _ready() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content = Pal.vbox(24)
	add_child(content)
	Events.atlas_unlocked.connect(func(_i: String) -> void: refresh(), CONNECT_DEFERRED)


func open(args: Dictionary) -> void:
	id = str(args.get("id", id))
	scroll_vertical = 0
	refresh()


func refresh() -> void:
	if not is_visible_in_tree() or not DataDB.atlas.has(id):
		return
	Pal.clear(content)
	var a: Dictionary = DataDB.atlas[id]
	var kind: String = str(a["tipo"])
	var has: bool = GameState.atlas.has(id)
	if has:
		GameState.atlas_new.erase(id)
	var h: HBoxContainer = Pal.hbox(12)
	h.add_child(Pal.pill(tr("Organismo") if kind == "organismo" else tr("Concepto"), Pal.MINT if has else Pal.TRACK, 30))
	h.add_child(Pal.spacer())
	h.add_child(Pal.label(tr("Lámina %d de %d") % [DataDB.atlas_order.find(id) + 1, DataDB.atlas_order.size()], 32, Pal.MUTED))
	if has:
		_open_sheet(a, h, kind)
	else:
		_locked_sheet(a, h, kind)


func _open_sheet(a: Dictionary, h: HBoxContainer, kind: String) -> void:
	var c: PanelContainer = Pal.panel(Color("#FFFDF8"), Pal.LINE, 4, 48, 40)
	content.add_child(c)
	var v: VBoxContainer = Pal.vbox(20)
	c.add_child(v)
	v.add_child(h)
	var im: TextureRect = Art.img(id, 0)
	im.custom_minimum_size = Vector2(0, 520)
	v.add_child(im)
	v.add_child(Pal.title(str(a["titulo"]), 54, true))
	v.add_child(Pal.label(str(a["subtitulo"]), 36, Pal.MUTED, true))
	v.add_child(Pal.label(str(a["texto"]), 40, Pal.TEXT, true))
	var f: HFlowContainer = HFlowContainer.new()
	f.add_theme_constant_override("h_separation", 14)
	f.add_theme_constant_override("v_separation", 12)
	v.add_child(f)
	var rl: Label = Pal.label(tr("Relacionadas:"), 32, Pal.MUTED)
	rl.custom_minimum_size = Vector2(0, 84)
	rl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	f.add_child(rl)
	for r: Variant in a["relacionadas"]:
		var rid: String = str(r)
		var known: bool = GameState.atlas.has(rid)
		var b: Button = Pal.chip(str(DataDB.atlas[rid]["corto"]) if known else "¿?", false, func() -> void: Events.navigate.emit("lamina", {"id": rid, "replace": true}), 30)
		b.custom_minimum_size.y = 84
		if not known:
			b.modulate = Color(1, 1, 1, 0.6)
		f.add_child(b)
	var info: Dictionary = GameState.atlas_info.get(id, {})
	if not info.is_empty():
		var line: String = tr("Guardada el %s") % Pal.date(str(info["fecha"]))
		if str(info.get("placa", "")) != "":
			line += " " + tr("con tu placa %s") % str(info["placa"])
		if int(info.get("aumento", 0)) > 0:
			line += " " + tr("a %d×") % int(info["aumento"])
		v.add_child(Pal.label(line + ".", 32, Pal.MUTED, true))
	v.add_child(Pal.label(tr("Ilustración y texto pendientes de revisión científica."), 28, Pal.MUTED, true))
	var nav: HBoxContainer = Pal.hbox(18)
	content.add_child(nav)
	nav.add_child(_arrow("‹", -1))
	var mid: Button
	if kind == "organismo":
		mid = Pal.button(tr("Ver en el microscopio"), func() -> void: Events.navigate.emit("microscopio", {}))
	else:
		mid = Pal.button(tr("Ver la curva de mi placa"), func() -> void: Events.navigate.emit("bitacora", {"tab": "curva"}))
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nav.add_child(mid)
	nav.add_child(_arrow("›", 1))


## Pasa a la lámina abierta anterior o siguiente.
func _arrow(text: String, dir: int) -> Button:
	var b: Button = Pal.button(text, func() -> void:
		var all: Array[String] = DataDB.atlas_order.filter(func(x: String) -> bool: return GameState.atlas.has(x))
		var i: int = all.find(id)
		open({"id": all[posmod(i + dir, all.size())]}), "FlatButton", 56)
	b.custom_minimum_size = Vector2(120, 112)
	return b


func _locked_sheet(a: Dictionary, h: HBoxContainer, kind: String) -> void:
	content.add_child(h)
	var box: PanelContainer = Pal.panel(Color("#EFE8DC"), Color(Pal.LINE, 0.5), 3, 60, 60)
	box.custom_minimum_size = Vector2(440, 400)
	box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	content.add_child(box)
	if kind == "organismo":
		var m: TextureRect = Art.locked_mascot(id.trim_prefix("atl_"), 300)
		m.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		box.add_child(m)
	else:
		var g: Glyph = Glyph.make("candado", 170)
		g.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		g.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		box.add_child(g)
	var t: Label = Pal.title(tr("Lámina por descubrir"), 54, true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(t)
	for x: Array in [[tr("Cómo conseguirla"), str(a["como"])], [tr("Pista"), str(a["pista"])]]:
		var c: PanelContainer = Pal.panel(Pal.CARD, Pal.LINE, 3, 40, 30)
		var v: VBoxContainer = Pal.vbox(8)
		c.add_child(v)
		var k: Label = Pal.title(str(x[0]), 32)
		k.add_theme_color_override("font_color", Pal.MUTED)
		v.add_child(k)
		v.add_child(Pal.label(str(x[1]), 40, Pal.TEXT, true))
		content.add_child(c)
	content.add_child(Pal.button(tr("Ir a mi placa"), func() -> void: Events.navigate.emit("placa", {})))
	content.add_child(Pal.button(tr("Volver al Atlas"), func() -> void: Events.navigate.emit("bitacora", {"tab": "atlas", "kind": kind}), "FlatButton"))
