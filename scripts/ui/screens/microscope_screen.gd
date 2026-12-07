class_name MicroscopeScreen
extends ScrollContainer
## Microscopio: zoom 4×–100×, etiquetas ocultables, interacción según especie, guardar lámina.

var view: MicroscopeView
var zoom_slider: HSlider
var zoom_label: Label
var info_label: Label
var progress_label: Label
var labels_btn: Button
var _last_species: String = ""
var _last_stage: int = -1
var _last_dormant: bool = false
var _petted_this_touch: bool = false


func _ready() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var root: VBoxContainer = Pal.vbox(18)
	add_child(root)
	root.add_child(Pal.label(tr("Microscopio"), Pal.FS_TITLE))
	view = MicroscopeView.new()
	view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	view.phototaxis_seconds.connect(_on_phototaxis)
	view.touched.connect(_on_touched)
	root.add_child(view)

	var zr: HBoxContainer = Pal.hbox(16)
	root.add_child(zr)
	zr.add_child(Pal.label(tr("Aumento"), 34))
	zoom_slider = HSlider.new()
	zoom_slider.min_value = 4
	zoom_slider.max_value = 100
	zoom_slider.step = 1
	zoom_slider.value = 100
	zoom_slider.exp_edit = true
	zoom_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	zoom_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	zoom_slider.custom_minimum_size = Vector2(0, 80)
	zoom_slider.value_changed.connect(_on_zoom)
	zr.add_child(zoom_slider)
	zoom_label = Pal.label("100×", 34)
	zoom_label.custom_minimum_size = Vector2(110, 0)
	zr.add_child(zoom_label)

	var br: HBoxContainer = Pal.hbox(16)
	root.add_child(br)
	labels_btn = Pal.button("", _toggle_labels, "FlatButton", 34)
	labels_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	br.add_child(labels_btn)
	var save_btn: Button = Pal.icon_button("camara", tr("Guardar lámina"), _save_sheet, "AccentButton", 34)
	br.add_child(save_btn)

	info_label = Pal.label("", 34, Pal.TEXT, true)
	root.add_child(info_label)
	progress_label = Pal.label("", 32, Pal.MUTED, true)
	root.add_child(progress_label)
	root.add_child(Pal.label(tr("Las imágenes son ilustraciones con tamaños aproximados, no micrografías."), 28, Pal.MUTED, true))

	Events.plate_updated.connect(refresh)
	Events.plate_created.connect(refresh)
	visibility_changed.connect(refresh)
	refresh()


func refresh() -> void:
	var p: PlateState = GameState.plate
	if p == null or not is_visible_in_tree():
		return
	var sp: Dictionary = GameState.species()
	if p.species_id != _last_species:
		# Aumento inicial: que una célula mida unos 100-150 px en pantalla.
		var largo: float = float(sp["arte"]["largo_um"])
		zoom_slider.set_value_no_signal(clampf(round(3000.0 * 130.0 / (largo * 1000.0)), 4.0, 100.0))
		zoom_label.text = "%d×" % int(zoom_slider.value)
	if p.species_id != _last_species or p.stage != _last_stage or p.dormant != _last_dormant or view.plate != p:
		view.setup(p, sp)
		_last_species = p.species_id
		_last_stage = p.stage
		_last_dormant = p.dormant
	var lvl: int = int(GameState.equipment.get("microscopio", 1))
	zoom_slider.max_value = 100.0 if lvl >= 2 else 40.0
	view.zoom = zoom_slider.value
	view.phase_contrast = lvl >= 3
	view.show_labels = GameState.show_labels
	labels_btn.text = tr("Ocultar etiquetas") if GameState.show_labels else tr("Mostrar etiquetas")
	info_label.text = _info(p, sp)
	progress_label.visible = GameState.projects_active.has("fototaxis") and p.species_id == "c_reinhardtii"
	progress_label.text = tr("Proyecto Fototaxis: mantén el dedo 10 s mientras el alga te sigue (%s s).") % Pal.num(GameState.phototaxis_s, 1)


func _info(p: PlateState, sp: Dictionary) -> String:
	if p.in_fridge:
		return tr("En el refrigerador nada se mueve: a 4 °C todo se detiene.")
	if p.dormant:
		return tr("En latencia (%s): sin movimiento ni crecimiento hasta que mejore el medio.") % str(sp["latencia"]).to_lower()
	match str(sp["arte"]["forma"]):
		"bacilo":
			return tr("Toca y mantén: tu dedo es una gota de glucosa. Las bacterias nadan hacia ella con carreras y giros (quimiotaxis).")
		"vibrio":
			return tr("Toca y mantén: nadan rápido hacia la gota con su flagelo polar. En etapa 4 la colonia brilla (quórum).")
		"levadura":
			return tr("La levadura no tiene flagelos: no nada. Al tocarla verás crecer los brotes y burbujas de CO2.")
		"alga_biflagelada":
			return tr("Mantén el dedo: es luz. El alga gira y nada hacia ella con sus dos flagelos (fototaxis).")
	return ""


func _on_zoom(v: float) -> void:
	zoom_label.text = "%d×" % int(v)
	view.zoom = v


func _toggle_labels() -> void:
	GameState.show_labels = not GameState.show_labels
	GameState.dirty = true
	refresh()


func _save_sheet() -> void:
	var p: PlateState = GameState.plate
	if p == null:
		return
	var id: String = "atl_" + p.species_id
	if GameState.atlas.has(id):
		Events.toast.emit(tr("Esta lámina ya está en tu Bitácora."))
	else:
		GameState.unlock_atlas(id)


func _on_touched() -> void:
	var p: PlateState = GameState.plate
	if p == null or p.dormant or p.in_fridge:
		return
	if GameState.pet():
		Events.toast.emit(tr("Vínculo +1 (%d/5 hoy).") % p.pets_today)


func _on_phototaxis(s: float) -> void:
	GameState.report_phototaxis(s)
	if progress_label.visible:
		progress_label.text = tr("Proyecto Fototaxis: mantén el dedo 10 s mientras el alga te sigue (%s s).") % Pal.num(s, 1)
