class_name Notice
extends PanelContainer
## Aviso pequeño: una franja arriba que se va sola a los 6 s. Se cierra con la X,
## tocándola o deslizándola hacia arriba. «Ver más» abre el detalle.

signal more(notice: Dictionary)

const LIFE_S: float = 6.0
const LONG_TEXT: int = 95

var queue: Array[Dictionary] = []
var current: Dictionary = {}
var time_left: float = 0.0
var dot: Panel
var label: Label
var more_btn: Button
var _press_y: float = -1.0


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	var st: StyleBoxFlat = Pal.box(Pal.CARD, Pal.LINE, 4, 44, 0)
	st.content_margin_left = 30
	st.content_margin_right = 12
	st.content_margin_top = 14
	st.content_margin_bottom = 14
	st.shadow_color = Color(Pal.LINE, 0.18)
	st.shadow_size = 4
	st.shadow_offset = Vector2(0, 7)
	add_theme_stylebox_override("panel", st)
	var h: HBoxContainer = Pal.hbox(18)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(h)
	dot = Panel.new()
	dot.custom_minimum_size = Vector2(28, 28)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(dot)
	label = Pal.label("", 35, Pal.TEXT, true)
	label.max_lines_visible = 2
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(label)
	more_btn = Pal.chip(tr("Ver más"), false, _on_more, 32)
	more_btn.custom_minimum_size.y = 84
	more_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(more_btn)
	var x: Button = Pal.button("×", close, "NavButton", 54)
	x.custom_minimum_size = Vector2(88, 88)
	x.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(x)


func push(n: Dictionary) -> void:
	if str(current.get("text", "")) == str(n["text"]):
		time_left = LIFE_S
		return
	for q: Dictionary in queue:
		if str(q["text"]) == str(n["text"]):
			return
	if queue.size() >= 6:
		queue.pop_front()
	queue.append(n)


func _show(n: Dictionary) -> void:
	current = n
	time_left = LIFE_S
	label.text = str(n["text"])
	dot.add_theme_stylebox_override("panel", Pal.box(n.get("color", Pal.WATER) as Color, Pal.LINE, 3, 14, 0))
	more_btn.text = tr("Ver") if n.has("go") else tr("Ver más")
	more_btn.visible = n.has("items") or n.has("go") or str(n["text"]).length() > LONG_TEXT
	modulate.a = 1.0
	visible = true
	reset_size()


func close() -> void:
	visible = false
	current = {}


func _on_more() -> void:
	var n: Dictionary = current
	close()
	more.emit(n)


func _process(delta: float) -> void:
	if current.is_empty():
		if not queue.is_empty():
			_show(queue.pop_front())
		return
	# Con más avisos esperando, cada uno dura menos.
	time_left -= delta * (1.0 if queue.is_empty() else 2.0)
	modulate.a = clampf(time_left / 0.35, 0.0, 1.0)
	if time_left <= 0.0:
		close()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mb: InputEventMouseButton = e
		if mb.pressed:
			_press_y = mb.global_position.y
		elif _press_y >= 0.0:
			_press_y = -1.0
			close()
		accept_event()
