class_name PlateState
extends RefCounted
## Estado completo de una placa (una generación). Sin nodos: serializable a JSON.

const KEYS: Array[String] = [
	"uid", "slot", "comfort_day",
	"species_id", "pet_name", "rng_seed", "t_h", "start_hour", "d", "nutrients", "waste",
	"temp_knob", "ph", "salt", "medium_id", "o2_h", "light_mode", "dormant", "stress_h",
	"germ_h", "latencies", "in_fridge", "fridge_h", "wrong_medium_h", "bond_xp", "bond_level",
	"pets_today", "last_day", "mold", "mold_t", "intruders", "phage", "heat_h", "blackout_h",
	"spore_h", "reseeds", "mutations", "counters", "history", "glow_seen", "created_unix",
	"last_floor_d", "stage", "feed_waste", "dormant_days_streak",
]

enum Light { OFF, ON, TIMER }

var uid: int = 0  ## identificador único dentro de la partida
var slot: int = 0  ## ranura de la incubadora (0 a 5)
var comfort_day: int = -1  ## último día en que dio el Vínculo del medio al 100 %
var species_id: String = ""
var pet_name: String = ""
var rng_seed: int = 1
var t_h: float = 0.0  ## horas de simulación desde la inoculación
var start_hour: float = 9.0  ## hora del día al inocular (para el ciclo de luz)
var d: float = 0.0  ## duplicaciones acumuladas
var nutrients: float = 100.0  ## S (0–100)
var waste: float = 0.0  ## W (0–100)
var temp_knob: float = 30.0
var ph: float = 7.0
var salt: float = 1.0
var medium_id: String = "lb"
var o2_h: float = 8.0  ## horas restantes de oxígeno al 100 %
var light_mode: int = Light.OFF
var dormant: bool = false
var stress_h: float = 0.0
var germ_h: float = 0.0
var latencies: int = 0
var in_fridge: bool = false
var fridge_h: float = 0.0
var wrong_medium_h: float = 0.0
var bond_xp: float = 0.0
var bond_level: int = 0
var pets_today: int = 0
var last_day: int = 0
var mold: bool = false
var mold_t: float = 0.0
var intruders: bool = false
var phage: bool = false
var heat_h: float = 0.0
var blackout_h: float = 0.0
var spore_h: float = 0.0
var reseeds: int = 0
var mutations: Array[String] = []
var counters: Dictionary = {}
var history: Array = []  ## [t_h, d, S, W] cada hora
var glow_seen: bool = false
var created_unix: float = 0.0
var last_floor_d: int = 0
var stage: int = 1
var feed_waste: float = 0.0  ## nutrientes desperdiciados (alimentar con la placa llena)
var dormant_days_streak: int = 0


func to_dict() -> Dictionary:
	var out: Dictionary = {}
	for k: String in KEYS:
		out[k] = get(k)
	return out


func from_dict(data: Dictionary) -> void:
	for k: String in KEYS:
		if not data.has(k):
			continue
		var v: Variant = data[k]
		var cur: Variant = get(k)
		match typeof(cur):
			TYPE_INT:
				set(k, int(v))
			TYPE_FLOAT:
				set(k, float(v))
			TYPE_BOOL:
				set(k, bool(v))
			TYPE_STRING:
				set(k, str(v))
			TYPE_ARRAY:
				if k == "mutations":
					mutations.assign(v as Array)
				else:
					set(k, (v as Array).duplicate(true))
			TYPE_DICTIONARY:
				set(k, (v as Dictionary).duplicate(true))
			_:
				set(k, v)


func has_mutation(id: String) -> bool:
	return mutations.has(id)


func day_index() -> int:
	return int(floor(t_h / 24.0))


func hour_of_day() -> float:
	return fmod(start_hour + t_h, 24.0)
