extends SceneTree
## Prueba de SimCore contra 'simulacion_referencia' del GDD (±0,3 días).
## Ejecutar:  godot --headless --path . -s res://tests/test_sim.gd
## Sale con código 0 si todo pasa y 1 si algo falla.

const TOL: float = 0.3


func _load(path: String) -> Variant:
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	return JSON.parse_string(f.get_as_text())


func _initialize() -> void:
	var bal: Dictionary = _load("res://data/balance.json")
	var media_list: Array = _load("res://data/media.json")
	var species_list: Array = _load("res://data/species.json")
	var ref: Dictionary = _load("res://data/reference.json")
	var media: Dictionary = {}
	for m: Dictionary in media_list:
		media[m["id"]] = m
	var species: Dictionary = {}
	for s: Dictionary in species_list:
		species[s["id"]] = s

	var sim: SimCore = SimCore.new(bal, media)
	sim.events_enabled = false
	var failures: int = 0

	# Cardinal: valores de control.
	failures += _check("cardinal opt = 1", Cardinal.f(37.0, 11.0, 37.0, 52.0), 1.0, 0.0001)
	failures += _check("cardinal fuera = 0", Cardinal.f(60.0, 11.0, 37.0, 52.0), 0.0, 0.0001)
	failures += _check("td_juego B. subtilis", SimCore.td_from_real(30.0), 6.09, 0.01)

	var patterns: Dictionary = {
		"3 visitas al día": [0.0, 6.0, 12.0],
		"2 visitas al día": [0.0, 12.0],
		"1 visita al día": [0.0],
	}
	var started: int = Time.get_ticks_msec()
	for row: Dictionary in ref["b_subtilis"]:
		var patron: String = row["patron"]
		if not patterns.has(patron):
			continue
		var visits: Array = patterns[patron]
		var res: Dictionary = _run(sim, species["b_subtilis"], visits)
		var exp: Dictionary = row["dias_por_etapa"]
		for k: String in exp.keys():
			var got: float = float(res["days"].get(int(k), 999.0))
			failures += _check("%s etapa %s" % [patron, k], got, float(exp[k]), TOL)
		print("  latencias: %d (referencia %d)" % [res["latencies"], int(row["latencias"])])
	var elapsed: int = Time.get_ticks_msec() - started

	# Rendimiento: 14 días offline (2016 pasos) en < 200 ms.
	var t0: int = Time.get_ticks_msec()
	var p: PlateState = sim.new_plate(species["b_subtilis"], "x", 7, 9.0)
	for i: int in 2016:
		sim.step(p, species["b_subtilis"], {})
	var offline_ms: int = Time.get_ticks_msec() - t0
	print("  14 días offline: %d ms (3 patrones: %d ms)" % [offline_ms, elapsed])
	if offline_ms > 200:
		print("FALLA rendimiento offline")
		failures += 1

	# Guardado: ida y vuelta.
	var p2: PlateState = PlateState.new()
	p2.from_dict(JSON.parse_string(JSON.stringify(p.to_dict())))
	failures += _check("guardado d", p2.d, p.d, 0.001)

	print("RESULTADO: %s (%d fallas)" % ["OK" if failures == 0 else "FALLA", failures])
	quit(0 if failures == 0 else 1)


func _run(sim: SimCore, sp: Dictionary, visit_hours: Array) -> Dictionary:
	var p: PlateState = sim.new_plate(sp, "ref", 1, 0.0)
	p.temp_knob = float(sp["temperatura"]["opt"])
	p.ph = float(sp["ph"]["opt"])
	var th: Array = sim.bal["etapas"]
	var days: Dictionary = {}
	var steps_per_day: int = 144
	for i: int in steps_per_day * 40:
		var hod: float = fmod(float(i) / 6.0, 24.0)
		for v: Variant in visit_hours:
			if absf(hod - float(v)) < 0.001:
				_visit(sim, p, sp)
		sim.step(p, sp, {})
		for k: int in range(1, 6):
			if not days.has(k) and p.d >= float(th[k]):
				days[k] = p.t_h / 24.0
		if p.d >= float(th[5]):
			break
	return {"days": days, "latencies": p.latencies}


func _visit(sim: SimCore, p: PlateState, sp: Dictionary) -> void:
	if p.waste >= sim.b("ajuste_resiembra_bot"):
		sim.reseed(p, sp, false)
	while p.nutrients < 100.0:
		sim.feed(p, sp, str(sp["medio"]))
	sim.oxygenate(p)


func _check(label: String, got: float, expected: float, tol: float) -> int:
	var ok: bool = absf(got - expected) <= tol
	print("%s %s: %.2f (esperado %.2f ±%.2f)" % ["ok   " if ok else "FALLA", label, got, expected, tol])
	return 0 if ok else 1
