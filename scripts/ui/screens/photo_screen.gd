class_name PhotoScreen
extends ScrollContainer
## Modo foto: encuadre libre de la vista del microscopio, filtros, marco y disparador.

const PX: int = 900  ## tamaño de la foto guardada
const FILTERS: Array = [["natural", "Natural"], ["gram", "Gram"], ["azul", "Azul"], ["sepia", "Sepia"], ["cuaderno", "Cuaderno"]]
const FRAMES: Array = ["", "blanco", "menta", "cinta"]
const FRAME_NAMES: Dictionary = {"": "Sin marco", "blanco": "Instantánea", "menta": "Menta", "cinta": "Cinta"}
const MAX_PHOTOS: int = 60

var view: MicroscopeView
var vp_view: SubViewport
var vp_photo: SubViewport
var picture: TextureRect
var frame_node: FrameLayer
var screen: TextureRect
var guides: Guides
var filter: String = "natural"
var frame: String = ""
var filter_row: HFlowContainer
var frame_btn: Button
var thumb: TextureRect
var flash: ColorRect
var _touches: Dictionary = {}
var _busy: bool = false


class FrameLayer:
	extends Control
	var kind: String = ""
	var caption: String = ""

	func _draw() -> void:
		var s: float = size.x
		match kind:
			"blanco":
				_border(Color("#FFFDF8"), 34.0, 130.0)
				draw_string(Pal.bold(), Vector2(0, s - 46), caption, HORIZONTAL_ALIGNMENT_CENTER, s, 44, Pal.TEXT)
			"menta":
				_border(Pal.MINT, 40.0, 40.0)
				var inner: StyleBoxFlat = Pal.box(Color(0, 0, 0, 0), Pal.LINE, 6, 26, 0)
				inner.draw_center = false
				draw_style_box(inner, Rect2(36, 36, s - 72, s - 72))
			"cinta":
				_border(Pal.CARD, 28.0, 28.0)
				for a: Array in [[Vector2(60, 40), -0.7], [Vector2(s - 60, 40), 0.7]]:
					draw_set_transform(a[0] as Vector2, float(a[1]), Vector2.ONE)
					draw_rect(Rect2(-90, -26, 180, 52), Color(Pal.AMBER, 0.85))
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	func _border(col: Color, side: float, bottom: float) -> void:
		var s: float = size.x
		draw_rect(Rect2(0, 0, s, side), col)
		draw_rect(Rect2(0, 0, side, s), col)
		draw_rect(Rect2(s - side, 0, side, s), col)
		draw_rect(Rect2(0, s - bottom, s, bottom), col)


class Guides:
	extends Control
	var caption: String = ""

	func _draw() -> void:
		var s: Vector2 = size
		for i: int in [1, 2]:
			var t: float = float(i) / 3.0
			draw_line(Vector2(s.x * t, 0), Vector2(s.x * t, s.y), Color(1, 1, 1, 0.4), 2.0)
			draw_line(Vector2(0, s.y * t), Vector2(s.x, s.y * t), Color(1, 1, 1, 0.4), 2.0)
		for c: Array in [[Vector2(50, 50), 1, 1], [Vector2(s.x - 50, 50), -1, 1], [Vector2(50, s.y - 50), 1, -1], [Vector2(s.x - 50, s.y - 50), -1, -1]]:
			var o: Vector2 = c[0]
			var pts: PackedVector2Array = PackedVector2Array([o + Vector2(0, 74 * int(c[2])), o, o + Vector2(74 * int(c[1]), 0)])
			draw_polyline(pts, Color(Pal.TEXT, 0.35), 14.0, true)
			draw_polyline(pts, Color.WHITE, 9.0, true)
		var w: float = Pal.bold().get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x
		draw_style_box(Pal.box(Color(Pal.TEXT, 0.8), Color(0, 0, 0, 0), 0, 24, 0), Rect2(36, s.y - 112, w + 48, 72))
		draw_string(Pal.bold(), Vector2(60, s.y - 65), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Pal.BG)


func _ready() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var root: VBoxContainer = Pal.vbox(22)
	add_child(root)
	var h: HBoxContainer = Pal.hbox(12)
	root.add_child(h)
	h.add_child(Pal.title(tr("Modo foto"), 58))
	h.add_child(Pal.spacer())
	h.add_child(Pal.label(tr("arrastra y pellizca para encuadrar"), 30, Pal.MUTED))

	vp_view = _viewport()
	view = MicroscopeView.new()
	view.circular = false
	view.show_info = false
	view.size = Vector2(PX, PX)
	view.custom_minimum_size = Vector2(PX, PX)
	vp_view.add_child(view)
	vp_photo = _viewport()
	picture = TextureRect.new()
	picture.texture = vp_view.get_texture()
	picture.size = Vector2(PX, PX)
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = load("res://scripts/ui/photo_filter.gdshader")
	picture.material = mat
	vp_photo.add_child(picture)
	frame_node = FrameLayer.new()
	frame_node.size = Vector2(PX, PX)
	vp_photo.add_child(frame_node)

	var box: PanelContainer = Pal.panel(Pal.CARD, Pal.LINE, 5, 8, 5)
	root.add_child(box)
	screen = TextureRect.new()
	screen.texture = vp_photo.get_texture()
	screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	screen.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	screen.custom_minimum_size = Vector2(0, 1000)
	screen.gui_input.connect(_on_screen_input)
	box.add_child(screen)
	guides = Guides.new()
	guides.mouse_filter = Control.MOUSE_FILTER_IGNORE
	guides.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.add_child(guides)
	flash = ColorRect.new()
	flash.color = Color(1, 1, 1, 0)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.add_child(flash)

	root.add_child(Pal.label(tr("Filtro"), 30, Pal.MUTED))
	filter_row = HFlowContainer.new()
	filter_row.add_theme_constant_override("h_separation", 14)
	filter_row.add_theme_constant_override("v_separation", 14)
	root.add_child(filter_row)

	var bar: HBoxContainer = Pal.hbox(20)
	root.add_child(bar)
	var gal: PanelContainer = Pal.panel(Color("#E9E0F2"), Pal.LINE, 4, 34, 6)
	gal.custom_minimum_size = Vector2(170, 150)
	gal.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	gal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	thumb = Art.img("", 136)
	gal.add_child(thumb)
	Pal.tap_area(gal, func() -> void: Events.navigate.emit("galeria", {}))
	bar.add_child(gal)
	bar.add_child(Pal.spacer())
	var shot: Button = Pal.button("", take_photo)
	shot.custom_minimum_size = Vector2(206, 206)
	for st: String in ["normal", "hover", "pressed", "hover_pressed"]:
		shot.add_theme_stylebox_override(st, Pal.box(Pal.CARD, Pal.LINE, 8, 103, 0))
	var core: Panel = Panel.new()
	core.mouse_filter = Control.MOUSE_FILTER_IGNORE
	core.add_theme_stylebox_override("panel", Pal.box(Pal.AMBER, Pal.LINE, 5, 78, 0))
	shot.add_child(core)
	core.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	core.offset_left = 25
	core.offset_top = 25
	core.offset_right = -25
	core.offset_bottom = -25
	bar.add_child(shot)
	bar.add_child(Pal.spacer())
	frame_btn = Pal.chip(tr("Marco"), false, _next_frame, 32)
	frame_btn.custom_minimum_size = Vector2(170, 110)
	frame_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.add_child(frame_btn)
	visibility_changed.connect(_on_visibility)


func _viewport() -> SubViewport:
	var v: SubViewport = SubViewport.new()
	v.size = Vector2i(PX, PX)
	v.disable_3d = true
	v.gui_disable_input = true
	v.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(v)
	return v


func _on_visibility() -> void:
	var mode: SubViewport.UpdateMode = SubViewport.UPDATE_ALWAYS if is_visible_in_tree() else SubViewport.UPDATE_DISABLED
	vp_view.render_target_update_mode = mode
	vp_photo.render_target_update_mode = mode
	view.set_process(is_visible_in_tree())
	_touches.clear()


func open(args: Dictionary) -> void:
	var p: PlateState = GameState.plate
	if p == null:
		return
	view.setup(p, DataDB.sp(p.species_id))
	view.light = str(args.get("light", view.light))
	view.stain = str(args.get("stain", view.stain))
	view.zoom = float(args.get("zoom", view.zoom))
	view.pan = Vector2.ZERO
	if filter == "gram" and view.gram_kind() == "":
		filter = "natural"
	_sync()


func _sync() -> void:
	Pal.clear(filter_row)
	for f: Array in FILTERS:
		if str(f[0]) == "gram" and view.gram_kind() == "":
			continue
		filter_row.add_child(Pal.chip(tr(str(f[1])), str(f[0]) == filter, func() -> void:
			filter = str(f[0])
			call_deferred("_sync")))
	var m: ShaderMaterial = picture.material as ShaderMaterial
	var dark: bool = view.light != "blanca"
	var tones: Dictionary = {
		"gram": [Color("#5B3C86") if view.gram_kind() == "pos" else Color("#B5536E"), Color("#F9F3F6")],
		"azul": [Color("#1F4E63"), Color("#E6F3F8")],
		"sepia": [Color("#4A3322"), Color("#F3E2C3")],
		"cuaderno": [Color("#33463F"), Color("#FBF6EE")],
	}
	m.set_shader_parameter("amount", 0.0 if filter == "natural" else 1.0)
	m.set_shader_parameter("invert", 1.0 if dark and filter in ["gram", "cuaderno"] else 0.0)
	if tones.has(filter):
		var a: Color = tones[filter][0]
		var b: Color = tones[filter][1]
		m.set_shader_parameter("shade", Vector3(a.r, a.g, a.b))
		m.set_shader_parameter("paper", Vector3(b.r, b.g, b.b))
	frame_node.kind = frame
	frame_node.caption = GameState.plate.pet_name if GameState.plate != null else ""
	frame_node.queue_redraw()
	frame_btn.text = tr(str(FRAME_NAMES[frame])) if frame != "" else tr("Marco")
	guides.caption = caption()
	guides.visible = frame == ""
	guides.queue_redraw()
	thumb.texture = PhotoStore.texture(str((GameState.photos[-1] as Dictionary)["archivo"])) if not GameState.photos.is_empty() else null


func caption() -> String:
	var p: PlateState = GameState.plate
	if p == null:
		return ""
	var how: String = {"oscuro": tr("campo oscuro"), "azul": tr("fluorescencia azul"), "verde": tr("fluorescencia verde")}.get(view.light, "")
	if view.stain != "":
		how = tr("Gram") if view.stain == "gram" else tr("esporas")
	return "%s%s · %d×" % [p.pet_name, " · " + how if how != "" else "", int(round(view.zoom))]


func _next_frame() -> void:
	if int(GameState.equipment.get("camara", 0)) < 1:
		Events.toast.emit(tr("Los marcos llegan con la Cámara. Cómprala en Equipo."))
		return
	frame = FRAMES[(FRAMES.find(frame) + 1) % FRAMES.size()]
	call_deferred("_sync")


func _max_zoom() -> float:
	return 100.0 if int(GameState.equipment.get("microscopio", 1)) >= 2 else 60.0


func _set_zoom(z: float) -> void:
	view.zoom = clampf(z, 30.0, _max_zoom())
	guides.caption = caption()
	guides.queue_redraw()


func _on_screen_input(e: InputEvent) -> void:
	var k: float = float(PX) / maxf(1.0, minf(screen.size.x, screen.size.y))
	if e is InputEventScreenTouch:
		var t: InputEventScreenTouch = e
		if t.pressed:
			_touches[t.index] = t.position
		else:
			_touches.erase(t.index)
	elif e is InputEventScreenDrag:
		var d: InputEventScreenDrag = e
		if _touches.size() >= 2 and _touches.has(d.index):
			var before: float = _spread()
			_touches[d.index] = d.position
			if before > 10.0:
				_set_zoom(view.zoom * _spread() / before)
		elif _touches.size() == 1:
			_touches[d.index] = d.position
			view.pan += d.relative * k
	elif e is InputEventMouseMotion and _touches.is_empty() and ((e as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		view.pan += (e as InputEventMouseMotion).relative * k
	elif e is InputEventMouseButton and (e as InputEventMouseButton).pressed:
		if (e as InputEventMouseButton).button_index == MOUSE_BUTTON_WHEEL_UP:
			_set_zoom(view.zoom * 1.1)
		elif (e as InputEventMouseButton).button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_set_zoom(view.zoom / 1.1)
	accept_event()
	screen.accept_event()


func _spread() -> float:
	var v: Array = _touches.values()
	return (v[0] as Vector2).distance_to(v[1] as Vector2)


func take_photo() -> void:
	if _busy or GameState.plate == null:
		return
	if GameState.photos.size() >= MAX_PHOTOS:
		Events.toast.emit(tr("La galería está llena (%d fotos). Borra alguna para seguir.") % MAX_PHOTOS)
		return
	_busy = true
	await RenderingServer.frame_post_draw
	var img: Image = vp_photo.get_texture().get_image()
	var info: Dictionary = PhotoStore.save(img, caption(), GameState.plate)
	_busy = false
	if info.is_empty():
		Events.toast.emit(tr("No se pudo guardar la foto."))
		return
	GameState.photos.append(info)
	GameState.dirty = true
	SaveManager.request_save()
	flash.color.a = 0.9
	create_tween().tween_property(flash, "color:a", 0.0, 0.35)
	Events.toast.emit(tr("Foto guardada en tu galería."))
	_sync()
