class_name MeterCard
extends PanelContainer
## Medidor: ícono + nombre + número + barra + palabra de estado (nunca solo color).


class Bar:
	extends Control
	var value: float = 0.0
	var color: Color = Pal.MINT

	func _draw() -> void:
		var r: Rect2 = Rect2(Vector2.ZERO, size)
		draw_style_box(Pal.box(Pal.TRACK, Pal.LINE, 2, 12, 0), r)
		var w: float = clampf(value, 0.0, 1.0) * size.x
		if w > 4.0:
			draw_style_box(Pal.box(color, Pal.LINE, 2, 12, 0), Rect2(Vector2.ZERO, Vector2(w, size.y)))


var title_label: Label
var value_label: Label
var state_label: Label
var bar: Bar


func _init(kind: String, title: String, color: Color) -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var h: HBoxContainer = Pal.hbox(18)
	add_child(h)
	var g: Glyph = Glyph.make(kind, 76)
	g.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(g)
	var v: VBoxContainer = Pal.vbox(6)
	h.add_child(v)
	var top: HBoxContainer = Pal.hbox(8)
	v.add_child(top)
	title_label = Pal.label(title, Pal.FS_SMALL)
	top.add_child(title_label)
	top.add_child(Pal.spacer())
	value_label = Pal.label("0", 44)
	top.add_child(value_label)
	bar = Bar.new()
	bar.color = color
	bar.custom_minimum_size = Vector2(0, 26)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(bar)
	state_label = Pal.label("", 28, Pal.MUTED)
	v.add_child(state_label)


func set_value(text: String, frac: float, state: String, alert: bool = false) -> void:
	value_label.text = text
	bar.value = frac
	bar.queue_redraw()
	state_label.text = state
	state_label.add_theme_color_override("font_color", Pal.ALERT if alert else Pal.MUTED)
