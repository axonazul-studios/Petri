class_name EquipmentScreen
extends ScrollContainer
## Lista completa del equipo, con su nivel. Tocar una fila abre la ficha del aparato.

var content: VBoxContainer


func _ready() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content = Pal.vbox(20)
	add_child(content)
	Events.credits_changed.connect(func(_v: int) -> void: refresh(), CONNECT_DEFERRED)
	visibility_changed.connect(refresh)


func refresh() -> void:
	if not is_visible_in_tree():
		return
	Pal.clear(content)
	content.add_child(Pal.title(tr("Lista de equipo"), 58))
	content.add_child(Pal.label(tr("Los Créditos se ganan cuidando: por cada duplicación, por cada cuidado que ayuda y un bono diario. Cada cepa del banco suma +2 %."), 32, Pal.MUTED, true))
	if not GameState.titles.is_empty():
		content.add_child(Pal.label(tr("Títulos: %s") % ", ".join(GameState.titles), 32, Pal.TEXT, true))
	for id: String in DataDB.equipment_order:
		var q: Dictionary = DataDB.equipment[id]
		var lvl: int = int(GameState.equipment.get(id, 0))
		var maxl: int = int(q["niveles"])
		var c: PanelContainer = Pal.panel(Pal.CARD if lvl > 0 else Color("#EFE8DC"), Pal.LINE, 3, 42, 20)
		var h: HBoxContainer = Pal.hbox(22)
		c.add_child(h)
		var tex: String = {"microscopio": "esc_microscopio", "incubadora": "esc_incubadora"}.get(id, ("eq_" if lvl > 0 else "eqx_") + id)
		h.add_child(Art.img(tex, 140))
		var v: VBoxContainer = Pal.vbox(6)
		v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(v)
		v.add_child(Pal.title(str(q["nombre"]), 38, true))
		v.add_child(Pal.label(str(q["efecto"]), 30, Pal.MUTED, true))
		var state: String = tr("al máximo") if lvl >= maxl else tr("%d Créditos") % DataDB.equipment_cost(lvl + 1)
		v.add_child(Pal.title(tr("Nivel %d de %d · %s") % [lvl, maxl, state], 30, true))
		var ar: Label = Pal.title("›", 60)
		ar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(ar)
		Pal.tap_area(c, func() -> void: Events.navigate.emit("aparato", {"id": id}))
		content.add_child(c)
