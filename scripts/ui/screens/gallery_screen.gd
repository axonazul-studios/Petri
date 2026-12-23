class_name GalleryScreen
extends ScrollContainer
## Galería de fotos: verlas, ponerlas en el corcho de la Mesa o borrarlas.

signal confirm(title: String, body: String, yes: String, cb: Callable)

var content: VBoxContainer
var selected: int = -1


func _ready() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content = Pal.vbox(24)
	add_child(content)


func open(_args: Dictionary) -> void:
	selected = GameState.photos.size() - 1
	refresh()


func refresh() -> void:
	Pal.clear(content)
	var h: HBoxContainer = Pal.hbox(12)
	content.add_child(h)
	h.add_child(Pal.title(tr("Galería"), 58))
	h.add_child(Pal.spacer())
	var n: int = GameState.photos.size()
	h.add_child(Pal.label(tr("%d fotos") % n if n != 1 else tr("1 foto"), 32, Pal.MUTED))
	if n == 0:
		content.add_child(Pal.label(tr("Aún no hay fotos. Toma una desde el microscopio con «Modo foto»."), 36, Pal.MUTED, true))
		return
	selected = clampi(selected, 0, n - 1)
	var ph: Dictionary = GameState.photos[selected]
	var big: PanelContainer = Pal.panel(Pal.CARD, Pal.LINE, 4, 16, 14)
	content.add_child(big)
	var bv: VBoxContainer = Pal.vbox(10)
	big.add_child(bv)
	var t: TextureRect = Art.img("", 0)
	t.texture = PhotoStore.texture(str(ph["archivo"]))
	t.custom_minimum_size = Vector2(0, 780)
	bv.add_child(t)
	var cl: Label = Pal.label("%s · %s" % [str(ph["texto"]), Pal.date(str(ph["fecha"]))], 32, Pal.MUTED, true)
	cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bv.add_child(cl)
	var row: HBoxContainer = Pal.hbox(18)
	content.add_child(row)
	var on_cork: bool = GameState.cork_photo == str(ph["archivo"])
	var b1: Button = Pal.button(tr("Quitar del corcho") if on_cork else tr("Poner en el corcho"), func() -> void:
		GameState.cork_photo = "" if on_cork else str(ph["archivo"])
		GameState.dirty = true
		SaveManager.request_save()
		if not on_cork:
			Events.toast.emit(tr("Lista: tu foto ya está en el corcho de la Mesa."))
		call_deferred("refresh"), "", 36)
	b1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(b1)
	var b2: Button = Pal.button(tr("Borrar"), func() -> void:
		confirm.emit(tr("Borrar foto"), tr("Esta foto se borrará de tu galería. No se puede deshacer."), tr("Borrar"), _delete.bind(str(ph["archivo"]))), "FlatButton", 36)
	b2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(b2)
	var g: GridContainer = Pal.grid(3, 18)
	content.add_child(g)
	for i: int in range(n - 1, -1, -1):
		var e: Dictionary = GameState.photos[i]
		var c: PanelContainer = Pal.panel(Pal.CARD, Pal.LINE, 7 if i == selected else 2, 14, 8)
		var im: TextureRect = Art.img("", 0)
		im.texture = PhotoStore.texture(str(e["archivo"]))
		im.custom_minimum_size = Vector2(0, 290)
		c.add_child(im)
		Pal.tap_area(c, func() -> void:
			selected = i
			scroll_vertical = 0
			call_deferred("refresh"))
		g.add_child(c)


func _delete(file: String) -> void:
	PhotoStore.remove(file)
	GameState.photos = GameState.photos.filter(func(e: Dictionary) -> bool: return str(e["archivo"]) != file)
	if GameState.cork_photo == file:
		GameState.cork_photo = ""
	GameState.dirty = true
	SaveManager.request_save()
	refresh()
