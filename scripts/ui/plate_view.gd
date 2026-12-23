class_name PlateView
extends Control
## Caja de Petri animada: colonias por etapa, latencia, contaminaciones y respuesta al toque.
## Las especies inmóviles nunca se animan con movimiento propio.

signal tapped(pos: Vector2)
signal dropped(medium_id: String)

var plate: PlateState = null
var sp: Dictionary = {}
var dark: bool = false
var mini: bool = false  ## versión pequeña (pedestal, incubadora): no responde al toque
var time: float = 0.0
var pulse: float = 0.0
var colonies: Array = []
var intruder_pos: Array = []
var mold_angle: float = 0.0
var ripples: Array = []  ## [pos, edad]
var particles: Array = []  ## {pos, vel, edad, tipo}
var light_spot: Vector2 = Vector2(-1, -1)
var light_t: float = 0.0
var _built_seed: int = -1
var _press_pos: Vector2 = Vector2(-9999, -9999)


func _ready() -> void:
	if mini:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		return
	mouse_filter = Control.MOUSE_FILTER_PASS
	custom_minimum_size = Vector2(0, 760)


func set_plate(p: PlateState, species: Dictionary) -> void:
	plate = p
	sp = species
	if p != null and p.rng_seed != _built_seed:
		_build(p.rng_seed)
	queue_redraw()


func _build(rng_seed: int) -> void:
	_built_seed = rng_seed
	colonies.clear()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = rng_seed
	# Estriado por cuadrantes: zona A (inóculo denso), B y C (diluidas).
	var zones: Array = [
		{"a0": deg_to_rad(-170.0), "a1": deg_to_rad(-60.0), "b0": 0.0, "b1": 7.0, "r0": 0.07, "r1": 0.12, "n": 26},
		{"a0": deg_to_rad(-45.0), "a1": deg_to_rad(60.0), "b0": 3.0, "b1": 12.0, "r0": 0.055, "r1": 0.1, "n": 20},
		{"a0": deg_to_rad(75.0), "a1": deg_to_rad(170.0), "b0": 7.0, "b1": 17.0, "r0": 0.045, "r1": 0.085, "n": 16},
	]
	for zi: int in zones.size():
		var z: Dictionary = zones[zi]
		for i: int in int(z["n"]):
			var a: float = rng.randf_range(float(z["a0"]), float(z["a1"]))
			var rr: float = rng.randf_range(0.28, 0.84)
			var shape: PackedFloat32Array = PackedFloat32Array()
			for k: int in 18:
				shape.append(rng.randf_range(-1.0, 1.0))
			colonies.append({
				"pos": Vector2(cos(a), sin(a)) * rr,
				"birth": rng.randf_range(float(z["b0"]), float(z["b1"])),
				"rmax": rng.randf_range(float(z["r0"]), float(z["r1"])),
				"shape": shape,
				"zone": zi,
				"rot": rng.randf_range(0.0, TAU),
			})
	intruder_pos.clear()
	for i: int in 7:
		var a2: float = rng.randf_range(0.0, TAU)
		intruder_pos.append(Vector2(cos(a2), sin(a2)) * rng.randf_range(0.2, 0.8))
	mold_angle = rng.randf_range(0.0, TAU)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	time += delta
	pulse = maxf(0.0, pulse - delta * 1.5)
	light_t = maxf(0.0, light_t - delta)
	for r: Array in ripples:
		r[1] = float(r[1]) + delta
	ripples = ripples.filter(func(r: Array) -> bool: return float(r[1]) < 1.2)
	for pt: Dictionary in particles:
		pt["age"] = float(pt["age"]) + delta
		pt["pos"] = (pt["pos"] as Vector2) + (pt["vel"] as Vector2) * delta
	particles = particles.filter(func(pt: Dictionary) -> bool: return float(pt["age"]) < float(pt["life"]))
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		# Se acaricia al soltar y solo si el dedo casi no se movió: arrastrar desliza la pantalla.
		if mb.pressed:
			_press_pos = mb.global_position
		elif _press_pos.distance_to(mb.global_position) < 24.0 and _to_unit(mb.position).length() <= 1.0:
			tapped.emit(mb.position)


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return data is Dictionary and str((data as Dictionary).get("kind", "")) == "dropper"


func _drop_data(at_position: Vector2, data: Variant) -> void:
	ripples.append([at_position, 0.0])
	dropped.emit(str((data as Dictionary)["medium"]))


## Respuesta visual al toque según la especie (regla de movilidad del GDD).
func react(at: Vector2) -> void:
	ripples.append([at, 0.0])
	if plate == null or plate.dormant or plate.in_fridge:
		return
	var movil: bool = bool(sp.get("movil", false))
	var photo: bool = bool(sp["luz"]["fotosintetico"])
	if photo:
		light_spot = at
		light_t = 2.0
	if movil:
		var c: Vector2 = size * 0.5
		var rr: float = _radius()
		for col: Dictionary in colonies:
			if _col_radius(col) <= 0.0 or particles.size() > 60:
				continue
			var p0: Vector2 = c + (col["pos"] as Vector2) * rr
			if p0.distance_to(at) > rr * 0.9:
				continue
			var life: float = randf_range(0.9, 1.4)
			particles.append({"pos": p0, "vel": (at - p0) / life, "age": 0.0, "life": life, "type": "cell"})
	elif str(sp["arte"]["forma"]) == "levadura":
		for i: int in 14:
			particles.append({"pos": at + Vector2(randf_range(-60, 60), randf_range(-30, 30)),
				"vel": Vector2(randf_range(-10, 10), randf_range(-140, -70)), "age": 0.0,
				"life": randf_range(1.0, 1.8), "type": "bubble"})
	else:
		pulse = 1.0


func _radius() -> float:
	return minf(size.x, size.y) * 0.5 - (4.0 if mini else 16.0)


func _to_unit(pos: Vector2) -> Vector2:
	return (pos - size * 0.5) / (_radius() * 0.9)


func _col_radius(col: Dictionary) -> float:
	if plate == null:
		return 0.0
	var grow: float = clampf((plate.d - float(col["birth"])) / 7.0, 0.0, 1.0)
	if grow <= 0.0:
		return 0.0
	return float(col["rmax"]) * pow(grow, 0.7) * (1.0 + 0.06 * pulse)


func _draw() -> void:
	var c: Vector2 = size * 0.5
	var big: float = _radius()
	var agar_r: float = big * 0.9
	draw_circle(c + (Vector2(3, 5) if mini else Vector2(10, 16)), big, Color(0, 0, 0, 0.08))
	draw_circle(c, big, Pal.GLASS)
	var medium: Dictionary = DataDB.media.get(plate.medium_id if plate != null else "lb", {})
	var agar: Color = Color(str(medium.get("color", "#E6D3A3")))
	draw_circle(c, agar_r, agar)
	if plate == null:
		_draw_rims(c, big, agar_r)
		return

	if dark:
		draw_circle(c, agar_r, Color(0.05, 0.09, 0.12, 0.88))

	# Marcas del estriado (siempre visibles, muy tenues).
	var streak_col: Color = Color(Pal.LINE, 0.12 if not dark else 0.25)
	for zi: int in 3:
		var a0: float = [-2.9, -0.7, 1.4][zi]
		var pts: PackedVector2Array = PackedVector2Array()
		for k: int in 9:
			var a: float = a0 + 0.17 * float(k)
			var rr: float = 0.32 if k % 2 == 0 else 0.8
			pts.append(c + Vector2(cos(a), sin(a)) * rr * agar_r)
		draw_polyline(pts, streak_col, 3.0, true)

	var base: Color = Color(str(sp["arte"]["color"]))
	var glow: bool = str(sp["id"]) == "a_fischeri" and plate.stage >= 4 and not plate.dormant
	var glow_col: Color = Color(str(sp["arte"].get("brillo", "#7FE0D0")))
	var col_fill: Color = base
	if plate.dormant:
		col_fill = base.lerp(Color("#B9B4AA"), 0.55)
	var outline: Color = base.darkened(0.45)
	var edge: float = float(sp["arte"]["borde"])

	# Inóculo: un velo en la primera zona mientras no hay colonias visibles.
	if plate.d < 3.0:
		var veil: float = clampf(plate.d / 3.0, 0.15, 1.0)
		var pts2: PackedVector2Array = PackedVector2Array()
		for k: int in 9:
			var a2: float = -2.9 + 0.17 * float(k)
			var rr2: float = 0.32 if k % 2 == 0 else 0.8
			pts2.append(c + Vector2(cos(a2), sin(a2)) * rr2 * agar_r)
		draw_polyline(pts2, Color(col_fill, 0.35 * veil), 10.0, true)

	# Crecimiento confluente en la zona A cuando la colonia es grande.
	if plate.d > 13.0:
		var conf: float = clampf((plate.d - 13.0) / 9.0, 0.0, 1.0)
		var pts3: PackedVector2Array = PackedVector2Array()
		for k: int in 9:
			var a3: float = -2.9 + 0.17 * float(k)
			var rr3: float = 0.32 if k % 2 == 0 else 0.8
			pts3.append(c + Vector2(cos(a3), sin(a3)) * rr3 * agar_r)
		draw_polyline(pts3, Color(col_fill, 0.85), 10.0 + 34.0 * conf, true)

	for col: Dictionary in colonies:
		var r: float = _col_radius(col) * agar_r
		if r <= 0.5:
			continue
		var pos: Vector2 = c + (col["pos"] as Vector2) * agar_r
		if glow:
			var pulse_a: float = 0.25 + 0.15 * sin(time * 2.0 + float(col["rot"]))
			draw_circle(pos, r * (1.9 if dark else 1.4), Color(glow_col, pulse_a * (2.2 if dark else 1.0)))
		var poly: PackedVector2Array = _shape(pos, r, col["shape"] as PackedFloat32Array, edge, float(col["rot"]))
		var fill: Color = col_fill
		if glow and dark:
			fill = glow_col.lightened(0.3)
		draw_colored_polygon(poly, fill)
		var closed: PackedVector2Array = poly.duplicate()
		closed.append(poly[0])
		draw_polyline(closed, outline, 2.0, true)
		if r > 10.0 and not dark:
			draw_circle(pos + Vector2(-r * 0.3, -r * 0.3), r * 0.25, Color(1, 1, 1, 0.35))
		if str(sp["arte"]["forma"]) == "bacilo" and r > 22.0 and not plate.dormant:
			draw_arc(pos, r * 0.55, float(col["rot"]), float(col["rot"]) + 1.6, 8, outline, 1.5, true)
			draw_arc(pos, r * 0.3, float(col["rot"]) + 2.5, float(col["rot"]) + 4.0, 8, outline, 1.5, true)
		if plate.dormant and r > 6.0:
			for k: int in 3:
				var off: Vector2 = Vector2(cos(float(k) * 2.1 + float(col["rot"])), sin(float(k) * 2.1 + float(col["rot"]))) * r * 0.45
				draw_circle(pos + off, maxf(1.5, r * 0.12), Color("#FFFDF5"))
				draw_arc(pos + off, maxf(1.5, r * 0.12), 0, TAU, 8, outline, 1.0, true)
		if plate.phage and int(col["zone"]) == 0 and r > 10.0:
			draw_circle(pos + Vector2(r * 0.2, r * 0.1), r * 0.38, agar)
			draw_arc(pos + Vector2(r * 0.2, r * 0.1), r * 0.38, 0, TAU, 16, Color(outline, 0.5), 1.5, true)

	if plate.intruders:
		for ip: Variant in intruder_pos:
			var pp: Vector2 = c + (ip as Vector2) * agar_r
			draw_circle(pp, 9.0, Color("#FFFFFF"))
			draw_arc(pp, 9.0, 0, TAU, 14, Color("#8D9792"), 2.0, true)

	if plate.mold:
		var mc: Vector2 = c + Vector2(cos(mold_angle), sin(mold_angle)) * agar_r * 0.86
		var mrng: RandomNumberGenerator = RandomNumberGenerator.new()
		mrng.seed = plate.rng_seed + 99
		for k: int in 40:
			var off2: Vector2 = Vector2(mrng.randf_range(-1, 1), mrng.randf_range(-1, 1)) * agar_r * 0.11
			var colr: Color = Color("#5E8C7A") if k % 3 != 0 else Color("#8DBFA8")
			draw_circle(mc + off2, mrng.randf_range(5.0, 13.0), Color(colr, 0.75))

	# Partículas: células nadando hacia el dedo o burbujas de CO2.
	for pt: Dictionary in particles:
		var t01: float = float(pt["age"]) / float(pt["life"])
		var ppos: Vector2 = pt["pos"]
		if str(pt["type"]) == "bubble":
			var br: float = 4.0 + 10.0 * t01
			draw_arc(ppos, br, 0, TAU, 12, Color(Pal.LINE, 1.0 - t01), 2.0, true)
		else:
			draw_circle(ppos, 4.0, Color(outline, 1.0 - t01 * 0.6))

	if light_t > 0.0 and light_spot.x >= 0.0:
		draw_circle(light_spot, 70.0, Color(1.0, 0.95, 0.6, 0.25 * light_t))
		draw_circle(light_spot, 30.0, Color(1.0, 0.95, 0.7, 0.35 * light_t))

	for rp: Array in ripples:
		var age: float = float(rp[1])
		draw_arc(rp[0] as Vector2, 20.0 + 120.0 * age, 0, TAU, 40, Color(Pal.WATER.darkened(0.2), 1.0 - age / 1.2), 4.0, true)

	if plate.in_fridge:
		draw_circle(c, big, Color(0.82, 0.92, 0.97, 0.55))
		for i: int in 3:
			var a4: float = PI / 2.0 + PI * float(i) / 3.0
			var v: Vector2 = Vector2(cos(a4), sin(a4)) * big * 0.25
			draw_line(c - v, c + v, Color(Pal.WATER.darkened(0.35), 0.8), 8.0, true)

	_draw_rims(c, big, agar_r)


func _draw_rims(c: Vector2, big: float, agar_r: float) -> void:
	draw_arc(c, agar_r, 0, TAU, 96, Color(Pal.LINE, 0.6), 2.0, true)
	draw_arc(c, big, 0, TAU, 96, Pal.LINE, 4.0, true)
	var gl: float = maxf(5.0, big * 0.035)
	draw_arc(c, big - gl, deg_to_rad(200), deg_to_rad(250), 24, Color(1, 1, 1, 0.8), gl * 0.6, true)


func _shape(pos: Vector2, r: float, noise: PackedFloat32Array, edge: float, rot: float) -> PackedVector2Array:
	var pts: PackedVector2Array = PackedVector2Array()
	var n: int = noise.size()
	for k: int in n:
		var a: float = rot + TAU * float(k) / float(n)
		var j: float = noise[k] * edge + noise[(k + 3) % n] * edge * 0.5
		pts.append(pos + Vector2(cos(a), sin(a)) * r * (1.0 + j))
	return pts
