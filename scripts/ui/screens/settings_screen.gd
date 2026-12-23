class_name SettingsScreen
extends ScrollContainer
## Ajustes: modo interactivo, tutorial, velocidad de prueba y borrar partida.

signal confirm_reset

var content: VBoxContainer


func _ready() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content = Pal.vbox(24)
	add_child(content)
	visibility_changed.connect(refresh)


func refresh() -> void:
	if not is_visible_in_tree():
		return
	Pal.clear(content)
	content.add_child(Pal.title(tr("Ajustes"), 58))

	var v1: VBoxContainer = _card(tr("Modo interactivo"), tr("Encendido, los objetos del laboratorio se pueden tocar. Apagado, son solo decoración y usas los botones."))
	_choices(v1, [[true, tr("Encendido")], [false, tr("Apagado")]], GameState.interactive, func(v: Variant) -> void:
		GameState.interactive = bool(v)
		_saved())

	var v2: VBoxContainer = _card(tr("Tutorial del laboratorio"), tr("Vuelve a ver los 5 pasos con lo que brilla."))
	v2.add_child(Pal.button(tr("Repetir tutorial"), func() -> void:
		GameState.interactive = true
		GameState.lab_tutorial = 1
		_saved()
		Events.navigate.emit("mesa", {"zone": "mesa"}), "FlatButton", 36))

	var v3: VBoxContainer = _card(tr("Velocidad del tiempo"), tr("Petri corre en tiempo real. Las velocidades de prueba sirven para ver el ciclo completo rápido."))
	_choices(v3, [[1.0, tr("Real")], [60.0, tr("×60 prueba")], [600.0, tr("×600 prueba")]], GameState.speed, func(v: Variant) -> void:
		GameState.speed = float(v)
		_saved())

	var v4: VBoxContainer = _card(tr("Partida"), tr("Tu partida se guarda sola en este teléfono."))
	v4.add_child(Pal.button(tr("Borrar partida y empezar de nuevo"), func() -> void: confirm_reset.emit(), "FlatButton", 36))

	content.add_child(Pal.label(tr("Petri %s. Datos biológicos aproximados, pendientes de revisión científica. Todas las imágenes son ilustraciones. Sin anuncios ni compras en esta versión.") % str(ProjectSettings.get_setting("application/config/version", "0.2")), 30, Pal.MUTED, true))


func _card(title: String, text: String) -> VBoxContainer:
	var c: PanelContainer = Pal.panel(Pal.CARD, Pal.LINE, 3, 44, 32)
	content.add_child(c)
	var v: VBoxContainer = Pal.vbox(16)
	c.add_child(v)
	v.add_child(Pal.title(title, 42, true))
	v.add_child(Pal.label(text, 34, Pal.MUTED, true))
	return v


func _choices(v: VBoxContainer, items: Array, current: Variant, cb: Callable) -> void:
	var h: HBoxContainer = Pal.hbox(14)
	v.add_child(h)
	for it: Array in items:
		var b: Button = Pal.chip(str(it[1]), it[0] == current, func() -> void:
			cb.call(it[0])
			call_deferred("refresh"), 34)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(b)


func _saved() -> void:
	GameState.dirty = true
	SaveManager.request_save()
