class_name MicroscopeView
extends Control
## Vista al microscopio (ilustración, no micrografía). Tamaños en µm aprox.
## Solo las especies móviles nadan; las inmóviles responden con brotes o burbujas.

signal phototaxis_seconds(s: float)
signal touched

const FIELD_K: float = 3000.0  ## campo visual (µm) = FIELD_K / aumento

var zoom: float = 40.0
var plate: PlateState = null
var sp: Dictionary = {}
var cells: Array = []
var bubbles: Array = []
var world_um: float = 120.0
var time: float = 0.0
var touching: bool = false
var touch_pos: Vector2 = Vector2.ZERO
var follow_s: float = 0.0
var phase_contrast: bool = false
var show_labels: bool = true


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(0, 1100)
	clip_contents = true


func setup(p: PlateState, species: Dictionary) -> void:
	plate = p
	sp = species
	cells.clear()
	if p == null:
		return
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = p.rng_seed + 7
	var length: float = float(sp["arte"]["largo_um"])
	world_um = maxf(24.0, length * 7.0)
	var n: int = clampi(6 + p.stage * 5, 8, 34)
	for i: int in n:
		cells.append({
			"pos": Vector2(rng.randf_range(0, world_um), rng.randf_range(0, world_um)),
			"dir": rng.randf_range(0, TAU),
			"run": rng.randf_range(0.5, 2.0),
			"phase": rng.randf_range(0, TAU),
			"bud": rng.randf_range(0.0, 0.9) if rng.randf() < 0.6 else -1.0,
			"len": length * rng.randf_range(0.85, 1.15),
		})


func _ppu() -> float:
	return (_view_r() * 2.0) / (FIELD_K / zoom)


func _view_r() -> float:
	return minf(size.x, size.y) * 0.5 - 12.0


func _moving() -> bool:
	return plate != null and bool(sp.get("movil", false)) and not plate.dormant and not plate.in_fridge and plate.spore_h <= 0.0


func _speed() -> float:
	match str(sp["arte"]["forma"]):
		"vibrio":
			return 9.0
		"alga_biflagelada":
			return 14.0
	return 6.0 * (1.4 if plate.has_mutation("nadadora") else 1.0)


func _process(delta: float) -> void:
	if not is_visible_in_tree() or plate == null:
		return
	time += delta
	var target_um: Vector2 = _screen_to_um(touch_pos)
	var forma: String = str(sp["arte"]["forma"])
	if _moving():
		var spd: float = _speed()
		for cell: Dictionary in cells:
			var dir: float = float(cell["dir"])
			cell["run"] = float(cell["run"]) - delta
			var to_t: Vector2 = _wrap_delta(target_um - (cell["pos"] as Vector2))
			if forma == "alga_biflagelada":
				dir += sin(time * 1.3 + float(cell["phase"])) * 0.8 * delta
				if touching:
					dir = lerp_angle(dir, to_t.angle(), clampf(1.6 * delta, 0.0, 1.0))
			elif float(cell["run"]) <= 0.0:
				# Carrera y giro: con estímulo las carreras hacia el dedo se alargan.
				var nd: float = randf_range(0, TAU)
				if touching:
					nd = lerp_angle(nd, to_t.angle(), 0.65)
				dir = nd
				var toward: bool = touching and cos(dir - to_t.angle()) > 0.5
				cell["run"] = randf_range(0.6, 1.6) * (2.2 if toward else 1.0)
			cell["dir"] = dir
			var v: Vector2 = Vector2(cos(dir), sin(dir)) * spd * delta
			cell["pos"] = _wrap((cell["pos"] as Vector2) + v)
			cell["phase"] = float(cell["phase"]) + delta * 12.0
	# Brotes de levadura (crecimiento, no movimiento).
	if forma == "levadura" and plate != null and not plate.dormant and not plate.in_fridge:
		for cell: Dictionary in cells:
			if float(cell["bud"]) >= 0.0:
				cell["bud"] = minf(0.95, float(cell["bud"]) + delta * (0.05 if touching else 0.004))
	for bb: Dictionary in bubbles:
		bb["age"] = float(bb["age"]) + delta
		bb["pos"] = (bb["pos"] as Vector2) + Vector2(sin(time * 3.0 + float(bb["seed"])) * 12.0, -90.0) * delta
	bubbles = bubbles.filter(func(bb: Dictionary) -> bool: return float(bb["age"]) < 2.2)
	if touching and forma == "levadura" and randf() < delta * 10.0 and not plate.dormant:
		bubbles.append({"pos": touch_pos + Vector2(randf_range(-80, 80), randf_range(-20, 40)), "age": 0.0, "seed": randf() * 10.0})

	# Fototaxis: segundos seguidos con la mayoría de las algas nadando hacia la luz.
	if touching and bool(sp["luz"]["fotosintetico"]) and _moving():
		var toward_n: int = 0
		for cell: Dictionary in cells:
			var to_t2: Vector2 = _wrap_delta(target_um - (cell["pos"] as Vector2))
			if cos(float(cell["dir"]) - to_t2.angle()) > 0.5:
				toward_n += 1
		if float(toward_n) >= float(cells.size()) * 0.6:
			follow_s += delta
		else:
			follow_s = maxf(0.0, follow_s - delta * 0.5)
		phototaxis_seconds.emit(follow_s)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_LEFT:
			touching = mb.pressed
			touch_pos = mb.position
			if mb.pressed:
				follow_s = 0.0
				touched.emit()
			accept_event()
	elif event is InputEventMouseMotion and touching:
		touch_pos = (event as InputEventMouseMotion).position
		accept_event()


func _screen_to_um(p: Vector2) -> Vector2:
	var c: Vector2 = size * 0.5
	return _wrap(Vector2(world_um, world_um) * 0.5 + (p - c) / _ppu())


func _wrap(p: Vector2) -> Vector2:
	return Vector2(fposmod(p.x, world_um), fposmod(p.y, world_um))


func _wrap_delta(d: Vector2) -> Vector2:
	var h: float = world_um * 0.5
	return Vector2(fposmod(d.x + h, world_um) - h, fposmod(d.y + h, world_um) - h)


func _draw() -> void:
	var c: Vector2 = size * 0.5
	var r: float = _view_r()
	draw_rect(Rect2(Vector2.ZERO, size), Color("#1E2A27"))
	var field: Color = Color("#F6F1E4") if not phase_contrast else Color("#A7ADA6")
	if plate != null and plate.in_fridge:
		field = field.lerp(Color("#D3E7F1"), 0.5)
	draw_circle(c, r, field)
	if plate == null:
		return
	var ppu: float = _ppu()
	if zoom < 12.0:
		_draw_colony_edge(c, r)
	else:
		var tiles: int = int(ceil((r * 2.0 / ppu) / world_um)) + 1
		var origin: Vector2 = c - Vector2(world_um, world_um) * 0.5 * ppu
		var label_cell: Vector2 = Vector2(-1, -1)
		var best: float = INF
		for tx: int in range(-tiles, tiles + 1):
			for ty: int in range(-tiles, tiles + 1):
				var off: Vector2 = Vector2(tx, ty) * world_um * ppu
				for cell: Dictionary in cells:
					var sp_pos: Vector2 = origin + off + (cell["pos"] as Vector2) * ppu
					if sp_pos.distance_to(c) > r + float(cell["len"]) * ppu:
						continue
					_draw_cell(sp_pos, cell, ppu)
					var dd: float = sp_pos.distance_to(c + Vector2(-r * 0.2, -r * 0.1))
					if dd < best:
						best = dd
						label_cell = sp_pos
		if show_labels and label_cell.x >= 0.0:
			_draw_labels(label_cell, ppu)
	for bb: Dictionary in bubbles:
		var t01: float = float(bb["age"]) / 2.2
		draw_arc(bb["pos"] as Vector2, 10.0 + 18.0 * t01, 0, TAU, 16, Color(Pal.LINE, 0.8 * (1.0 - t01)), 3.0, true)
	if touching:
		var photo: bool = bool(sp["luz"]["fotosintetico"])
		var col: Color = Color(1.0, 0.95, 0.55, 0.35) if photo else Color(0.55, 0.8, 0.85, 0.35)
		draw_circle(touch_pos, 60.0, col)
	# Máscara del ocular.
	draw_arc(c, r + 40.0, 0, TAU, 96, Color("#1E2A27"), 80.0, true)
	draw_arc(c, r, 0, TAU, 96, Pal.LINE, 4.0, true)
	_draw_scale_bar(c, r, ppu)
	var font: Font = get_theme_default_font()
	draw_string(font, Vector2(28, 56), tr("Ilustración"), HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color("#E9E2D3"))
	draw_string(font, Vector2(size.x - 160, 56), "%d×" % int(round(zoom)), HORIZONTAL_ALIGNMENT_RIGHT, 132, 34, Color("#E9E2D3"))


func _draw_scale_bar(c: Vector2, r: float, ppu: float) -> void:
	var options: Array[float] = [1.0, 2.0, 5.0, 10.0, 20.0, 50.0, 100.0, 200.0, 500.0, 1000.0]
	var um: float = options[0]
	for o: float in options:
		if o * ppu <= 260.0:
			um = o
	var w: float = um * ppu
	var p0: Vector2 = c + Vector2(r * 0.62 - w, r * 0.72)
	draw_line(p0, p0 + Vector2(w, 0), Pal.TEXT, 8.0)
	var font: Font = get_theme_default_font()
	draw_string(font, p0 + Vector2(0, -16), "%s µm (aprox.)" % Pal.num(um, 0), HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Pal.TEXT)


func _draw_colony_edge(c: Vector2, r: float) -> void:
	var base: Color = Color(str(sp["arte"]["color"]))
	if plate.dormant:
		base = base.lerp(Color("#B9B4AA"), 0.5)
	var edge_x: float = c.x + r * (0.35 - clampf(plate.d / 22.0, 0.0, 1.0) * 0.5)
	var pts: PackedVector2Array = PackedVector2Array()
	pts.append(c + Vector2(-r - 20, -r - 20))
	for i: int in 25:
		var y: float = c.y - r - 20.0 + (2.0 * r + 40.0) * float(i) / 24.0
		var wob: float = sin(float(i) * 1.7 + float(plate.rng_seed % 7)) * float(sp["arte"]["borde"]) * r * 0.6
		pts.append(Vector2(edge_x + wob, y))
	pts.append(c + Vector2(-r - 20, r + 20))
	draw_colored_polygon(pts, Color(base.darkened(0.08), 0.95))
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = plate.rng_seed
	for i: int in 260:
		var p: Vector2 = c + Vector2(rng.randf_range(-r, r), rng.randf_range(-r, r))
		if p.x < edge_x and p.distance_to(c) < r:
			draw_circle(p, 2.0, base.darkened(0.35))
	var font: Font = get_theme_default_font()
	draw_string(font, Vector2(edge_x + 24, c.y), tr("Borde de la colonia"), HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Pal.TEXT)


func _draw_cell(pos: Vector2, cell: Dictionary, ppu: float) -> void:
	var forma: String = str(sp["arte"]["forma"])
	var base: Color = Color(str(sp["arte"]["color"]))
	var ln: Color = Pal.LINE
	var dormant: bool = plate.dormant or plate.spore_h > 0.0
	var length: float = float(cell["len"]) * ppu
	var width: float = maxf(6.0, float(sp["arte"]["ancho_um"]) * ppu)
	var dir: float = float(cell["dir"])
	var fw: Vector2 = Vector2(cos(dir), sin(dir))
	var side: Vector2 = Vector2(-fw.y, fw.x)
	var lw: float = clampf(ppu * 0.08, 1.5, 3.0)
	var moving: bool = _moving()
	match forma:
		"bacilo", "vibrio":
			if dormant and str(sp["id"]) == "a_fischeri":
				length *= 0.7
			var pts: PackedVector2Array = PackedVector2Array()
			var seg: int = 10
			var bend: float = 0.35 if forma == "vibrio" else 0.0
			for i: int in seg + 1:
				var t: float = float(i) / float(seg) - 0.5
				pts.append(pos + fw * t * (length - width) + side * (bend * width * (1.0 - 4.0 * t * t)))
			# Flagelos.
			if bool(sp["movil"]) and not dormant:
				if forma == "vibrio":
					_flagellum(pos - fw * length * 0.5, -fw, length * 1.1, float(cell["phase"]), moving, lw)
				else:
					for k: int in 4:
						var t2: float = (float(k) / 3.0) - 0.5
						var basep: Vector2 = pos + fw * t2 * (length - width) + side * width * 0.5 * (1.0 if k % 2 == 0 else -1.0)
						var outd: Vector2 = (side * (1.0 if k % 2 == 0 else -1.0) - fw * 0.8).normalized()
						_flagellum(basep, outd, length * 0.6, float(cell["phase"]) + float(k), moving, lw * 0.5, 0.45)
			draw_polyline(pts, ln, width + lw * 2.0, true)
			var body: Color = base.darkened(0.12) if not dormant else base.lerp(Color("#C9C4BA"), 0.5)
			draw_polyline(pts, body, width, true)
			for p: Vector2 in [pts[0], pts[seg]]:
				draw_circle(p, width * 0.5 + lw, ln)
				draw_circle(p, width * 0.5, body)
			if dormant and str(sp["id"]) == "b_subtilis":
				draw_circle(pos, width * 0.36, Color("#FFFDF5"))
				draw_arc(pos, width * 0.36, 0, TAU, 14, ln, lw, true)
			elif str(sp["id"]) == "a_fischeri" and plate.stage >= 4 and not dormant:
				draw_circle(pos, width * 1.6, Color(Color(str(sp["arte"].get("brillo", "#7FE0D0"))), 0.35))
		"levadura":
			var rad: float = width * 0.5
			if dormant:
				draw_circle(pos, rad, Color(base, 0.6))
				draw_arc(pos, rad, 0, TAU, 28, ln, lw * 1.5, true)
				for k: int in 4:
					var a: float = PI / 4.0 + float(k) * PI / 2.0
					var sp_p: Vector2 = pos + Vector2(cos(a), sin(a)) * rad * 0.42
					draw_circle(sp_p, rad * 0.25, Color("#FFFDF5"))
					draw_arc(sp_p, rad * 0.25, 0, TAU, 12, ln, lw, true)
				return
			_ellipse(pos, Vector2(length * 0.5, rad), dir, base, ln, lw)
			draw_circle(pos + fw * length * 0.08, rad * 0.35, Color(Pal.WATER, 0.45))
			var bud: float = float(cell["bud"])
			if bud >= 0.0:
				var br: float = rad * (0.25 + 0.6 * bud)
				_ellipse(pos + fw * (length * 0.5 + br * 0.8), Vector2(br, br * 0.9), dir, base.lightened(0.05), ln, lw)
		"alga_biflagelada":
			var rad2: float = width * 0.5
			if dormant:
				draw_circle(pos, rad2 * 1.05, Color("#4E6B3A"))
				draw_arc(pos, rad2 * 1.05, 0, TAU, 28, Color("#2C3D22"), lw * 3.0, true)
				return
			_flagellum(pos + fw * length * 0.45 + side * rad2 * 0.2, (fw + side * 0.9).normalized(), length * 1.2, float(cell["phase"]), moving, lw)
			_flagellum(pos + fw * length * 0.45 - side * rad2 * 0.2, (fw - side * 0.9).normalized(), length * 1.2, float(cell["phase"]) + PI, moving, lw)
			_ellipse(pos, Vector2(length * 0.5, rad2), dir, Color("#E7F0D8"), ln, lw)
			draw_arc(pos - fw * length * 0.05, rad2 * 0.75, dir + PI * 0.35, dir + PI * 1.65, 20, base, rad2 * 0.45, true)
			draw_circle(pos + side * rad2 * 0.55 + fw * length * 0.1, maxf(2.0, rad2 * 0.12), Color("#C8452F"))
		_:
			draw_circle(pos, maxf(4.0, width * 0.5), base)
			draw_arc(pos, maxf(4.0, width * 0.5), 0, TAU, 20, ln, lw, true)


func _flagellum(from: Vector2, dir: Vector2, length: float, phase: float, moving: bool, lw: float, alpha: float = 0.85) -> void:
	var side: Vector2 = Vector2(-dir.y, dir.x)
	var pts: PackedVector2Array = PackedVector2Array()
	var ph: float = phase if moving else 0.0
	for i: int in 13:
		var t: float = float(i) / 12.0
		pts.append(from + dir * t * length + side * sin(t * TAU * 1.5 - ph) * length * 0.08 * t)
	draw_polyline(pts, Color(Pal.LINE, alpha), maxf(1.0, lw), true)


func _ellipse(pos: Vector2, radii: Vector2, rot: float, fill: Color, ln: Color, lw: float) -> void:
	var pts: PackedVector2Array = PackedVector2Array()
	for i: int in 28:
		var a: float = TAU * float(i) / 28.0
		pts.append(pos + Vector2(cos(a) * radii.x, sin(a) * radii.y).rotated(rot))
	draw_colored_polygon(pts, fill)
	pts.append(pts[0])
	draw_polyline(pts, ln, lw, true)


func _draw_labels(at: Vector2, ppu: float) -> void:
	var font: Font = get_theme_default_font()
	var items: Array = []
	var dormant: bool = plate.dormant or plate.spore_h > 0.0
	match str(sp["arte"]["forma"]):
		"bacilo":
			items = ["Pared celular (Gram+)", "Flagelos perítricos"] if not dormant else ["Endospora", "Pared celular"]
		"vibrio":
			items = ["Forma de coma", "Flagelos polares"]
		"levadura":
			items = ["Gema (brote)", "Vacuola"] if not dormant else ["Asca", "Ascosporas (4)"]
		"alga_biflagelada":
			items = ["Cloroplasto", "Estigma", "2 flagelos"] if not dormant else ["Cigospora (pared gruesa)"]
	var y: float = -float(items.size() - 1) * 30.0
	var len_px: float = float(sp["arte"]["largo_um"]) * ppu
	for it_v: Variant in items:
		var it: String = str(it_v)
		var anchor: Vector2 = at + Vector2(len_px * 0.2, y * 0.2)
		var text_pos: Vector2 = at + Vector2(len_px * 0.6 + 80.0, y - 10.0)
		draw_line(anchor, text_pos + Vector2(-8, -10), Color(Pal.TEXT, 0.8), 2.0, true)
		draw_string(font, text_pos + Vector2(1, 1), tr(it), HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(1, 1, 1, 0.8))
		draw_string(font, text_pos, tr(it), HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Pal.TEXT)
		y += 60.0
