extends Node
## Carga y valida las tablas de res://data (fuente: GDD).

var balance: Dictionary = {}
var species: Dictionary = {}  ## id -> especie
var species_order: Array[String] = []
var media: Dictionary = {}
var equipment: Dictionary = {}
var equipment_order: Array[String] = []
var events: Dictionary = {}
var projects: Dictionary = {}
var project_order: Array[String] = []
var mutations: Dictionary = {}
var atlas: Dictionary = {}
var atlas_order: Array[String] = []
var guide: Dictionary = {}  ## especie -> ficha de cuidados


func _ready() -> void:
	balance = _load("res://data/balance.json")
	for s: Dictionary in _load_list("res://data/species.json"):
		species[s["id"]] = s
		species_order.append(str(s["id"]))
		_validate_species(s)
	for m: Dictionary in _load_list("res://data/media.json"):
		media[m["id"]] = m
	for q: Dictionary in _load_list("res://data/equipment.json"):
		equipment[q["id"]] = q
		equipment_order.append(str(q["id"]))
	for e: Dictionary in _load_list("res://data/events.json"):
		events[e["id"]] = e
	for p: Dictionary in _load_list("res://data/projects.json"):
		projects[p["id"]] = p
		project_order.append(str(p["id"]))
	for mu: Dictionary in _load_list("res://data/mutations.json"):
		mutations[mu["id"]] = mu
	for a: Dictionary in _load_list("res://data/atlas.json"):
		atlas[a["id"]] = a
		atlas_order.append(str(a["id"]))
	for g: Dictionary in _load_list("res://data/guide.json"):
		guide[g["id"]] = g


func _load(path: String) -> Dictionary:
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("No se pudo abrir " + path)
		return {}
	var data: Variant = JSON.parse_string(f.get_as_text())
	if data is Dictionary:
		return data
	push_error("JSON inválido: " + path)
	return {}


func _load_list(path: String) -> Array:
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("No se pudo abrir " + path)
		return []
	var data: Variant = JSON.parse_string(f.get_as_text())
	if data is Array:
		return data
	push_error("JSON inválido: " + path)
	return []


func _validate_species(s: Dictionary) -> void:
	var t: Dictionary = s["temperatura"]
	assert(float(t["min"]) < float(t["opt"]) and float(t["opt"]) < float(t["max"]), "Temperaturas inválidas en " + str(s["id"]))
	var ph: Dictionary = s["ph"]
	assert(float(ph["min"]) < float(ph["opt"]) and float(ph["opt"]) < float(ph["max"]), "pH inválido en " + str(s["id"]))


func sp(id: String) -> Dictionary:
	return species.get(id, {})


func is_mvp(id: String) -> bool:
	return str(sp(id).get("version", "")) == "mvp"


func medium_name(id: String) -> String:
	return str(media.get(id, {}).get("nombre", id))


func stage_name(stage: int) -> String:
	var names: Array = balance["nombres_etapa"]
	return str(names[clampi(stage, 1, 5) - 1])


## Láminas de un tipo ("organismo" o "concepto"), en orden.
func atlas_ids(kind: String) -> Array[String]:
	return atlas_order.filter(func(id: String) -> bool: return str(atlas[id].get("tipo", "")) == kind)


func equipment_cost(next_level: int) -> int:
	return int(round(float(balance["costo_equipo_base"]) * pow(float(balance["costo_equipo_factor"]), float(next_level - 1))))
