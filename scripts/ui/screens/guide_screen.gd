class_name GuideScreen
extends ScrollContainer
## Ficha de cuidados de una especie (Guía).

const ROWS: Array = [
	["medio", "Medio", "g_medio"], ["temperatura", "Temperatura", "g_temp"], ["ph", "pH", "g_ph"], ["sal", "Sal", "g_sal"],
	["oxigeno", "Oxígeno", "g_o2"], ["luz", "Luz", "g_luz"], ["ritmo", "Ritmo", "g_ritmo"], ["descuido", "Si la descuidas", "g_zz"],
]

var id: String = "b_subtilis"
var content: VBoxContainer


class RangeBar:
	extends Control
	var lo: float = 0.2
	var opt: float = 0.5
	var hi: float = 0.7
	var color: Color = Pal.MINT

	func _draw() -> void:
		var y: float = size.y * 0.5
		draw_style_box(Pal.box(Pal.TRACK, Pal.TRACK, 0, 8, 0), Rect2(0, y - 8, size.x, 16))
		draw_style_box(Pal.box(color, Pal.LINE, 3, 14, 0), Rect2(size.x * lo, y - 14, size.x * (hi - lo), 28))
		var c: Vector2 = Vector2(size.x * opt, y)
		draw_circle(c, 16.0, Pal.AMBER)
		draw_arc(c, 16.0, 0, TAU, 28, Pal.LINE, 4.0, true)


func _ready() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content = Pal.vbox(24)
	add_child(content)


func open(args: Dictionary) -> void:
	id = str(args.get("id", id))
	scroll_vertical = 0
	refresh()


func refresh() -> void:
	Pal.clear(content)
	if not DataDB.guide.has(id):
		return
	var g: Dictionary = DataDB.guide[id]
	var sp: Dictionary = DataDB.sp(id)
	var h: HBoxContainer = Pal.hbox(24)
	content.add_child(h)
	h.add_child(Art.mascot(id, "", 190))
	var hv: VBoxContainer = Pal.vbox(4)
	hv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(hv)
	hv.add_child(Pal.title(str(sp["nombre_comun"]), 54, true))
	hv.add_child(Pal.label(str(sp["nombre_cientifico"]), 36, Pal.MUTED, true))
	hv.add_child(Pal.label(str(sp["grupo"]), 30, Pal.MUTED, true))
	var c: PanelContainer = Pal.panel(Pal.CARD, Pal.LINE, 3, 46, 30)
	content.add_child(c)
	var v: VBoxContainer = Pal.vbox(18)
	c.add_child(v)
	for i: int in ROWS.size():
		if i > 0:
			var line: ColorRect = ColorRect.new()
			line.color = Color("#EBD9BF")
			line.custom_minimum_size = Vector2(0, 2)
			v.add_child(line)
		v.add_child(_row(ROWS[i], g[ROWS[i][0]] as Array, sp))
	var e: PanelContainer = Pal.panel(Color("#F3E0C6"), Pal.LINE, 3, 40, 28)
	content.add_child(e)
	var ev: VBoxContainer = Pal.vbox(8)
	e.add_child(ev)
	ev.add_child(Pal.title(tr("Errores comunes"), 36))
	for x: Variant in g["errores"]:
		ev.add_child(Pal.label("• " + str(x), 34, Pal.TEXT, true))
	var d: PanelContainer = Pal.panel(Color("#FFF6E3"), Pal.LINE, 2, 40, 28)
	content.add_child(d)
	var dh: HBoxContainer = Pal.hbox(20)
	d.add_child(dh)
	dh.add_child(Art.img("ico_foco", 80))
	dh.add_child(Pal.label(str(g["dato"]), 36, Pal.TEXT, true))
	var br: HBoxContainer = Pal.hbox(18)
	content.add_child(br)
	for b: Button in [Pal.button(tr("Ver su lámina"), func() -> void: Events.navigate.emit("lamina", {"id": "atl_" + id}), "FlatButton", 36),
			Pal.button(tr("Ajustar el medio"), func() -> void: Events.navigate.emit("medio", {}), "", 36)]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		br.add_child(b)
	content.add_child(Pal.label(tr("Datos biológicos aproximados, pendientes de revisión científica."), 28, Pal.MUTED, true))


func _row(r: Array, txt: Array, sp: Dictionary) -> Control:
	var h: HBoxContainer = Pal.hbox(22)
	var ic: PanelContainer = Pal.panel(Pal.BG, Pal.LINE, 2, 26, 10)
	ic.custom_minimum_size = Vector2(84, 84)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ic.add_child(Art.img("ico_" + str(r[2]), 62))
	h.add_child(ic)
	var v: VBoxContainer = Pal.vbox(2)
	h.add_child(v)
	v.add_child(Pal.label(tr(str(r[1])), 28, Pal.MUTED))
	v.add_child(Pal.title(str(txt[0]), 37, true))
	if str(txt[1]) != "":
		v.add_child(Pal.label(str(txt[1]), 30, Pal.MUTED, true))
	if str(r[0]) in ["temperatura", "ph"]:
		var d: Dictionary = sp[r[0]]
		var a0: float = 0.0 if r[0] == "temperatura" else 2.0
		var a1: float = 80.0 if r[0] == "temperatura" else 12.0
		var b: RangeBar = RangeBar.new()
		b.lo = (float(d["min"]) - a0) / (a1 - a0)
		b.opt = (float(d["opt"]) - a0) / (a1 - a0)
		b.hi = (float(d["max"]) - a0) / (a1 - a0)
		b.color = Pal.MINT if r[0] == "temperatura" else Pal.LAVENDER
		b.custom_minimum_size = Vector2(350, 50)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(b)
	return h
