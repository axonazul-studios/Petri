extends Node
## Estado del jugador y reloj de la simulación. La UI llama a estas funciones
## y escucha las señales de Events; nunca toca SimCore directamente.

const STEP_SECONDS: float = 600.0  ## 10 min de juego por paso
const OFFLINE_GAP_S: float = 5.0
const BANK_MAX: int = 16

var sim: SimCore
var plates: Array[PlateState] = []  ## todas las placas vivas, una por ranura
var plate: PlateState = null  ## la placa que se está viendo (una de `plates`)
var pedestal_uid: int = 0  ## placa del pedestal (0 = vacío)
var next_uid: int = 1
var extra_slots: int = 0  ## ranuras compradas (5 y 6)
var reached_stage3: bool = false
var lab_h: float = 0.0  ## horas de juego del laboratorio (para lo que es una vez al día)
var lab_day: int = 0
var counts_today: int = 0
var lab_tutorial: int = 1  ## recorrido del laboratorio: 1 a 5; 0 = terminado
var interactive: bool = true
var photos: Array = []
var cork_photo: String = ""  ## foto puesta en el corcho de la Mesa
var atlas_info: Dictionary = {}  ## lámina -> {fecha, placa}
var atlas_new: Array[String] = []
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
var _quiet: bool = false  ## mientras se simula lo que pasó con la app cerrada
var _report: Array = []


func _ready() -> void:
	sim = SimCore.new(DataDB.balance, DataDB.media)
	reset_new_game()


func reset_new_game() -> void:
	plates.clear()
	plate = null
	pedestal_uid = 0
	next_uid = 1
	extra_slots = 0
	reached_stage3 = false
	lab_h = 0.0
	lab_day = 0
	counts_today = 0
	lab_tutorial = 1
	interactive = true
	photos = []
	cork_photo = ""
	atlas_info = {}
	atlas_new.clear()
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
	if plates.is_empty() or paused_by_ui:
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
## Lo que pasó se junta en un solo resumen (Events.offline_report) en vez de muchos avisos.
func catch_up(gap_s: float) -> void:
	if plates.is_empty():
		return
	var max_s: float = float(DataDB.balance["max_offline_dias"]) * 86400.0
	var suppress: bool = gap_s > max_s
	var total: float = minf(gap_s, max_s) + pending_s
	var n: int = int(floor(total / STEP_SECONDS))
	pending_s = total - float(n) * STEP_SECONDS
	if n <= 0:
		return
	var hours: float = float(n) / 6.0
	var before: Dictionary = {}
	for p: PlateState in plates:
		before[p.uid] = [p.d, p.stage, p.dormant]
	var cr0: int = credits
	var t0: int = Time.get_ticks_msec()
	_quiet = hours >= 1.0
	_report = []
	_run_steps(n, suppress)
	var extra: Array = _report
	_report = []
	_quiet = false
	print("Simulación offline: %d pasos en %d ms" % [n * plates.size(), Time.get_ticks_msec() - t0])
	if hours < 1.0:
		return
	var items: Array = []
	for p: PlateState in _sorted_plates():
		var b: Array = before[p.uid]
		var dd: float = p.d - float(b[0])
		var alert: String = alert_for(p)
		if alert != "":
			items.append({"color": Pal.AMBER, "title": "%s %s" % [p.pet_name, alert], "sub": where_text(p), "uid": p.uid, "alert": true})
		elif dd >= 0.95:
			var times: int = int(round(dd))
			items.append({"color": Pal.GREEN, "title": tr("%s se duplicó %d veces") % [p.pet_name, times] if times != 1 else tr("%s se duplicó 1 vez") % p.pet_name,
				"sub": tr("Va en fase %s.") % phase_name(p), "uid": p.uid, "alert": false})
		else:
			items.append({"color": Pal.WATER, "title": tr("%s sigue tranquila") % p.pet_name, "sub": tr("Fase %s.") % phase_name(p), "uid": p.uid, "alert": false})
	items.append_array(extra)
	if credits > cr0:
		items.append({"color": Pal.LAVENDER, "title": tr("Ganaste %d Créditos") % (credits - cr0), "sub": tr("Por las duplicaciones y el bono del día."), "uid": 0, "alert": false})
	if suppress:
		items.append({"color": Pal.TRACK, "title": tr("Pasaron más de 14 días"), "sub": tr("Se simularon 14 y sin premios."), "uid": 0, "alert": false})
	Events.offline_report.emit({"hours": hours, "items": items})


func _run_steps(n: int, suppress_rewards: bool) -> void:
	var order: Array[PlateState] = _sorted_plates()
	var equips: Array[Dictionary] = []
	for p: PlateState in order:
		equips.append(equip_for(p))
	for i: int in n:
		lab_h += SimCore.STEP_H
		var day: int = int(floor(lab_h / 24.0))
		if day > lab_day:
			lab_day = day
			counts_today = 0
			if not suppress_rewards:
				add_credits(int(DataDB.balance["creditos_bono_diario"]))
		for k: int in order.size():
			var p: PlateState = order[k]
			for e: Dictionary in sim.step(p, DataDB.sp(p.species_id), equips[k]):
				_handle(p, e, suppress_rewards)
	_check_projects()
	dirty = true
	Events.plate_updated.emit()


## Aviso con el nombre de la placa cuando hay más de una; en silencio va al resumen.
func _say(p: PlateState, text: String, color: Color = Pal.WATER) -> void:
	if _quiet:
		_report.append({"color": color, "title": p.pet_name if p != null else tr("En el laboratorio"), "sub": text, "uid": p.uid if p != null else 0, "alert": false})
	elif p != null and plates.size() > 1 and not text.contains(p.pet_name):
		Events.toast.emit("%s: %s" % [p.pet_name, text])
	else:
		Events.toast.emit(text)


func _handle(p: PlateState, e: Dictionary, suppress: bool) -> void:
	var sp: Dictionary = DataDB.sp(p.species_id)
	match str(e["type"]):
		"doubling":
			if not suppress:
				add_credits(int(e["count"]) * int(DataDB.balance["creditos_por_duplicacion"]))
			sim.add_bond(p, float(e["count"]) * float(DataDB.balance["vinculo_xp_por_duplicacion"]))
			_check_swimmer(p)
		"stage":
			var st: int = int(e["stage"])
			Events.stage_changed.emit(st)
			var unlocks: Array = DataDB.balance["desbloqueos_etapa"]
			_say(p, tr("¡Etapa %d: %s!") % [st, DataDB.stage_name(st)] + " " + tr(str(unlocks[st - 1])) + ".", Pal.GREEN)
			if st >= 2:
				unlock_atlas("atl_curva", p)
			if st == 2:
				_activate_species_project(p)
			if st >= 3 and not reached_stage3:
				reached_stage3 = true
				_say(null, tr("Ganaste una ranura nueva en la incubadora."), Pal.LAVENDER)
		"dormant":
			_say(p, tr("%s formó su estructura de latencia (%s). No muere: cuídala y germinará.") % [p.pet_name, str(sp["latencia"]).to_lower()], Pal.AMBER)
			unlock_atlas("atl_latencia", p)
			if p.species_id == "b_subtilis":
				unlock_atlas("atl_endospora", p)
		"wake":
			_say(p, tr("%s salió de la latencia y vuelve a crecer.") % p.pet_name, Pal.GREEN)
		"wake_spore":
			_say(p, tr("Las esporas germinaron solas."), Pal.GREEN)
		"fridge_out":
			_say(p, tr("Se acabó el tiempo del refrigerador: la placa volvió a la incubadora."))
		"new_day":
			p.counters["care_today"] = 0
		"mutation":
			var mu: Dictionary = DataDB.mutations.get(str(e["id"]), {})
			_say(p, tr("Mutación: %s (%s).") % [str(mu.get("nombre", e["id"])), str(mu.get("efecto", ""))], Pal.LAVENDER)
		"auto":
			pass
		"blocked":
			_say(p, tr("La campana de flujo laminar evitó una contaminación."), Pal.GREEN)
		"event":
			var id: String = str(e["id"])
			var ev: Dictionary = DataDB.events.get(id, {})
			Events.sim_event.emit(id)
			_say(p, "%s: %s. %s" % [tr(str(ev.get("nombre", id))), tr(str(ev.get("que_pasa", ""))), tr(str(ev.get("como_se_resuelve", "")))], Pal.AMBER)
			var atl: String = str(ev.get("atlas", ""))
			if atl != "" and id != "quorum":
				unlock_atlas(atl, p)


# ---------------------------------------------------------------- placas y ranuras

func _sorted_plates() -> Array[PlateState]:
	var out: Array[PlateState] = plates.duplicate()
	out.sort_custom(func(a: PlateState, b: PlateState) -> bool: return a.slot < b.slot)
	return out


func plate_by_uid(uid: int) -> PlateState:
	for p: PlateState in plates:
		if p.uid == uid:
			return p
	return null


func plate_in_slot(slot: int) -> PlateState:
	for p: PlateState in plates:
		if p.slot == slot:
			return p
	return null


func pedestal() -> PlateState:
	return plate_by_uid(pedestal_uid)


## Cambia la placa que muestran Placa, Microscopio, Medio y Bitácora.
func observe(p: PlateState) -> void:
	if p == null or not plates.has(p) or p == plate:
		return
	plate = p
	dirty = true
	Events.plate_updated.emit()


func put_on_pedestal(p: PlateState) -> void:
	if p == null or not plates.has(p):
		return
	pedestal_uid = p.uid
	plate = p
	dirty = true
	SaveManager.request_save()
	Events.plate_updated.emit()


func slot_count() -> int:
	var n: int = int(DataDB.balance.get("ranuras_inicio", 2))
	if reached_stage3:
		n += 1
	if not bank.is_empty():
		n += 1
	return mini(n + extra_slots, int(DataDB.balance.get("ranuras_total", 6)))


func free_slot() -> int:
	for i: int in slot_count():
		if plate_in_slot(i) == null:
			return i
	return -1


## Qué falta para la próxima ranura: {texto, costo, listo}. `order` = 0 es la siguiente que se puede ganar.
func locked_slot_info(order: int) -> Dictionary:
	var pending: Array = []
	if not reached_stage3:
		pending.append({"texto": tr("Lleva tu primera placa a la etapa 3"), "costo": 0, "listo": false})
	if bank.is_empty():
		pending.append({"texto": tr("Guarda tu primera cepa a −80 °C"), "costo": 0, "listo": false})
	var buys: Array = DataDB.balance.get("ranuras_compra", [])
	for i: int in range(extra_slots, buys.size()):
		var b: Dictionary = buys[i]
		var have: int = bank_species().size() if b.has("especies") else bank.size()
		var need: int = int(b.get("especies", b.get("cepas", 0)))
		var what: String = tr("%d especies en el banco (%d)") % [need, have] if b.has("especies") else tr("%d cepas en el banco (%d)") % [need, have]
		pending.append({"texto": what, "costo": int(b["creditos"]), "listo": have >= need and i == extra_slots})
	return pending[order] if order < pending.size() else {}


func bank_species() -> Array:
	var out: Array = []
	for e: Dictionary in bank:
		if not out.has(str(e["especie"])):
			out.append(str(e["especie"]))
	return out


func buy_slot() -> bool:
	var buys: Array = DataDB.balance.get("ranuras_compra", [])
	if extra_slots >= buys.size():
		return false
	var cost: int = int((buys[extra_slots] as Dictionary)["creditos"])
	if credits < cost:
		Events.toast.emit(tr("Te faltan %d Créditos.") % (cost - credits))
		return false
	credits -= cost
	extra_slots += 1
	Events.credits_changed.emit(credits)
	Events.toast.emit(tr("Abriste una ranura nueva en la incubadora."))
	_after_action()
	return true


## Equipo que le toca a esta placa: los aparatos automáticos atienden 2, 4 o 6 placas según su nivel.
func equip_for(p: PlateState) -> Dictionary:
	var out: Dictionary = equipment.duplicate()
	var idx: int = _sorted_plates().find(p)
	var caps: Array = DataDB.balance.get("auto_placas_por_nivel", [2, 4, 6])
	for id: String in ["agitador", "bomba", "dosificador", "lampara"]:
		var lvl: int = int(out.get(id, 0))
		if lvl > 0 and idx >= int(caps[clampi(lvl, 1, caps.size()) - 1]):
			out[id] = 0
	return out


## Lo que una placa necesita con urgencia, en palabras ("" si está bien).
func alert_for(p: PlateState) -> String:
	if p.in_fridge:
		return ""
	if p.dormant:
		return tr("se durmió: puedes revivirla")
	if p.mold:
		return tr("tiene moho en el borde")
	if p.intruders:
		return tr("tiene colonias intrusas")
	if p.phage:
		return tr("tiene bacteriófagos")
	if p.nutrients < 25.0:
		return tr("tiene hambre")
	if p.waste > 60.0:
		return tr("necesita medio limpio")
	if p.stress_h > 0.0:
		return tr("está incómoda")
	return ""


func where_text(p: PlateState) -> String:
	return tr("en el pedestal") if p.uid == pedestal_uid else tr("en la incubadora")


func phase_name(p: PlateState) -> String:
	if p.dormant:
		return tr("de latencia")
	if p.d < 3.0:
		return tr("de adaptación")
	if p.d < 18.0:
		return tr("exponencial")
	return tr("estacionaria")


## Comodidad del medio. Cada factor va de 0 a 1 y vale 1 dentro de su zona verde.
func comfort_factors(p: PlateState) -> Dictionary:
	var sp: Dictionary = DataDB.sp(p.species_id)
	var zone: float = float(DataDB.balance.get("comodidad_zona", 0.9))
	var out: Dictionary = {
		"calor": minf(1.0, sim.f_temp(p, sp) / zone),
		"acidez": minf(1.0, sim.f_ph(p, sp) / zone),
		"sal": sim.f_salt(p, sp),
		"aire": sim.f_o2(p, sp),
		"comida": minf(1.0, Cardinal.monod(p.nutrients, sim.b("ks_nutrientes")) / Cardinal.monod(float(DataDB.balance.get("comodidad_comida", 40.0)), sim.b("ks_nutrientes"))),
	}
	if sim.is_phototroph(sp):
		out["luz"] = minf(1.0, sim.f_light(p, sp) / 0.95)
	return out


func comfort(p: PlateState) -> float:
	var v: float = 1.0
	for f: Variant in comfort_factors(p).values():
		v *= float(f)
	return v


## Una vez al día por placa: el medio al 100 % suma Vínculo. Devuelve true si se ganó ahora.
func check_comfort(p: PlateState) -> bool:
	if p == null or p.in_fridge or p.dormant or p.comfort_day == p.day_index() or comfort(p) < 0.995:
		return false
	p.comfort_day = p.day_index()
	sim.add_bond(p, float(DataDB.balance.get("vinculo_xp_medio", 5)))
	_check_swimmer(p)
	dirty = true
	return true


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
	if plate == null:
		return
	var n: int = int(plate.counters.get("care_today", 0))
	if n >= 10:
		return
	plate.counters["care_today"] = n + 1
	add_credits(int(DataDB.balance["creditos_por_cuidado"]))
	if sim.add_bond(plate, float(DataDB.balance["vinculo_xp_cuidado"])):
		Events.toast.emit(tr("Vínculo nivel %d.") % plate.bond_level)
	_check_swimmer(plate)


func _after_action() -> void:
	_check_projects()
	dirty = true
	Events.plate_updated.emit()
	SaveManager.request_save()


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
		_handle(plate, e, false)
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


## Deja reposar el medio: baja el oxígeno disuelto (botón − de Aire).
func rest_medium() -> void:
	if plate == null:
		return
	plate.o2_h = maxf(0.0, plate.o2_h - float(DataDB.balance["oxigeno_horas"]) * 0.5)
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
	_check_swimmer(plate)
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
	return plate != null and sim.is_mature(plate) and bank.size() < BANK_MAX


func cryopreserve() -> void:
	if not can_cryo():
		if bank.size() >= BANK_MAX:
			Events.toast.emit(tr("El cajón de −80 °C está lleno (%d tubos).") % BANK_MAX)
		return
	var first: bool = bank.is_empty()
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
	if first:
		Events.toast.emit(tr("Ganaste una ranura nueva en la incubadora."))
	_remove_plate(plate)
	_check_projects()
	dirty = true
	SaveManager.save_game()
	Events.plate_updated.emit()


func _remove_plate(p: PlateState) -> void:
	plates.erase(p)
	if pedestal_uid == p.uid:
		pedestal_uid = 0
	if plate == p:
		plate = pedestal()
		if plate == null and not plates.is_empty():
			plate = _sorted_plates()[0]


## Descongela una cepa del banco en una ranura libre. La copia sigue congelada.
func thaw(index: int) -> bool:
	if index < 0 or index >= bank.size():
		return false
	if free_slot() < 0:
		Events.toast.emit(tr("No hay ranuras libres en la incubadora."))
		return false
	var e: Dictionary = bank[index]
	start_plate(str(e["especie"]), str(e["nombre"]))
	plate.mutations.assign(e.get("mutaciones", []))
	Events.toast.emit(tr("%s despertó en la ranura %d. Una copia sigue congelada.") % [plate.pet_name, plate.slot + 1])
	_after_action()
	return true


func start_plate(species_id: String, pet_name: String) -> void:
	var slot: int = free_slot()
	if slot < 0:
		Events.toast.emit(tr("No hay ranuras libres en la incubadora."))
		return
	var was_empty: bool = plates.is_empty()
	var sp: Dictionary = DataDB.sp(species_id)
	var hour: float = float(Time.get_datetime_dict_from_system()["hour"])
	plate = sim.new_plate(sp, pet_name, randi() % 1000000 + 1, hour)
	plate.created_unix = Time.get_unix_time_from_system()
	plate.uid = next_uid
	plate.slot = slot
	next_uid += 1
	plates.append(plate)
	if pedestal() == null:
		pedestal_uid = plate.uid
	if was_empty:
		pending_s = 0.0
	last_seen_unix = Time.get_unix_time_from_system()
	if not unlocked_media.has(str(sp["medio"])):
		unlocked_media.append(str(sp["medio"]))
	_activate_species_project(plate)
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


func unlock_atlas(id: String, from: PlateState = null, zoom: int = 0) -> void:
	if atlas.has(id) or not DataDB.atlas.has(id):
		return
	var p: PlateState = from if from != null else plate
	atlas.append(id)
	atlas_new.append(id)
	atlas_info[id] = {"fecha": Time.get_date_string_from_system(), "placa": p.pet_name if p != null else "", "aumento": zoom}
	Events.atlas_unlocked.emit(id)
	if _quiet:
		_say(null, tr("Nueva lámina en el Atlas: %s.") % str(DataDB.atlas[id]["titulo"]), Pal.LAVENDER)
	else:
		Events.atlas_moment.emit(id)
	dirty = true


func _check_swimmer(p: PlateState) -> void:
	if p == null:
		return
	if p.bond_level >= int(DataDB.balance["vinculo_nivel_max"]) and bool(DataDB.sp(p.species_id).get("movil", false)) and not p.has_mutation("nadadora"):
		p.mutations.append("nadadora")
		_say(p, tr("Mutación: Nadadora (quimiotaxis más rápida)."), Pal.LAVENDER)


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


func _activate_species_project(p_plate: PlateState) -> void:
	if p_plate == null:
		return
	for id: String in DataDB.project_order:
		if projects_active.size() >= 2:
			return
		var p: Dictionary = DataDB.projects[id]
		if project_available(id) and str(p.get("especie", "")) == p_plate.species_id:
			projects_active.append(id)
			_say(null, tr("Proyecto nuevo: %s.") % str(p["nombre"]), Pal.LAVENDER)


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
				for pl: PlateState in plates:
					if pl.species_id == str(p["especie"]) and pl.stage >= int(p["etapa"]):
						if not p.has("ph") or absf(pl.ph - float(p["ph"])) <= 0.25:
							done = true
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
	_say(null, tr("¡Proyecto completado: %s! Premio: %s.") % [str(p["nombre"]), str(p["recompensa"])], Pal.LAVENDER)
	dirty = true


# ---------------------------------------------------------------- microscopio

## Premio por contar bien: compara lo tocado con lo que de verdad había en el cuadro.
func report_count(tapped: int, real: int) -> int:
	if real <= 0 or counts_today >= int(DataDB.balance.get("conteos_por_dia", 3)):
		return 0
	var err: float = absf(float(tapped - real)) / float(real)
	var prize: int = 0
	if err <= 0.10:
		prize = int(DataDB.balance.get("conteo_premio", [5, 3])[0])
	elif err <= 0.25:
		prize = int(DataDB.balance.get("conteo_premio", [5, 3])[1])
	counts_today += 1
	if prize > 0:
		credits += prize
		Events.credits_changed.emit(credits)
	_after_action()
	return prize


# ---------------------------------------------------------------- guardado

func to_dict() -> Dictionary:
	var list: Array = []
	for p: PlateState in plates:
		list.append(p.to_dict())
	return {
		"plates": list,
		"observed_uid": plate.uid if plate != null else 0,
		"pedestal_uid": pedestal_uid,
		"next_uid": next_uid,
		"extra_slots": extra_slots,
		"reached_stage3": reached_stage3,
		"lab_h": lab_h,
		"lab_day": lab_day,
		"counts_today": counts_today,
		"lab_tutorial": lab_tutorial,
		"interactive": interactive,
		"photos": photos,
		"cork_photo": cork_photo,
		"atlas_info": atlas_info,
		"atlas_new": atlas_new,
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
	for pd: Variant in d.get("plates", []):
		var p: PlateState = PlateState.new()
		p.from_dict(pd as Dictionary)
		plates.append(p)
	next_uid = int(d.get("next_uid", plates.size() + 1))
	pedestal_uid = int(d.get("pedestal_uid", 0))
	plate = plate_by_uid(int(d.get("observed_uid", 0)))
	if plate == null and not plates.is_empty():
		plate = pedestal() if pedestal() != null else plates[0]
	extra_slots = int(d.get("extra_slots", 0))
	reached_stage3 = bool(d.get("reached_stage3", false))
	lab_h = float(d.get("lab_h", 0.0))
	lab_day = int(d.get("lab_day", 0))
	counts_today = int(d.get("counts_today", 0))
	lab_tutorial = int(d.get("lab_tutorial", 1))
	interactive = bool(d.get("interactive", true))
	photos = (d.get("photos", []) as Array).duplicate(true)
	cork_photo = str(d.get("cork_photo", ""))
	atlas_info = (d.get("atlas_info", {}) as Dictionary).duplicate(true)
	atlas_new.assign(d.get("atlas_new", []))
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
