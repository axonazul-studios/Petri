class_name Dropper
extends Button
## Gotero de medio: se arrastra hasta la placa (o se toca para aplicarlo).

var medium_id: String = ""


func _get_drag_data(_at_position: Vector2) -> Variant:
	var prev: PanelContainer = Pal.card()
	var h: HBoxContainer = Pal.hbox(8)
	prev.add_child(h)
	h.add_child(Glyph.make("nutrientes", 56))
	h.add_child(Pal.label(DataDB.medium_name(medium_id), 34))
	prev.modulate = Color(1, 1, 1, 0.85)
	set_drag_preview(prev)
	return {"kind": "dropper", "medium": medium_id}
