class_name Pal
extends RefCounted
## Paleta y tema de la dirección de arte «moderna» del GDD.
## Los pasteles solo se usan en fondos, botones y barras (no en texto).

const BG: Color = Color("#F5EBDD")
const TEXT: Color = Color("#33463F")
const LINE: Color = Color("#526E67")
const MINT: Color = Color("#B8D8C5")
const WATER: Color = Color("#8DBCC4")
const LAVENDER: Color = Color("#B7A5CE")
const AMBER: Color = Color("#E6B77D")
const CARD: Color = Color("#FBF6EE")
const MUTED: Color = Color("#55625D")
const ALERT: Color = Color("#8E3A2A")
const GLASS: Color = Color("#DDEAF0")
const TRACK: Color = Color("#E8DDCC")
const DISABLED: Color = Color("#E6DED2")

const GREEN: Color = Color("#7FBF8E")
const ICE: Color = Color("#BFE3F0")
const PEACH: Color = Color("#F6E1C2")
const WALL: Color = Color("#F1E4CF")

const FS: int = 40  ## tamaño de letra base (lienzo 1080 px de ancho)
const FS_SMALL: int = 32
const FS_TITLE: int = 56


static func box(bg: Color, border: Color = LINE, bw: int = 3, radius: int = 28, margin: int = 20) -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(margin)
	s.anti_aliasing = true
	return s


static func circle_texture(radius: int, fill: Color, border: Color) -> ImageTexture:
	var size: int = radius * 2
	var img: Image = Image.create(size, size, false, Image.FORMAT_RGBA8)
	var c: Vector2 = Vector2(radius - 0.5, radius - 0.5)
	for y: int in size:
		for x: int in size:
			var dist: float = Vector2(x, y).distance_to(c)
			var col: Color = Color(0, 0, 0, 0)
			if dist <= radius - 1.0:
				col = border if dist > radius - 6.0 else fill
			elif dist <= radius:
				col = border
				col.a = radius - dist
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)


static func build_theme() -> Theme:
	var t: Theme = Theme.new()
	t.default_font_size = FS

	t.set_color("font_color", "Label", TEXT)

	var normal: StyleBoxFlat = box(MINT, LINE, 3, 30, 22)
	var hover: StyleBoxFlat = box(MINT.lightened(0.15), LINE, 3, 30, 22)
	var pressed: StyleBoxFlat = box(WATER, LINE, 3, 30, 22)
	var disabled: StyleBoxFlat = box(DISABLED, Color("#A9B1AD"), 3, 30, 22)
	t.set_stylebox("normal", "Button", normal)
	t.set_stylebox("hover", "Button", hover)
	t.set_stylebox("pressed", "Button", pressed)
	t.set_stylebox("hover_pressed", "Button", pressed)
	t.set_stylebox("disabled", "Button", disabled)
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	for c: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		t.set_color(c, "Button", TEXT)
	t.set_color("font_disabled_color", "Button", Color("#6E7873"))

	for c2: String in ["Button", "AccentButton", "FlatButton"]:
		t.set_font("font", c2, bold())

	# Botón de acento (ámbar) y botón plano.
	t.set_type_variation("AccentButton", "Button")
	t.set_stylebox("normal", "AccentButton", box(AMBER, LINE, 3, 30, 22))
	t.set_stylebox("hover", "AccentButton", box(AMBER.lightened(0.15), LINE, 3, 30, 22))
	t.set_stylebox("pressed", "AccentButton", box(AMBER.darkened(0.1), LINE, 3, 30, 22))
	t.set_type_variation("FlatButton", "Button")
	t.set_stylebox("normal", "FlatButton", box(CARD, LINE, 2, 30, 18))
	t.set_stylebox("hover", "FlatButton", box(CARD.darkened(0.03), LINE, 2, 30, 18))
	t.set_stylebox("pressed", "FlatButton", box(MINT, LINE, 2, 30, 18))
	t.set_type_variation("NavButton", "Button")
	t.set_stylebox("normal", "NavButton", box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 24, 8))
	t.set_stylebox("hover", "NavButton", box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 24, 8))
	t.set_stylebox("pressed", "NavButton", box(MINT, LINE, 2, 24, 8))
	t.set_stylebox("hover_pressed", "NavButton", box(MINT, LINE, 2, 24, 8))

	t.set_stylebox("panel", "PanelContainer", box(CARD, LINE, 2, 32, 24))
	t.set_type_variation("HintPanel", "PanelContainer")
	t.set_stylebox("panel", "HintPanel", box(LAVENDER.lightened(0.45), LINE, 3, 32, 24))
	t.set_type_variation("BarPanel", "PanelContainer")
	t.set_stylebox("panel", "BarPanel", box(CARD, LINE, 0, 0, 12))

	t.set_stylebox("background", "ProgressBar", box(TRACK, LINE, 2, 14, 0))
	t.set_stylebox("fill", "ProgressBar", box(MINT, LINE, 2, 14, 0))
	t.set_color("font_color", "ProgressBar", TEXT)

	var track: StyleBoxFlat = box(TRACK, LINE, 2, 12, 0)
	track.content_margin_top = 12
	track.content_margin_bottom = 12
	t.set_stylebox("slider", "HSlider", track)
	t.set_stylebox("grabber_area", "HSlider", box(WATER, LINE, 2, 12, 0))
	t.set_stylebox("grabber_area_highlight", "HSlider", box(WATER, LINE, 2, 12, 0))
	var grab: ImageTexture = circle_texture(30, AMBER, LINE)
	t.set_icon("grabber", "HSlider", grab)
	t.set_icon("grabber_highlight", "HSlider", grab)

	t.set_stylebox("normal", "LineEdit", box(Color.WHITE, LINE, 3, 20, 20))
	t.set_stylebox("focus", "LineEdit", box(Color.WHITE, WATER, 4, 20, 20))
	t.set_color("font_color", "LineEdit", TEXT)
	t.set_color("caret_color", "LineEdit", TEXT)
	t.set_color("font_placeholder_color", "LineEdit", MUTED)

	var sb: StyleBoxFlat = box(Color(0, 0, 0, 0.0), Color(0, 0, 0, 0), 0, 8, 0)
	t.set_stylebox("scroll", "VScrollBar", sb)
	t.set_stylebox("grabber", "VScrollBar", box(Color(LINE, 0.35), Color(0, 0, 0, 0), 0, 8, 4))
	t.set_stylebox("grabber_highlight", "VScrollBar", box(Color(LINE, 0.5), Color(0, 0, 0, 0), 0, 8, 4))
	t.set_stylebox("grabber_pressed", "VScrollBar", box(Color(LINE, 0.6), Color(0, 0, 0, 0), 0, 8, 4))
	return t


static func label(text: String, size: int = FS, color: Color = TEXT, wrap: bool = false) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


static var _bold: FontVariation = null


static func bold() -> Font:
	if _bold == null:
		_bold = FontVariation.new()
		_bold.base_font = ThemeDB.fallback_font
		_bold.variation_embolden = 0.55
	return _bold


static func title(text: String, size: int = FS_TITLE, wrap: bool = false) -> Label:
	var l: Label = label(text, size, TEXT, wrap)
	l.add_theme_font_override("font", bold())
	return l


## Pastilla pequeña con texto (estado, dato, etiqueta).
static func pill(text: String, bg: Color = CARD, size: int = 28, border: Color = LINE) -> PanelContainer:
	var p: PanelContainer = PanelContainer.new()
	var st: StyleBoxFlat = box(bg, border, 2, 22, 0)
	st.content_margin_left = 18
	st.content_margin_right = 18
	st.content_margin_top = 4
	st.content_margin_bottom = 6
	p.add_theme_stylebox_override("panel", st)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var l: Label = label(text, size)
	l.add_theme_font_override("font", bold())
	p.add_child(l)
	return p


static func panel(bg: Color, border: Color = LINE, bw: int = 3, radius: int = 36, margin: int = 24) -> PanelContainer:
	var p: PanelContainer = PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(bg, border, bw, radius, margin))
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return p


static func grid(columns: int, sep: int = 16) -> GridContainer:
	var g: GridContainer = GridContainer.new()
	g.columns = columns
	g.add_theme_constant_override("h_separation", sep)
	g.add_theme_constant_override("v_separation", sep)
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return g


## Botón invisible que cubre un panel completo: hace tocable una tarjeta.
static func tap_area(panel_node: Control, cb: Callable) -> Button:
	var b: Button = Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	for st: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	b.pressed.connect(cb)
	panel_node.add_child(b)
	return b


static func button(text: String, cb: Callable, variation: String = "", size: int = FS) -> Button:
	var bt: Button = Button.new()
	bt.text = text
	bt.custom_minimum_size = Vector2(0, 112)
	bt.add_theme_font_size_override("font_size", size)
	if variation != "":
		bt.theme_type_variation = variation
	bt.pressed.connect(cb)
	bt.focus_mode = Control.FOCUS_NONE
	return bt


## Pastilla tocable (objetivos, luces, filtros, cambio de placa).
static func chip(text: String, on: bool, cb: Callable, size: int = 32) -> Button:
	var bt: Button = button(text, cb, "", size)
	bt.custom_minimum_size = Vector2(0, 92)
	var st: StyleBoxFlat = box(MINT if on else CARD, LINE, 4 if on else 2, 32, 0)
	st.content_margin_left = 28
	st.content_margin_right = 28
	for n: String in ["normal", "hover", "pressed", "hover_pressed"]:
		bt.add_theme_stylebox_override(n, st)
	return bt


static func card(variation: String = "") -> PanelContainer:
	var c: PanelContainer = PanelContainer.new()
	if variation != "":
		c.theme_type_variation = variation
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c


static func vbox(sep: int = 16) -> VBoxContainer:
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return v


static func hbox(sep: int = 16) -> HBoxContainer:
	var h: HBoxContainer = HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return h


static func spacer() -> Control:
	var c: Control = Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c


static func clear(node: Node) -> void:
	for ch: Node in node.get_children():
		node.remove_child(ch)
		ch.queue_free()


static func num(v: float, decimals: int = 1) -> String:
	return String.num(v, decimals).replace(".", ",")


## "2026-12-12" -> "12 dic 2026"
static func date(iso: String) -> String:
	var p: PackedStringArray = iso.split("-")
	if p.size() != 3:
		return iso
	var months: Array = ["ene", "feb", "mar", "abr", "may", "jun", "jul", "ago", "sep", "oct", "nov", "dic"]
	return "%d %s %s" % [int(p[2]), months[clampi(int(p[1]) - 1, 0, 11)], p[0]]


static func hex(c: String) -> Color:
	return Color(c)


static func icon_button(kind: String, text: String, cb: Callable, variation: String = "", size: int = FS) -> Button:
	var bt: Button = button("", cb, variation, size)
	var h: HBoxContainer = HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(Glyph.make(kind, 64))
	var l: Label = label(text, size)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.name = "Text"
	h.add_child(l)
	bt.add_child(h)
	bt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return bt


static func set_icon_text(bt: Button, text: String) -> void:
	var l: Label = bt.find_child("Text", true, false) as Label
	if l != null:
		l.text = text
