class_name PlateChips
extends HFlowContainer
## Pastillas para cambiar de placa sin salir de la pantalla (solo si hay más de una).

var _key: String = "-"


func _ready() -> void:
	add_theme_constant_override("h_separation", 14)
	add_theme_constant_override("v_separation", 14)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Events.plate_updated.connect(refresh, CONNECT_DEFERRED)
	visibility_changed.connect(refresh)
	refresh()


func refresh() -> void:
	var list: Array[PlateState] = GameState._sorted_plates()
	var key: String = ""
	for p: PlateState in list:
		key += "%d:%s:%s:%s|" % [p.uid, p.pet_name, p == GameState.plate, GameState.alert_for(p) != ""]
	if key == _key:
		return
	_key = key
	Pal.clear(self)
	visible = list.size() > 1
	if not visible:
		return
	for p: PlateState in list:
		var on: bool = p == GameState.plate
		add_child(Pal.chip(p.pet_name + ("  !" if GameState.alert_for(p) != "" and not on else ""), on, GameState.observe.bind(p)))
