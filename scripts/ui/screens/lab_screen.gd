class_name LabScreen
extends ScrollContainer
## Laboratorio: equipo (120 × 1,6^(n−1) Créditos), ajustes y datos del juego.

signal confirm_reset

var content: VBoxContainer
const GLYPHS: Dictionary = {
	"incubadora": "ambiente", "agitador": "o2", "lampara": "luz", "dosificador": "medio", "bomba": "nutrientes",
	"campana": "limpieza", "refrigerador": "frio", "microscopio": "microscopio", "camara": "camara",
}


func _ready() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content = Pal.vbox(18)
	add_child(content)
	Events.credits_changed.connect(func(_v: int) -> void: refresh(), CONNECT_DEFERRED)
	visibility_changed.connect(refresh)
	refresh()


func refresh() -> void:
	if not is_visible_in_tree():
		return
	Pal.clear(content)
	content.add_child(Pal.label(tr("Laboratorio"), Pal.FS_TITLE))
	var info: PanelContainer = Pal.card()
	var iv: VBoxContainer = Pal.vbox(6)
	info.add_child(iv)
	var h: HBoxContainer = Pal.hbox(12)
	iv.add_child(h)
	h.add_child(Glyph.make("creditos", 64))
	h.add_child(Pal.label(tr("%d Créditos") % GameState.credits, 44))
	iv.add_child(Pal.label(tr("Se ganan cuidando: por cada duplicación, por cada cuidado que ayuda y un bono diario. Cada cepa del banco suma +2 %."), 30, Pal.MUTED, true))
	if not GameState.titles.is_empty():
		iv.add_child(Pal.label(tr("Títulos: %s") % ", ".join(GameState.titles), 30))
	content.add_child(info)

	content.add_child(Pal.label(tr("Equipo"), 44))
	for id: String in DataDB.equipment_order:
		var q: Dictionary = DataDB.equipment[id]
		var lvl: int = int(GameState.equipment.get(id, 0))
		var maxl: int = int(q["niveles"])
		var c: PanelContainer = Pal.card()
		var row: HBoxContainer = Pal.hbox(16)
		c.add_child(row)
		row.add_child(Glyph.make(str(GLYPHS.get(id, "laboratorio")), 72))
		var v: VBoxContainer = Pal.vbox(4)
		row.add_child(v)
		v.add_child(Pal.label("%s · %s" % [str(q["nombre"]), tr("nivel %d/%d") % [lvl, maxl]], 36, Pal.TEXT, true))
		v.add_child(Pal.label(str(q["efecto"]), 28, Pal.MUTED, true))
		var bt: Button
		if lvl >= maxl:
			bt = Pal.button(tr("Máximo"), func() -> void: pass, "FlatButton", 30)
			bt.disabled = true
		else:
			var cost: int = DataDB.equipment_cost(lvl + 1)
			bt = Pal.button(tr("Mejorar\n%d") % cost if lvl > 0 else tr("Comprar\n%d") % cost, _buy.bind(id), "", 30)
			bt.disabled = GameState.credits < cost
		bt.custom_minimum_size = Vector2(200, 120)
		bt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(bt)
		content.add_child(c)

	content.add_child(Pal.label(tr("Ajustes"), 44))
	var sc: PanelContainer = Pal.card()
	var sv: VBoxContainer = Pal.vbox(12)
	sc.add_child(sv)
	sv.add_child(Pal.label(tr("Velocidad del tiempo"), 36))
	sv.add_child(Pal.label(tr("Petri corre en tiempo real. Las velocidades de prueba sirven para ver el ciclo completo rápido."), 28, Pal.MUTED, true))
	var sr: HBoxContainer = Pal.hbox(10)
	sv.add_child(sr)
	for s: Array in [[1.0, "Real"], [60.0, "×60 prueba"], [600.0, "×600 prueba"]]:
		var b: Button = Pal.button(tr(str(s[1])), _set_speed.bind(float(s[0])), "" if is_equal_approx(GameState.speed, float(s[0])) else "FlatButton", 30)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 96)
		sr.add_child(b)
	sv.add_child(Pal.button(tr("Borrar partida y empezar de nuevo"), func() -> void: confirm_reset.emit(), "FlatButton", 30))
	content.add_child(sc)

	var about: Label = Pal.label(tr("Petri 0.1 (lanzamiento suave). Datos biológicos aproximados, pendientes de revisión científica. Todas las imágenes son ilustraciones. Sin anuncios ni compras en esta versión."), 26, Pal.MUTED, true)
	content.add_child(about)


func _set_speed(v: float) -> void:
	GameState.speed = v
	GameState.dirty = true
	Events.toast.emit(tr("Velocidad: ×%d") % int(v))
	call_deferred("refresh")


func _buy(id: String) -> void:
	GameState.buy_equipment(id)
	call_deferred("refresh")
