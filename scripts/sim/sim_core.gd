class_name SimCore
extends RefCounted
## Simulación determinista de una placa (paso de 10 min).
## ritmo r = f(T)·f(pH)·f(sal)·f(O2)·f(luz)·f(S)·f(W)·max(0.05, 1 − (d/25)^4)
## duplicaciones/h = r / td_juego. Sin nodos: se puede probar en modo headless.

const STEP_H: float = 1.0 / 6.0

var bal: Dictionary
var media: Dictionary  ## id -> diccionario del medio
var events_enabled: bool = true
var event_pool: Array[String] = ["moho", "intrusas", "fago", "apagon", "ola_calor", "desecacion", "esporulacion"]


func _init(balance: Dictionary, media_by_id: Dictionary) -> void:
	bal = balance
	media = media_by_id


# ---------------------------------------------------------------- parámetros

func b(key: String) -> float:
	return float(bal[key])


static func td_from_real(td_real_min: float) -> float:
	return clampf(7.0 * pow(td_real_min / 60.0, 0.2), 5.0, 12.0)


func t_min(p: PlateState, sp: Dictionary) -> float:
	return float(sp["temperatura"]["min"]) - (3.0 if p.has_mutation("psicrotolerante") else 0.0)


func t_opt(_p: PlateState, sp: Dictionary) -> float:
	return float(sp["temperatura"]["opt"])


func t_max(p: PlateState, sp: Dictionary) -> float:
	return float(sp["temperatura"]["max"]) + (3.0 if p.has_mutation("termotolerante") else 0.0)


func ph_min(p: PlateState, sp: Dictionary) -> float:
	return float(sp["ph"]["min"]) - (0.5 if p.has_mutation("acidotolerante") else 0.0)


func ph_opt(_p: PlateState, sp: Dictionary) -> float:
	return float(sp["ph"]["opt"])


func ph_max(_p: PlateState, sp: Dictionary) -> float:
	return float(sp["ph"]["max"])


func salt_min(_p: PlateState, sp: Dictionary) -> float:
	return float(sp["sal"]["min"])


func salt_max(p: PlateState, sp: Dictionary) -> float:
	return float(sp["sal"]["max"]) + (2.0 if p.has_mutation("halotolerante") else 0.0)


func td(p: PlateState, sp: Dictionary) -> float:
	var base: float = float(sp["td_juego_h"])
	return base * (0.9 if p.has_mutation("rapido") else 1.0)


func stage_for(d: float) -> int:
	var th: Array = bal["etapas"]
	var st: int = 1
	for i: int in range(1, 5):
		if d >= float(th[i]):
			st = i + 1
	return st


func stage_progress(d: float) -> float:
	var th: Array = bal["etapas"]
	var st: int = stage_for(d)
	var lo: float = float(th[st - 1])
	var hi: float = float(th[st])
	return clampf((d - lo) / (hi - lo), 0.0, 1.0)


func is_mature(p: PlateState) -> bool:
	return p.d >= b("duplicaciones_totales") - 0.001


# ---------------------------------------------------------------- factores

func eff_temp(p: PlateState) -> float:
	if p.in_fridge:
		return b("refrigerador_temp")
	if p.blackout_h > 0.0:
		return b("temp_ambiente_lab")
	var t: float = p.temp_knob
	if p.heat_h > 0.0:
		t += b("ola_calor_extra")
	return t


func f_temp(p: PlateState, sp: Dictionary) -> float:
	return Cardinal.f(eff_temp(p), t_min(p, sp), t_opt(p, sp), t_max(p, sp))


func f_ph(p: PlateState, sp: Dictionary) -> float:
	return Cardinal.f(p.ph, ph_min(p, sp), ph_opt(p, sp), ph_max(p, sp))


func f_salt(p: PlateState, sp: Dictionary) -> float:
	if p.salt < salt_min(p, sp) - 0.001 or p.salt > salt_max(p, sp) + 0.001:
		return 0.0
	return 1.0


func f_o2(p: PlateState, sp: Dictionary) -> float:
	if p.o2_h > 0.0:
		return 1.0
	var table: Dictionary = bal["ajuste_o2_sin_agitar"]
	return float(table.get(str(sp["oxigeno"]), 1.0))


func is_phototroph(sp: Dictionary) -> bool:
	return bool(sp["luz"]["fotosintetico"])


func light_is_on(p: PlateState, sp: Dictionary) -> bool:
	match p.light_mode:
		PlateState.Light.ON:
			return true
		PlateState.Light.TIMER:
			var on_h: float = float(sp["luz"]["horas_luz"])
			if on_h <= 0.0:
				on_h = 12.0
			var h: float = fmod(p.hour_of_day() - 8.0 + 24.0, 24.0)
			return h < on_h
	return false


func f_light(p: PlateState, sp: Dictionary) -> float:
	if not is_phototroph(sp):
		return 1.0
	match p.light_mode:
		PlateState.Light.ON:
			return b("luz_constante")
		PlateState.Light.TIMER:
			return 1.0
	return b("luz_apagada")


func ambient(p: PlateState, sp: Dictionary) -> float:
	var a: float = f_temp(p, sp) * f_ph(p, sp) * f_salt(p, sp) * f_o2(p, sp) * f_light(p, sp)
	if p.wrong_medium_h > 0.0:
		a *= b("medio_equivocado_ambiente")
	return a


func contamination_factor(p: PlateState) -> float:
	var c: float = 1.0
	if p.mold:
		c *= b("moho_factor")
	if p.intruders:
		c *= b("intrusas_factor")
	if p.phage:
		c *= b("fago_factor")
	return c


func cleanliness(p: PlateState) -> float:
	return clampf((100.0 - p.waste) / 100.0, 0.0, 1.0)


func slow_factor(d: float) -> float:
	return maxf(b("freno_min"), 1.0 - pow(d / b("freno_d"), 4.0))


func rate(p: PlateState, sp: Dictionary) -> float:
	var smooth: float = 0.7 if p.has_mutation("biopelicula") else 1.0
	return ambient(p, sp) * Cardinal.monod(p.nutrients, b("ks_nutrientes")) \
		* Cardinal.waste(p.waste, smooth) * slow_factor(p.d) * contamination_factor(p)


func is_stressed(p: PlateState, sp: Dictionary) -> bool:
	return p.nutrients < 1.0 or ambient(p, sp) * cleanliness(p) < b("latencia_umbral")


func doublings_per_hour(p: PlateState, sp: Dictionary) -> float:
	if p.dormant or p.in_fridge or p.spore_h > 0.0:
		return 0.0
	return rate(p, sp) / td(p, sp)


# ---------------------------------------------------------------- paso

func step(p: PlateState, sp: Dictionary, equip: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var dt: float = STEP_H
	p.t_h += dt
	p.o2_h = maxf(0.0, p.o2_h - dt)
	if p.o2_h <= 0.0 and int(equip.get("agitador", 0)) >= 1 and not p.in_fridge:
		p.o2_h = b("oxigeno_horas")
	p.wrong_medium_h = maxf(0.0, p.wrong_medium_h - dt)
	p.heat_h = maxf(0.0, p.heat_h - dt)
	p.blackout_h = maxf(0.0, p.blackout_h - dt)

	var day: int = p.day_index()
	if day > p.last_day:
		p.last_day = day
		out.append_array(_daily(p, sp, equip, day))

	_record_history(p)

	if p.in_fridge:
		p.fridge_h += dt
		var lvl: int = clampi(int(equip.get("refrigerador", 1)), 1, 2)
		var days: Array = bal["refrigerador_dias"]
		if p.fridge_h >= float(days[lvl - 1]) * 24.0:
			p.in_fridge = false
			p.fridge_h = 0.0
			out.append({"type": "fridge_out"})
		return out

	if p.spore_h > 0.0:
		p.spore_h -= dt
		if p.spore_h <= 0.0:
			p.spore_h = 0.0
			out.append({"type": "wake_spore"})
		return out

	var stressed: bool = is_stressed(p, sp)
	if p.dormant:
		if stressed:
			p.germ_h = 0.0
		else:
			p.germ_h += dt
			if p.germ_h >= b("germinacion_horas"):
				p.dormant = false
				p.stress_h = 0.0
				p.germ_h = 0.0
				out.append({"type": "wake"})
		_track(p, sp, dt)
		return out

	if stressed:
		p.stress_h += dt
		if p.stress_h >= b("latencia_horas"):
			p.dormant = true
			p.latencies += 1
			p.germ_h = 0.0
			out.append({"type": "dormant"})
			return out
	else:
		p.stress_h = 0.0

	var r: float = rate(p, sp)
	var tdv: float = td(p, sp)
	p.d = minf(p.d + r / tdv * dt, b("freno_d") - 1.0)
	var cons: float = b("consumo_base") * r * (b("td_ref_h") / tdv)
	if p.has_mutation("eficiente"):
		cons *= 0.85
	p.nutrients = maxf(0.0, p.nutrients - cons * dt)
	var w_add: float = b("desechos_base") * r * dt
	if p.mold:
		w_add += b("moho_desechos_h") * dt
	p.waste = minf(100.0, p.waste + w_add)

	var fd: int = int(floor(p.d))
	if fd > p.last_floor_d:
		out.append({"type": "doubling", "count": fd - p.last_floor_d})
		p.last_floor_d = fd
	var st: int = stage_for(p.d)
	if st != p.stage:
		p.stage = st
		out.append({"type": "stage", "stage": st})
	if str(sp["id"]) == "a_fischeri" and p.stage >= 4 and not p.glow_seen:
		p.glow_seen = true
		out.append({"type": "event", "id": "quorum"})
	if is_mature(p) and not p.has_mutation("eficiente") and p.feed_waste < 1.0 and not p.counters.has("eficiente_check"):
		p.counters["eficiente_check"] = true
		p.mutations.append("eficiente")
		out.append({"type": "mutation", "id": "eficiente"})
	_track(p, sp, dt)
	return out


func _record_history(p: PlateState) -> void:
	var hour: int = int(floor(p.t_h))
	var last: int = int(p.counters.get("hist_h", -1))
	if hour <= last:
		return
	p.counters["hist_h"] = hour
	p.history.append([snappedf(p.t_h, 0.01), snappedf(p.d, 0.001), snappedf(p.nutrients, 0.1), snappedf(p.waste, 0.1)])
	if p.history.size() > 1200:
		var compact: Array = []
		for i: int in range(0, p.history.size(), 2):
			compact.append(p.history[i])
		p.history = compact


func _track(p: PlateState, sp: Dictionary, dt: float) -> void:
	var t: float = eff_temp(p)
	var c: Dictionary = p.counters
	if t >= t_max(p, sp) - 3.0 and t < t_max(p, sp):
		c["h_tmax"] = float(c.get("h_tmax", 0.0)) + dt
	if t <= t_min(p, sp) + 3.0 and t > t_min(p, sp):
		c["h_tmin"] = float(c.get("h_tmin", 0.0)) + dt
	if p.ph <= ph_min(p, sp) + 0.5 and p.ph > ph_min(p, sp):
		c["h_phmin"] = float(c.get("h_phmin", 0.0)) + dt
	if salt_max(p, sp) > 0.0 and p.salt >= salt_max(p, sp) - 0.5:
		c["h_sal"] = float(c.get("h_sal", 0.0)) + dt
	if p.waste > 70.0 and not p.dormant:
		c["h_w70"] = float(c.get("h_w70", 0.0)) + dt


func _daily(p: PlateState, sp: Dictionary, equip: Dictionary, day: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	p.pets_today = 0
	out.append({"type": "new_day", "day": day})
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([p.rng_seed, day])
	var prob: float = b("mutacion_probabilidad_diaria")

	# Mutaciones por condiciones sostenidas.
	var rules: Array = [
		["h_tmax", "termotolerante", 3], ["h_tmin", "psicrotolerante", 3],
		["h_phmin", "acidotolerante", 3], ["h_sal", "halotolerante", 3], ["h_w70", "biopelicula", 2],
	]
	for rule: Array in rules:
		var key: String = rule[0]
		var mut: String = rule[1]
		var need: int = rule[2]
		var streak_key: String = "s_" + key
		var hours: float = float(p.counters.get(key, 0.0))
		var streak: int = int(p.counters.get(streak_key, 0))
		streak = streak + 1 if hours >= 12.0 else 0
		p.counters[streak_key] = streak
		p.counters[key] = 0.0
		if streak >= need and not p.has_mutation(mut) and rng.randf() < prob:
			p.mutations.append(mut)
			out.append({"type": "mutation", "id": mut})

	if p.in_fridge:
		return out

	# Equipo automático (una vez al día).
	if int(equip.get("bomba", 0)) >= 1:
		p.nutrients = minf(100.0, p.nutrients + b("alimentar"))
		out.append({"type": "auto", "id": "bomba"})
	if int(equip.get("dosificador", 0)) >= 1:
		p.ph = ph_opt(p, sp)
		out.append({"type": "auto", "id": "dosificador"})

	if not events_enabled:
		return out
	if rng.randf() >= b("evento_probabilidad_diaria"):
		return out
	var pool: Array[String] = []
	for id: String in event_pool:
		if id == "esporulacion" and str(sp["id"]) != "b_subtilis":
			continue
		if id == "apagon" and int(equip.get("incubadora", 1)) >= 3:
			continue
		if id == "ola_calor" and int(equip.get("incubadora", 1)) >= 2:
			continue
		pool.append(id)
	if pool.is_empty():
		return out
	var ev: String = pool[rng.randi_range(0, pool.size() - 1)]
	if ev in ["moho", "intrusas", "fago"]:
		var hood: float = float(int(equip.get("campana", 0))) * b("campana_reduccion")
		if rng.randf() < hood:
			out.append({"type": "blocked", "id": ev})
			return out
	match ev:
		"moho":
			p.mold = true
			p.mold_t = p.t_h
		"intrusas":
			p.intruders = true
		"fago":
			p.phage = true
		"apagon":
			p.blackout_h = b("apagon_horas")
		"ola_calor":
			p.heat_h = 24.0
		"desecacion":
			p.nutrients = maxf(0.0, p.nutrients + b("desecacion_nutrientes"))
		"esporulacion":
			p.spore_h = b("esporulacion_horas")
	out.append({"type": "event", "id": ev})
	return out


# ---------------------------------------------------------------- acciones

func feed(p: PlateState, sp: Dictionary, medium_id: String) -> Dictionary:
	var correct: bool = medium_id == str(sp["medio"])
	var add: float = b("alimentar") if correct else b("alimentar_equivocado")
	var before: float = p.nutrients
	p.nutrients = minf(100.0, p.nutrients + add)
	var gained: float = p.nutrients - before
	p.feed_waste += add - gained
	if not correct:
		p.wrong_medium_h = b("medio_equivocado_horas")
	return {"correct": correct, "gain": gained, "before": before}


func reseed(p: PlateState, sp: Dictionary, contaminated: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var mid: String = str(sp["medio"])
	p.medium_id = mid
	p.nutrients = 100.0
	p.waste = 0.0
	if media.has(mid):
		var m: Dictionary = media[mid]
		if m.get("ph") != null:
			p.ph = float(m["ph"])
		if m.get("sal") != null:
			p.salt = float(m["sal"])
	p.mold = false
	p.intruders = contaminated
	p.phage = false
	p.reseeds += 1
	if p.reseeds >= 10 and not p.has_mutation("rapido"):
		p.mutations.append("rapido")
		out.append({"type": "mutation", "id": "rapido"})
	return out


func oxygenate(p: PlateState) -> void:
	p.o2_h = b("oxigeno_horas")


## Devuelve true si el cambio fue brusco (penaliza el Vínculo).
func set_temp(p: PlateState, value: float) -> bool:
	var abrupt: bool = absf(value - p.temp_knob) > b("temp_brusca")
	p.temp_knob = value
	if abrupt:
		add_bond(p, b("temp_brusca_vinculo"))
	return abrupt


func add_ph(p: PlateState, delta: float) -> void:
	p.ph = clampf(snappedf(p.ph + delta, 0.01), 0.0, 14.0)


func add_salt(p: PlateState, delta: float) -> void:
	p.salt = clampf(snappedf(p.salt + delta, 0.01), 0.0, 30.0)


func pet(p: PlateState) -> bool:
	if p.pets_today >= int(bal["acariciar_max_dia"]):
		return false
	p.pets_today += 1
	add_bond(p, 1.0)
	return true


func bond_need(level: int) -> float:
	return b("vinculo_base") + b("vinculo_mult") * pow(float(level), b("vinculo_exp"))


## Suma experiencia de Vínculo. Devuelve true si subió de nivel.
func add_bond(p: PlateState, amount: float) -> bool:
	if amount < 0.0:
		p.bond_xp = maxf(0.0, p.bond_xp + amount)
		return false
	p.bond_xp += amount
	var leveled: bool = false
	var max_level: int = int(bal["vinculo_nivel_max"])
	while p.bond_level < max_level and p.bond_xp >= bond_need(p.bond_level + 1):
		p.bond_xp -= bond_need(p.bond_level + 1)
		p.bond_level += 1
		leveled = true
	return leveled


func bond_progress(p: PlateState) -> float:
	if p.bond_level >= int(bal["vinculo_nivel_max"]):
		return 1.0
	return clampf(p.bond_xp / bond_need(p.bond_level + 1), 0.0, 1.0)


func can_remove_mold(p: PlateState) -> bool:
	return p.mold and (p.t_h - p.mold_t) <= b("moho_retirar_horas")


func remove_mold(p: PlateState) -> bool:
	if not can_remove_mold(p):
		return false
	p.mold = false
	return true


func set_fridge(p: PlateState, on: bool) -> void:
	p.in_fridge = on
	p.fridge_h = 0.0


func fridge_limit_h(equip: Dictionary) -> float:
	var lvl: int = clampi(int(equip.get("refrigerador", 1)), 1, 2)
	var days: Array = bal["refrigerador_dias"]
	return float(days[lvl - 1]) * 24.0


func new_plate(sp: Dictionary, pet_name: String, rng_seed: int, start_hour: float) -> PlateState:
	var p: PlateState = PlateState.new()
	p.species_id = str(sp["id"])
	p.pet_name = pet_name
	p.rng_seed = rng_seed
	p.start_hour = start_hour
	p.medium_id = str(sp["medio"])
	var m: Dictionary = media.get(p.medium_id, {})
	p.ph = float(m["ph"]) if m.get("ph") != null else float(sp["ph"]["opt"])
	p.salt = float(m["sal"]) if m.get("sal") != null else float(sp["sal"]["min"])
	p.temp_knob = 30.0
	p.o2_h = b("oxigeno_horas")
	p.light_mode = PlateState.Light.ON if is_phototroph(sp) else PlateState.Light.OFF
	p.stage = 1
	return p
