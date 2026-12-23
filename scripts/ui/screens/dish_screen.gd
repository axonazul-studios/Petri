class_name DishScreen
extends ScrollContainer
## Ficha de una placa abierta desde la incubadora.

var uid: int = 0
var content: VBoxContainer


func _ready() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content = Pal.vbox(24)
	add_child(content)
	Events.plate_updated.connect(refresh, CONNECT_DEFERRED)


func open(args: Dictionary) -> void:
	uid = int(args.get("uid", uid))
	refresh()


func refresh() -> void:
	if not is_visible_in_tree():
		return
	Pal.clear(content)
	var p: PlateState = GameState.plate_by_uid(uid)
	if p == null:
		content.add_child(Pal.label(tr("Esta placa ya no está en la incubadora."), 36, Pal.MUTED, true))
		return
	var sp: Dictionary = DataDB.sp(p.species_id)
	var dish: PlateView = PlateView.new()
	dish.mini = true
	dish.custom_minimum_size = Vector2(0, 760)
	dish.set_plate(p, sp)
	content.add_child(dish)
	var h: HBoxContainer = Pal.hbox(12)
	content.add_child(h)
	h.add_child(Pal.title(p.pet_name, 58))
	h.add_child(Pal.spacer())
	h.add_child(Pal.label(tr("Día %d · %d h") % [p.day_index() + 1, int(fmod(p.t_h, 24.0))], 32, Pal.MUTED))
	content.add_child(Pal.label("%s · %s · %s" % [str(sp["nombre_cientifico"]), str(sp["nombre_comun"]).to_lower(), tr("fase %s") % GameState.phase_name(p)], 34, Pal.MUTED, true))
	var alert: String = GameState.alert_for(p)
	if alert != "":
		var a: PanelContainer = Pal.panel(Pal.PEACH, Pal.LINE, 3, 36, 22)
		var al: Label = Pal.label("%s %s." % [p.pet_name, alert], 36, Pal.ALERT, true)
		al.add_theme_font_override("font", Pal.bold())
		a.add_child(al)
		content.add_child(a)
	var mr: HBoxContainer = Pal.hbox(20)
	content.add_child(mr)
	var m1: MeterCard = MeterCard.new("nutrientes", tr("Nutrientes"), Pal.AMBER if p.nutrients < 25.0 else Pal.MINT)
	m1.set_value(str(int(round(p.nutrients))), p.nutrients / 100.0, tr("Bajo") if p.nutrients < 25.0 else tr("Bien"), p.nutrients < 25.0)
	mr.add_child(m1)
	var m2: MeterCard = MeterCard.new("limpieza", tr("Desechos"), Pal.LAVENDER)
	m2.set_value(str(int(round(p.waste))), p.waste / 100.0, tr("Altos") if p.waste > 60.0 else tr("Bien"), p.waste > 60.0)
	mr.add_child(m2)
	content.add_child(Pal.button(tr("Cuidar"), func() -> void:
		GameState.observe(p)
		Events.navigate.emit("placa", {})))
	var br: HBoxContainer = Pal.hbox(20)
	content.add_child(br)
	var bm: Button = Pal.button(tr("Ver en microscopio"), func() -> void:
		GameState.observe(p)
		Events.navigate.emit("microscopio", {}), "FlatButton", 34)
	bm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	br.add_child(bm)
	var ped: PlateState = GameState.pedestal()
	if ped != p:
		var bp: Button = Pal.button(tr("Poner en pedestal") if ped == null else tr("Cambiar por esta"), func() -> void:
			GameState.put_on_pedestal(p)
			Events.toast.emit(tr("%s ya está en el pedestal.") % p.pet_name)
			Events.navigate.emit("mesa", {"zone": "mesa"}), "AccentButton", 34)
		bp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		br.add_child(bp)
	var note: Label = Pal.label("", 30, Pal.MUTED, true)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.text = tr("Esta placa está en el pedestal.") if ped == p else (tr("%s está en el pedestal: regresará sola a la incubadora.") % ped.pet_name if ped != null else tr("El pedestal está vacío."))
	content.add_child(note)
