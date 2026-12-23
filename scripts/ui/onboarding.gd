class_name Onboarding
extends Control
## Inicio: animación de la caja que se abre, elegir mascota y nombrarla.

signal done(species_id: String, pet_name: String)
signal cancelled

const DIFICULTAD: Dictionary = {
	"b_subtilis": "Fácil", "s_cerevisiae": "Media", "c_reinhardtii": "Tranquila", "a_fischeri": "Necesita sal",
}
const NOMBRES: Dictionary = {
	"b_subtilis": "Heno", "s_cerevisiae": "Levi", "c_reinhardtii": "Clami", "a_fischeri": "Luma",
}


class Intro:
	extends Control
	var lid: float = 0.0
	var shine: float = 0.0

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var r: float = minf(size.x, size.y) * 0.42
		draw_circle(c + Vector2(10, 16), r, Color(0, 0, 0, 0.08))
		draw_circle(c, r, Pal.GLASS)
		draw_circle(c, r * 0.9, Color("#E6D3A3"))
		draw_arc(c, r * 0.9, 0, TAU, 80, Color(Pal.LINE, 0.6), 2.0, true)
		draw_arc(c, r, 0, TAU, 80, Pal.LINE, 4.0, true)
		draw_arc(c, r * 0.75, deg_to_rad(200), deg_to_rad(200 + 60.0 * shine), 20, Color(1, 1, 1, 0.7), 10.0, true)
		var lc: Vector2 = c + Vector2(lid * size.x * 0.9, -lid * r * 0.6)
		draw_circle(lc, r * 1.04, Color(Pal.GLASS, 0.7 * (1.0 - lid * 0.6)))
		draw_arc(lc, r * 1.04, 0, TAU, 80, Color(Pal.LINE, 1.0 - lid * 0.5), 4.0, true)


var box: VBoxContainer
var chosen: String = ""
var name_edit: LineEdit
var first_time: bool = true
var can_cancel: bool = false  ## al sembrar otra cepa se puede volver sin elegir


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg: ColorRect = ColorRect.new()
	bg.color = Pal.BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 48)
	margin.add_theme_constant_override("margin_top", 120)
	margin.add_theme_constant_override("margin_bottom", 80)
	add_child(margin)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	margin.add_child(scroll)
	box = Pal.vbox(28)
	scroll.add_child(box)
	if first_time:
		_show_intro()
	else:
		_show_choose()


func _show_intro() -> void:
	Pal.clear(box)
	var title: Label = Pal.label("Petri", 120)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var sub: Label = Pal.label(tr("Tu mascota vive en una caja de Petri."), 44, Pal.TEXT, true)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(sub)
	var intro: Intro = Intro.new()
	intro.custom_minimum_size = Vector2(0, 900)
	box.add_child(intro)
	var tw: Tween = create_tween()
	tw.tween_interval(0.6)
	tw.tween_property(intro, "lid", 1.0, 2.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_property(intro, "shine", 1.0, 2.2)
	tw.parallel().tween_method(func(_v: float) -> void: intro.queue_redraw(), 0.0, 1.0, 2.2)
	var note: Label = Pal.label(tr("Cuidarás un microorganismo real e inofensivo. Crece según su biología real y, si lo descuidas, no muere: forma su estructura de latencia."), 34, Pal.MUTED, true)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(note)
	box.add_child(Pal.button(tr("Abrir la caja"), _show_choose, "AccentButton", 46))


func _show_choose() -> void:
	Pal.clear(box)
	box.add_child(Pal.title(tr("Elige tu mascota") if not can_cancel else tr("Siembra una cepa nueva"), Pal.FS_TITLE, true))
	box.add_child(Pal.label(tr("Todas son de nivel de bioseguridad 1: inofensivas."), 32, Pal.MUTED, true))
	for id: String in GameState.unlocked_species:
		if not DataDB.is_mvp(id):
			continue
		var sp: Dictionary = DataDB.sp(id)
		var card: PanelContainer = Pal.card()
		var v: VBoxContainer = Pal.vbox(10)
		card.add_child(v)
		var top: HBoxContainer = Pal.hbox(20)
		v.add_child(top)
		top.add_child(Art.mascot(id, "", 150))
		var tl: Label = Pal.title(str(sp["nombre_comun"]), 46, true)
		tl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top.add_child(tl)
		top.add_child(Pal.pill(tr(str(DIFICULTAD.get(id, ""))), Pal.BG, 30))
		v.add_child(Pal.label(str(sp["nombre_cientifico"]) + " · " + str(sp["grupo"]), 30, Pal.MUTED, true))
		v.add_child(Pal.label(str(sp["rasgo_unico"]), 34, Pal.TEXT, true))
		var info: String = tr("Duplica cada %s h de juego · Medio: %s · Óptimo %d °C") % [Pal.num(float(sp["td_juego_h"]), 1), DataDB.medium_name(str(sp["medio"])).trim_prefix("Medio "), int(sp["temperatura"]["opt"])]
		v.add_child(Pal.label(info, 30, Pal.MUTED, true))
		var bt: Button = Pal.button(tr("Elegir"), _choose.bind(id))
		v.add_child(bt)
		box.add_child(card)
	var later: Label = Pal.label(tr("Más especies llegan con proyectos y en la versión 1.0."), 30, Pal.MUTED, true)
	box.add_child(later)
	if can_cancel:
		box.add_child(Pal.button(tr("Volver a la incubadora"), cancel, "FlatButton"))


func cancel() -> void:
	cancelled.emit()
	queue_free()


func _choose(id: String) -> void:
	chosen = id
	Pal.clear(box)
	var sp: Dictionary = DataDB.sp(id)
	box.add_child(Pal.title(tr("Ponle nombre"), Pal.FS_TITLE))
	var pet: Control = Art.mascot(id, "feliz", 420)
	pet.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(pet)
	box.add_child(Pal.label(tr("Tu %s (%s) está a punto de llegar a su placa de %s.") % [str(sp["nombre_comun"]).to_lower(), str(sp["nombre_cientifico"]), DataDB.medium_name(str(sp["medio"]))], 36, Pal.TEXT, true))
	name_edit = LineEdit.new()
	name_edit.text = str(NOMBRES.get(id, "Cepa"))
	name_edit.max_length = 18
	name_edit.custom_minimum_size = Vector2(0, 120)
	name_edit.add_theme_font_size_override("font_size", 48)
	name_edit.select_all_on_focus = true
	box.add_child(name_edit)
	box.add_child(Pal.button(tr("Inocular la placa"), _confirm, "AccentButton", 46))
	box.add_child(Pal.button(tr("Elegir otra"), _show_choose, "FlatButton"))


func _confirm() -> void:
	var n: String = name_edit.text.strip_edges()
	if n == "":
		n = str(NOMBRES.get(chosen, "Cepa"))
	done.emit(chosen, n)
	queue_free()
