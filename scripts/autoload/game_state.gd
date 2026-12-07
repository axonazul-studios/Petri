extends Node
## Estado del jugador y reloj de la simulación. La UI llama a estas funciones
## y escucha las señales de Events; nunca toca SimCore directamente.

const STEP_SECONDS: float = 600.0  ## 10 min de juego por paso
const OFFLINE_GAP_S: float = 5.0

var sim: SimCore
var plate: PlateState = null
var credits: int = 0
var bank: Array = []
var unlocked_species: Array[String] = []
var unlocked_media: Array[String] = []
var equipment: Dictionary = {}
var atlas: Array[String] = []
var projects_active: Array[String] = []
var projects_done: Array[String] = []
var titles: Array[String] = []
var tutorial_step: int = 0
var speed: float = 1.0
var show_labels: bool = true
var last_seen_unix: float = 0.0
var pending_s: float = 0.0
var generations: int = 0
var phototaxis_s: float = 0.0
var dirty: bool = false
var paused_by_ui: bool = false


func _ready() -> void:
	sim = SimCore.new(DataDB.balance, DataDB.media)
	reset_new_game()


func reset_new_game() -> void:
	plate = null
	credits = 0
	bank = []
	unlocked_species.assign(DataDB.balance.get("especies_iniciales", ["b_subtilis", "s_cerevisiae", "c_reinhardtii"]))
	unlocked_media.assign(["lb", "ypd", "tap"])
	equipment = {}
	for id: String in DataDB.equipment_order:
		equipment[id] = int(DataDB.equipment[id]["nivel_inicial"])
	atlas.clear()
	projects_active.clear()
	projects_done.clear()
	titles.clear()
	tutorial_step = 0
	speed = 1.0
	show_labels = true
	last_seen_unix = Time.get_unix_time_from_system()
	pending_s = 0.0
	generations = 0
	phototaxis_s = 0.0


# ---------------------------------------------------------------- reloj

func _process(delta: float) -> void:
	var now: float = Time.get_unix_time_from_system()
	if last_seen_unix <= 0.0:
		last_seen_unix = now
	var gap: float = now - last_seen_unix
	last_seen_unix = now
	if plate == null or paused_by_ui:
		return
	if gap < 0.0:
		# El reloj retrocedió: no se simula ni se premia.
		return
	if gap > OFFLINE_GAP_S:
		catch_up(gap)
		return
	pending_s += delta * speed
	if pending_s >= STEP_SECONDS:
		var n: int = int(floor(pending_s / STEP_SECONDS))
		pending_s -= float(n) * STEP_SECONDS
		_run_steps(n, false)


## Simula el tiempo que la app estuvo cerrada (máx. 14 días, sin premios si se excede).
func catch_up(gap_s: float) -> void:
	if plate == null:
		return
	var max_s: float = float(DataDB.balance["max_offline_dias"]) * 86400.0
	var suppress: bool = gap_s > max_s
	var total: float = minf(gap_s, max_s) + pending_s
	var n: int = int(floor(total / STEP_SECONDS))
	pending_s = total - float(n) * STEP_SECONDS
	if n <= 0:
		return
	var d0: float = plate.d
	var lat0: int = plate.latencies
	var t0: int = Time.get_ticks_msec()
	_run_steps(n, suppress)
	var hours: float = float(n) / 6.0
	if hours >= 1.0:
		var msg: String = tr("Mientras no estabas (%s): +%s duplicaciones.") % [_fmt_hours(hours), _fmt(plate.d - d0, 1)]
		if plate.latencies > lat0:
			msg += " " + tr("Entró en latencia, pero no murió.")
		if suppress:
			msg += " " + tr("(Más de 14 días: se simularon 14 y sin premios.)")
		Events.toast.emit(msg)
	print("Simulación offline: %d pasos en %d ms" % [n, Time.get_ticks_msec() - t0])


func _run_steps(n: int, suppress_rewards: bool) -> void:
	var sp: Dictionary = species()
	for i: int in n:
		var evs: Array[Dictionary] = sim.step(plate, sp, equipment)
		for e: Dictionary in evs:
			_handle(e, suppress_rewards)
	_check_projects()
	dirty = true
	Events.plate_updated.emit()


func _handle(e: Dictionary, suppress: bool) -> void:
	var sp: Dictionary = species()
	match str(e["type"]):
		"doubling":
			if not suppress:
				add_credits(int(e["count"]) * int(DataDB.balance["creditos_por_duplicacion"]))
			sim.add_bond(plate, float(e["count"]) * float(DataDB.balance["vinculo_xp_por_duplicacion"]))
			_check_swimmer()
		"stage":
			var st: int = int(e["stage"])
			Events.stage_changed.emit(st)
			var unlocks: Array = DataDB.balance["desbloqueos_etapa"]
			Events.toast.emit(tr("¡Etapa %d: %s!") % [st, DataDB.stage_name(st)] + " " + tr(str(unlocks[st - 1])) + ".")
			if st >= 2:
				unlock_atlas("atl_curva")
			if st == 2:
				_activate_species_project()
		"dormant":
			Events.toast.emit(tr("%s formó su estructura de latencia (%s). No muere: cuídala y germinará.") % [plate.pet_name, str(sp["latencia"]).to_lower()])
			unlock_atlas("atl_latencia")
			if plate.species_id == "b_subtilis":
				unlock_atlas("atl_endospora")
		"wake":
			Events.toast.emit(tr("%s salió de la latencia y vuelve a crecer.") % plate.pet_name)
		"wake_spore":
			Events.toast.emit(tr("Las esporas germinaron solas."))
		"fridge_out":
			Events.toast.emit(tr("Se acabó el tiempo del refrigerador: la placa volvió a la incubadora."))
		"new_day":
			plate.counters["care_today"] = 0
			if not suppress:
				add_credits(int(DataDB.balance["creditos_bono_diario"]))
		"mutation":
			var mu: Dictionary = DataDB.mutations.get(str(e["id"]), {})
			Events.toast.emit(tr("Mutación: %s (%s).") % [str(mu.get("nombre", e["id"])), str(mu.get("efecto", ""))])
		"auto":
			pass
		"blocked":
			Events.toast.emit(tr("La campana de flujo laminar evitó una contaminación."))
		"event":
			var id: String = str(e["id"])
			var ev: Dictionary = DataDB.events.get(id, {})
			Events.sim_event.emit(id)
			Events.toast.emit("%s: %s. %s" % [tr(str(ev.get("nombre", id))), tr(str(ev.get("que_pasa", ""))), tr(str(ev.get("como_se_resuelve", "")))])
			var atl: String = str(ev.get("atlas", ""))
			if atl != "" and id != "quorum":
				unlock_atlas(atl)


# ---------------------------------------------------------------- consultas

func species() -> Dictionary:
	if plate == null:
		return {}
	return DataDB.sp(plate.species_id)


func meters() -> Dictionary:
	if plate == null:
		return {}
	var sp: Dictionary = species()
	return {
		"nutrientes": plate.nutrients,
		"ambiente": sim.ambient(plate, sp) * 100.0,
		"limpieza": 100.0 - plate.waste,
		"vinculo": plate.bond_level,
		"vinculo_prog": sim.bond_progress(plate),
	}


func credit_mult() -> float:
	return 1.0 + float(DataDB.balance["banco_bono"]) * float(bank.size())


func add_credits(amount: int) -> void:
	credits += int(round(float(amount) * credit_mult()))
	Events.credits_changed.emit(credits)
	dirty = true


func is_photo() -> bool:
	return plate != null and sim.is_phototroph(species())


# ---------------------------------------------------------------- acciones

func _care_reward() -> void:
	var n: int = int(plate.counters.get("care_today", 0))
	if n >= 10:
		return
	plate.counters["care_today"] = n + 1
	add_credits(int(DataDB.balance["creditos_por_cuidado"]))
	if sim.add_bond(plate, float(DataDB.balance["vinculo_xp_cuidado"])):
		Events.toast.emit(tr("Vínculo nivel %d.") % plate.bond_level)
	_check_swimmer()


func _after_action() -> void:
	_check_projects()
	dirty = true
	Events.plate_updated.emit()
	SaveManager.save_game()


func feed(medium_id: String) -> void:
	if plate == null:
		return
	var res: Dictionary = sim.feed(plate, species(), medium_id)
	unlock_atlas("atl_monod")
	if bool(res["correct"]):
		if float(res["before"]) <= 70.0:
			_care_reward()
		Events.pet_feedback.emit("feed")
		Events.toast.emit(tr("Nutrientes +%d.") % int(round(float(res["gain"]))))
	else:
		Events.toast.emit(tr("Medio equivocado: %s necesita %s. Solo +10 y el ambiente baja un poco.") % [plate.pet_name, DataDB.medium_name(str(species()["medio"]))])
	if tutorial_step == 1:
		set_tutorial(2)
	_after_action()


func reseed(contaminated: bool) -> void:
	if plate == null:
		return
	var evs: Array[Dictionary] = sim.reseed(plate, species(), contaminated)
	for e: Dictionary in evs:
		_handle(e, false)
	unlock_atlas("atl_asepsia")
	_care_reward()
	if contaminated:
		Events.toast.emit(tr("Resiembra con contaminación: aparecieron colonias intrusas. Resiembra desde la zona limpia."))
	else:
		Events.toast.emit(tr("Resiembra limpia: medio nuevo y limpieza al 100 %."))
	_after_action()


func oxygenate() -> void:
	if plate == null:
		return
	var helped: bool = plate.o2_h < 2.0 and str(species()["oxigeno"]) != "aerotolerante"
	sim.oxygenate(plate)
	unlock_atlas("atl_oxigeno")
	if helped:
		_care_reward()
	var msg: String = tr("Oxígeno al 100 % por 8 h.")
	if str(species()["oxigeno"]) == "aerotolerante":
		msg = tr("Esta especie no usa oxígeno: agitar no la ayuda.")
	Events.toast.emit(msg)
	_after_action()


func set_temp(value: float) -> void:
	if plate == null:
		return
	var sp: Dictionary = species()
	var before: float = absf(plate.temp_knob - sim.t_opt(plate, sp))
	if sim.set_temp(plate, value):
		Events.toast.emit(tr("Cambio brusco de más de 10 °C: el Vínculo bajó."))
	elif absf(value - sim.t_opt(plate, sp)) < before - 0.5:
		_care_reward()
	_after_action()


func add_ph(delta: float) -> void:
	if plate == null:
		return
	var sp: Dictionary = species()
	var before: float = absf(plate.ph - sim.ph_opt(plate, sp))
	sim.add_ph(plate, delta)
	if absf(plate.ph - sim.ph_opt(plate, sp)) < before - 0.01:
		_care_reward()
	_after_action()


func add_salt(delta: float) -> void:
	if plate == null:
		return
	sim.add_salt(plate, delta)
	_after_action()


func set_light(mode: int) -> void:
	if plate == null:
		return
	plate.light_mode = mode
	_after_action()


func pet() -> bool:
	if plate == null:
		return false
	var ok: bool = sim.pet(plate)
	_check_swimmer()
	_after_action()
	return ok


func toggle_fridge() -> void:
	if plate == null:
		return
	sim.set_fridge(plate, not plate.in_fridge)
	if plate.in_fridge:
		Events.toast.emit(tr("En el refrigerador a 4 °C: pausa total hasta %d días.") % int(sim.fridge_limit_h(equipment) / 24.0))
	else:
		Events.toast.emit(tr("De vuelta en la incubadora."))
	_after_action()


func remove_mold() -> void:
	if plate == null:
		return
	if sim.remove_mold(plate):
		Events.toast.emit(tr("Retiraste el moho con el asa a tiempo."))
		_care_reward()
	else:
		Events.toast.emit(tr("Ya pasaron más de 2 h: resiembra para quitar el moho."))
	_after_action()


func tutorial_division() -> void:
	if plate == null:
		return
	var target: float = maxf(plate.d, 1.0)
	plate.d = target
	plate.last_floor_d = int(floor(target))
	add_credits(int(DataDB.balance["creditos_por_duplicacion"]))
	Events.toast.emit(tr("¡Primera división! Una célula se volvió dos. (Acelerada solo en el tutorial.)"))
	_after_action()


func can_cryo() -> bool:
	return plate != null and sim.is_mature(plate)


func cryopreserve() -> void:
	if not can_cryo():
		return
	var entry: Dictionary = {
		"nombre": plate.pet_name,
		"especie": plate.species_id,
		"mutaciones": plate.mutations.duplicate(),
		"dias": snappedf(plate.t_h / 24.0, 0.1),
		"latencias": plate.latencies,
		"vinculo": plate.bond_level,
		"fecha": Time.get_date_string_from_system(),
	}
	bank.append(entry)
	generations += 1
	unlock_atlas("atl_criopreservacion")
	Events.toast.emit(tr("%s quedó criopreservada a -80 °C en tu banco de cepas. +2 %% de Créditos.") % plate.pet_name)
	plate = null
	_check_projects()
	dirty = true
	SaveManager.save_game()
	Events.plate_updated.emit()


func start_plate(species_id: String, pet_name: String) -> void:
	var sp: Dictionary = DataDB.sp(species_id)
	var hour: float = float(Time.get_datetime_dict_from_system()["hour"])
	plate = sim.new_plate(sp, pet_name, randi() % 1000000 + 1, hour)
	plate.created_unix = Time.get_unix_time_from_system()
	pending_s = 0.0
	last_seen_unix = Time.get_unix_time_from_system()
	if not unlocked_media.has(str(sp["medio"])):
		unlocked_media.append(str(sp["medio"]))
	_activate_species_project()
	if tutorial_step == 0:
		set_tutorial(1)
	dirty = true
	SaveManager.save_game()
	Events.plate_created.emit()
	Events.plate_updated.emit()


func set_tutorial(step: int) -> void:
	tutorial_step = step
	Events.tutorial_changed.emit(step)
	dirty = true


func buy_equipment(id: String) -> bool:
	var q: Dictionary = DataDB.equipment[id]
	var lvl: int = int(equipment.get(id, 0))
	if lvl >= int(q["niveles"]):
		return false
	var cost: int = DataDB.equipment_cost(lvl + 1)
	if credits < cost:
		Events.toast.emit(tr("Te faltan %d Créditos.") % (cost - credits))
		return false
	credits -= cost
	equipment[id] = lvl + 1
	Events.credits_changed.emit(credits)
	Events.toast.emit(tr("%s nivel %d.") % [str(q["nombre"]), lvl + 1])
	dirty = true
	SaveManager.save_game()
	Events.plate_updated.emit()
	return true


func unlock_atlas(id: String) -> void:
	if atlas.has(id) or not DataDB.atlas.has(id):
		return
	atlas.append(id)
	Events.atlas_unlocked.emit(id)
	Events.toast.emit(tr("Nueva lámina en la Bitácora: %s.") % str(DataDB.atlas[id]["titulo"]))
	dirty = true


func _check_swimmer() -> void:
	if plate == null:
		return
	if plate.bond_level >= int(DataDB.balance["vinculo_nivel_max"]) and bool(species().get("movil", false)) and not plate.has_mutation("nadadora"):
		plate.mutations.append("nadadora")
		Events.toast.emit(tr("Mutación: Nadadora (quimiotaxis más rápida)."))


# ---------------------------------------------------------------- proyectos

func project_available(id: String) -> bool:
	var p: Dictionary = DataDB.projects[id]
	return bool(p.get("en_juego", false)) and not projects_done.has(id) and not projects_active.has(id)


func activate_project(id: String) -> bool:
	if projects_active.size() >= int(DataDB.balance.get("proyectos_activos", 2)) or not project_available(id):
		return false
	projects_active.append(id)
	dirty = true
	_check_projects()
	Events.plate_updated.emit()
	return true


func _activate_species_project() -> void:
	if plate == null:
		return
	for id: String in DataDB.project_order:
		if projects_active.size() >= 2:
			return
		var p: Dictionary = DataDB.projects[id]
		if project_available(id) and str(p.get("especie", "")) == plate.species_id:
			projects_active.append(id)
			Events.toast.emit(tr("Proyecto nuevo: %s.") % str(p["nombre"]))


func report_phototaxis(seconds: float) -> void:
	if not projects_active.has("fototaxis"):
		return
	phototaxis_s = maxf(phototaxis_s, seconds)
	_check_projects()


func _check_projects() -> void:
	for id: String in projects_active.duplicate():
		var p: Dictionary = DataDB.projects[id]
		var done: bool = false
		match str(p["tipo"]):
			"etapa":
				if plate != null and plate.species_id == str(p["especie"]) and plate.stage >= int(p["etapa"]):
					done = true
					if p.has("ph") and absf(plate.ph - float(p["ph"])) > 0.25:
						done = false
			"fototaxis":
				done = phototaxis_s >= float(p.get("segundos", 10))
			"banco":
				done = bank.size() >= int(p["cantidad"])
		if done:
			_complete_project(id)


func _complete_project(id: String) -> void:
	var p: Dictionary = DataDB.projects[id]
	projects_active.erase(id)
	projects_done.append(id)
	var prize: Dictionary = p.get("premio", {})
	if prize.has("creditos"):
		add_credits(int(prize["creditos"]))
	if prize.has("especie") and not unlocked_species.has(str(prize["especie"])):
		unlocked_species.append(str(prize["especie"]))
	if prize.has("medio") and not unlocked_media.has(str(prize["medio"])):
		unlocked_media.append(str(prize["medio"]))
	if prize.has("equipo"):
		var qid: String = str(prize["equipo"])
		equipment[qid] = maxi(int(equipment.get(qid, 0)), int(prize["nivel"]))
	if prize.has("titulo"):
		titles.append(str(prize["titulo"]))
	if id == "fototaxis":
		unlock_atlas("atl_fototaxis")
	Events.project_completed.emit(id)
	Events.toast.emit(tr("¡Proyecto completado: %s! Premio: %s.") % [str(p["nombre"]), str(p["recompensa"])])
	dirty = true


# ---------------------------------------------------------------- guardado

func to_dict() -> Dictionary:
	return {
		"plate": plate.to_dict() if plate != null else null,
		"credits": credits,
		"bank": bank,
		"unlocked_species": unlocked_species,
		"unlocked_media": unlocked_media,
		"equipment": equipment,
		"atlas": atlas,
		"projects_active": projects_active,
		"projects_done": projects_done,
		"titles": titles,
		"tutorial_step": tutorial_step,
		"speed": speed,
		"show_labels": show_labels,
		"last_seen_unix": last_seen_unix,
		"pending_s": pending_s,
		"generations": generations,
		"phototaxis_s": phototaxis_s,
	}


func from_dict(d: Dictionary) -> void:
	reset_new_game()
	if d.get("plate") is Dictionary:
		plate = PlateState.new()
		plate.from_dict(d["plate"])
	credits = int(d.get("credits", 0))
	bank = (d.get("bank", []) as Array).duplicate(true)
	unlocked_species.assign(d.get("unlocked_species", unlocked_species))
	unlocked_media.assign(d.get("unlocked_media", unlocked_media))
	var eq: Dictionary = d.get("equipment", {})
	for k: String in eq.keys():
		equipment[k] = int(eq[k])
	atlas.assign(d.get("atlas", []))
	projects_active.assign(d.get("projects_active", []))
	projects_done.assign(d.get("projects_done", []))
	titles.assign(d.get("titles", []))
	tutorial_step = int(d.get("tutorial_step", 0))
	speed = float(d.get("speed", 1.0))
	show_labels = bool(d.get("show_labels", true))
	last_seen_unix = float(d.get("last_seen_unix", Time.get_unix_time_from_system()))
	pending_s = float(d.get("pending_s", 0.0))
	generations = int(d.get("generations", 0))
	phototaxis_s = float(d.get("phototaxis_s", 0.0))


# ---------------------------------------------------------------- formato

static func _fmt(v: float, decimals: int) -> String:
	return String.num(v, decimals).replace(".", ",")


static func _fmt_hours(h: float) -> String:
	if h >= 48.0:
		return "%s días" % _fmt(h / 24.0, 1)
	return "%s h" % _fmt(h, 1)
