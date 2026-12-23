class_name BottomSheet
extends Control
## Hoja que sube desde abajo con el detalle de un aviso.

signal closed


static func make(title: String, right: String, items: Array, buttons: Array) -> BottomSheet:
	var s: BottomSheet = BottomSheet.new()
	s._build(title, right, items, buttons)
	return s


## items: [{color, title, sub}]; buttons: [[texto, Callable, variación]]
func _build(title: String, right: String, items: Array, buttons: Array) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim: ColorRect = ColorRect.new()
	dim.color = Color(Pal.TEXT, 0.35)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and not (e as InputEventMouseButton).pressed:
			close())
	add_child(dim)
	var p: PanelContainer = PanelContainer.new()
	var st: StyleBoxFlat = Pal.box(Pal.CARD, Pal.LINE, 4, 66, 44)
	st.corner_radius_bottom_left = 0
	st.corner_radius_bottom_right = 0
	p.add_theme_stylebox_override("panel", st)
	add_child(p)
	p.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	p.offset_top = 0
	p.offset_bottom = 0
	var v: VBoxContainer = Pal.vbox(18)
	p.add_child(v)
	var h: HBoxContainer = Pal.hbox(12)
	v.add_child(h)
	h.add_child(Pal.title(title, 48, true))
	if right != "":
		var r: Label = Pal.label(right, 32, Pal.MUTED)
		r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(r)
	var sc: ScrollContainer = ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	var list: VBoxContainer = Pal.vbox(18)
	sc.add_child(list)
	for it: Dictionary in items:
		var row: HBoxContainer = Pal.hbox(22)
		var dot: Panel = Panel.new()
		dot.custom_minimum_size = Vector2(34, 34)
		dot.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		dot.add_theme_stylebox_override("panel", Pal.box(it["color"] as Color, Pal.LINE, 3, 17, 0))
		row.add_child(dot)
		var tv: VBoxContainer = Pal.vbox(2)
		row.add_child(tv)
		if str(it.get("title", "")) != "":
			tv.add_child(Pal.title(str(it["title"]), 39, true))
		if str(it.get("sub", "")) != "":
			tv.add_child(Pal.label(str(it["sub"]), 35, Pal.MUTED if str(it.get("title", "")) != "" else Pal.TEXT, true))
		list.add_child(row)
	list.resized.connect(func() -> void: sc.custom_minimum_size.y = minf(list.size.y, 1150.0))
	var br: HBoxContainer = Pal.hbox(20)
	v.add_child(br)
	for b: Array in buttons:
		var bt: Button = Pal.button(str(b[0]), func() -> void:
			var cb: Callable = b[1]
			close()
			if cb.is_valid():
				cb.call(), str(b[2]), 36)
		bt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		br.add_child(bt)


func close() -> void:
	closed.emit()
	queue_free()
