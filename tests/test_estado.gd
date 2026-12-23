extends Node
## Pruebas del estado del juego y de la interfaz (necesitan los autoloads):
## godot --headless --path . res://tests/test_estado.tscn

var fails: int = 0


func check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FALLA ") + what)
	if not ok:
		fails += 1


func _ready() -> void:
	SaveManager.disabled = true
	_test_slots()
	_test_migration()
	_test_comfort()
	_test_offline()
	_test_data()
	await _test_ui()
	print("RESULTADO: %s (%d fallas)" % ["OK" if fails == 0 else "ERROR", fails])
	get_tree().quit(0 if fails == 0 else 1)


func _new_lab() -> void:
	GameState.reset_new_game()
	GameState.start_plate("b_subtilis", "Heno")
	GameState.set_tutorial(5)
	GameState.lab_tutorial = 0


func _test_slots() -> void:
	_new_lab()
	var heno: PlateState = GameState.plate
	check(GameState.slot_count() == 2, "empieza con 2 ranuras")
	check(GameState.pedestal() == heno, "la primera placa va al pedestal")
	GameState.start_plate("s_cerevisiae", "Brote")
	check(GameState.plates.size() == 2 and GameState.free_slot() == -1, "dos placas llenan las 2 ranuras")
	GameState.start_plate("c_reinhardtii", "Clami")
	check(GameState.plates.size() == 2, "sin ranura libre no se siembra otra")
	GameState.put_on_pedestal(GameState.plate_in_slot(1))
	check(GameState.pedestal().pet_name == "Brote" and GameState.plates.size() == 2, "cambiar el pedestal no pierde placas")
	GameState.observe(heno)
	heno.d = 22.5
	heno.stage = 5
	GameState.cryopreserve()
	check(GameState.bank.size() == 1 and GameState.plates.size() == 1, "criopreservar pasa la placa al banco")
	check(GameState.plate != null and GameState.plate.pet_name == "Brote", "se sigue viendo una placa viva")
	check(GameState.slot_count() == 3, "guardar la primera cepa da una ranura")
	check(GameState.thaw(0) and GameState.plates.size() == 2 and GameState.bank.size() == 1, "descongelar crea placa y conserva la copia")
	GameState.reached_stage3 = true
	check(GameState.slot_count() == 4, "la etapa 3 da la cuarta ranura")
	for sid: String in ["s_cerevisiae", "c_reinhardtii"]:
		GameState.bank.append({"nombre": sid, "especie": sid, "mutaciones": [], "dias": 1.0, "latencias": 0, "vinculo": 1, "fecha": "2026-12-23"})
	GameState.credits = 300
	check(bool(GameState.locked_slot_info(0)["listo"]) and GameState.buy_slot() and GameState.slot_count() == 5, "comprar la quinta ranura")
	var copy: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dict()))
	var ped: int = GameState.pedestal_uid
	GameState.from_dict(copy)
	check(GameState.plates.size() == 2 and GameState.pedestal_uid == ped and GameState.slot_count() == 5, "guardar y cargar conserva placas, pedestal y ranuras")


func _test_migration() -> void:
	_new_lab()
	GameState.plate.d = 9.0
	GameState.plate.stage = 3
	GameState.credits = 77
	var old: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dict()))
	var single: Dictionary = (old["plates"] as Array)[0]
	for k: String in ["uid", "slot", "comfort_day"]:
		single.erase(k)
	for k: String in ["plates", "observed_uid", "pedestal_uid", "next_uid", "extra_slots", "reached_stage3", "lab_h", "lab_day", "lab_tutorial", "interactive", "photos", "atlas_info", "atlas_new", "counts_today", "cork_photo"]:
		old.erase(k)
	old["plate"] = single
	old["equipment"] = {"incubadora": 1, "refrigerador": 1, "microscopio": 2}
	old["version"] = 1
	GameState.from_dict(SaveManager._migrate(old))
	check(GameState.plates.size() == 1 and GameState.plate.pet_name == "Heno" and GameState.pedestal() == GameState.plate, "una partida de la 0.1.4 abre con su placa en el pedestal")
	check(GameState.credits == 77 and is_equal_approx(GameState.plate.d, 9.0), "conserva Créditos y crecimiento")
	check(GameState.slot_count() >= 3, "respeta la ranura por etapa 3 ya alcanzada")


func _test_comfort() -> void:
	_new_lab()
	var p: PlateState = GameState.plate
	p.temp_knob = 37.0
	p.ph = 7.0
	p.salt = 1.0
	p.o2_h = 8.0
	p.nutrients = 80.0
	check(GameState.comfort(p) > 0.995, "Heno a 37 °C está al 100 %%: %.3f" % GameState.comfort(p))
	var xp: float = p.bond_xp + 1000.0 * p.bond_level
	check(GameState.check_comfort(p) and p.bond_xp + 1000.0 * p.bond_level > xp, "el medio al 100 % suma Vínculo")
	check(not GameState.check_comfort(p), "solo una vez al día")
	p.temp_knob = 20.0
	check(GameState.comfort(p) < 0.5, "a 20 °C está incómodo: %.2f" % GameState.comfort(p))
	for sid: String in ["s_cerevisiae", "c_reinhardtii", "a_fischeri"]:
		GameState.reset_new_game()
		GameState.start_plate(sid, "X")
		var q: PlateState = GameState.plate
		var sp: Dictionary = GameState.species()
		q.temp_knob = float(sp["temperatura"]["opt"])
		q.ph = float(sp["ph"]["opt"])
		q.salt = (float(sp["sal"]["min"]) + float(sp["sal"]["max"])) * 0.5
		q.o2_h = 8.0
		q.nutrients = 80.0
		q.light_mode = PlateState.Light.ON
		check(GameState.comfort(q) > 0.995, "%s puede llegar al 100 %%" % sid)


func _test_offline() -> void:
	_new_lab()
	GameState.start_plate("s_cerevisiae", "Brote")
	var got: Array = []
	var cb: Callable = func(r: Dictionary) -> void: got.append(r)
	Events.offline_report.connect(cb)
	var d0: float = GameState.plates[0].d
	GameState.catch_up(8.0 * 3600.0)
	Events.offline_report.disconnect(cb)
	check(got.size() == 1 and (got[0]["items"] as Array).size() >= 2, "8 h fuera dan un solo resumen con las 2 placas")
	check(GameState.plates[0].d > d0, "la placa creció mientras no estabas")
	var cr: int = GameState.credits
	GameState.plates[0].d = 0.2
	GameState.report_count(20, 20)
	check(GameState.credits == cr + 5, "contar exacto da 5 Créditos")


func _test_data() -> void:
	check(DataDB.atlas_order.size() == 28 and DataDB.atlas_ids("organismo").size() == 16 and DataDB.atlas_ids("concepto").size() == 12, "28 láminas: 16 organismos y 12 conceptos")
	var missing: Array = []
	for id: String in DataDB.atlas_order:
		if Art.tex(id) == null:
			missing.append(id)
	for sid: String in DataDB.species_order:
		if Art.tex("mas_" + sid) == null:
			missing.append(sid)
	check(missing.is_empty(), "todas las láminas y mascotas tienen dibujo %s" % str(missing))
	for id: String in DataDB.equipment_order:
		check((DataDB.equipment[id]["por_nivel"] as Array).size() == int(DataDB.equipment[id]["niveles"]), "textos por nivel de " + id)


# ---------------------------------------------------------------- interfaz

func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


func _mouse(pos: Vector2, pressed: bool) -> void:
	var e: InputEventMouseButton = InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	e.position = pos
	e.global_position = pos
	get_viewport().push_input(e, true)


func _tap(pos: Vector2) -> void:
	_mouse(pos, true)
	await _frames(2)
	_mouse(pos, false)
	await _frames(3)


func _drag(from: Vector2, to: Vector2) -> void:
	_mouse(from, true)
	await _frames(1)
	var steps: int = 12
	for i: int in range(1, steps + 1):
		var m: InputEventMouseMotion = InputEventMouseMotion.new()
		m.position = from.lerp(to, float(i) / float(steps))
		m.global_position = m.position
		m.relative = (to - from) / float(steps)
		m.button_mask = MOUSE_BUTTON_MASK_LEFT
		get_viewport().push_input(m, true)
		await _frames(1)
	_mouse(to, false)
	await _frames(4)


func _test_ui() -> void:
	Input.emulate_touch_from_mouse = true
	_new_lab()
	GameState.start_plate("s_cerevisiae", "Brote")
	GameState.observe(GameState.pedestal())
	var main: Control = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	main.theme = null
	add_child(main)
	await _frames(6)
	GameState.from_dict(GameState.to_dict())
	if main.onboarding_open != null:
		main.onboarding_open.queue_free()
		main.onboarding_open = null
	if GameState.plates.is_empty():
		_new_lab()
		GameState.start_plate("s_cerevisiae", "Brote")
		GameState.observe(GameState.pedestal())
	await _frames(4)
	# Todas las pantallas abren.
	for s: String in main.SCREENS.keys():
		main.go(s, {"id": {"lamina": "atl_curva", "ficha_guia": "b_subtilis", "aparato": "campana"}.get(s, ""), "uid": GameState.plates[0].uid} if s in ["lamina", "ficha_guia", "aparato", "ficha"] else {})
		await _frames(3)
		check(main.current == s, "abre " + s)
	# Tocar los objetos de la Mesa.
	main.go("mesa", {"zone": "mesa"})
	main.notice.queue.clear()
	main.notice.close()
	await _frames(6)
	var home: HomeScreen = main.screens["mesa"]
	var o: Vector2 = home.view.global_position
	var k: float = home.view.k()
	await _tap(o + Vector2(320, 240) * k)
	check(main.current == "incubadora", "tocar la incubadora la abre (%s)" % main.current)
	main.back()
	await _frames(4)
	check(main.current == "mesa", "volver regresa a la Mesa")
	await _tap(o + Vector2(60, 230) * k)
	check(main.current == "microscopio", "tocar el microscopio lo abre")
	main.go("mesa", {})
	GameState.interactive = false
	await _frames(4)
	await _tap(o + Vector2(320, 240) * k)
	check(main.current == "mesa", "con el Modo interactivo apagado los objetos no responden")
	GameState.interactive = true
	# Deslizar empezando sobre tarjetas y botones (error de la 0.1.4).
	for pair: Array in [["placa", {}], ["bitacora", {"tab": "guia"}], ["bitacora", {"tab": "proyectos"}], ["lista_equipo", {}], ["datos", {}], ["microscopio", {}]]:
		main.go(str(pair[0]), pair[1])
		main.notice.queue.clear()
		main.notice.close()
		await _frames(8)
		var sc: ScrollContainer = main.screens[pair[0]]
		var bar: VScrollBar = sc.get_v_scroll_bar()
		var room: float = bar.max_value - bar.page
		if room < 60.0:
			print("nota  %s cabe completa (sobran %d px)" % [pair[0], int(room)])
			continue
		for y: float in ([0.3, 0.6, 0.85] if pair[0] != "microscopio" else [0.85]):
			sc.scroll_vertical = 0
			await _frames(3)
			var before: String = main.current
			var at: Vector2 = sc.global_position + Vector2(sc.size.x * 0.3, sc.size.y * y)
			await _drag(at, at - Vector2(0, 420))
			check(sc.scroll_vertical > 40 and main.current == before, "%s se desliza desde el %d %% de la pantalla (%d px)" % [pair[0], int(y * 100.0), sc.scroll_vertical])
	# Un toque corto sigue funcionando dentro de una lista.
	main.go("bitacora", {"tab": "guia"})
	await _frames(8)
	var row: Vector2 = Vector2.ZERO
	for b: Node in main.screens["bitacora"].find_children("*", "Button", true, false):
		if (b as Button).text == "" and (b as Button).size.y > 100.0:
			row = (b as Button).get_global_rect().get_center()
			break
	await _tap(row)
	check(main.current == "ficha_guia", "tocar una fila de la Guía abre su ficha (%s)" % main.current)
	# Conteo.
	main.go("microscopio", {})
	await _frames(4)
	var ms: MicroscopeScreen = main.screens["microscopio"]
	ms._start_count()
	await _frames(4)
	var real: int = ms.view.count_real_in()
	for c: Dictionary in ms.view.count_cells:
		if bool(c["in"]):
			ms.view._tap_count(ms.view.size * 0.5 + (c["pos"] as Vector2) * ms.view._view_r())
	check(real > 4 and ms.view.count_tapped() == real, "se pueden tocar todas las células del cuadro (%d de %d)" % [ms.view.count_tapped(), real])
	ms._finish_count()
	await _frames(3)
	check(int(ms._count_result.get("prize", 0)) == 5, "contar bien da premio")
	ms._stop_count()
	# Medio: subir el calor con la llamita.
	main.go("medio", {})
	await _frames(4)
	var t0: float = GameState.plate.temp_knob
	(main.screens["medio"] as MediumScreen)._change("calor", 1)
	check(GameState.plate.temp_knob > t0, "la llamita sube la temperatura")
	main.queue_free()
	await _frames(2)
