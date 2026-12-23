class_name MicroscopeView
extends Control
## Vista al microscopio (ilustración, no micrografía). Tamaños en µm aprox.
## Solo las especies móviles nadan; las inmóviles responden con brotes o burbujas.

signal phototaxis_seconds(s: float)
signal touched
signal count_changed(tapped: int)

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
var light: String = "blanca"  ## blanca, oscuro, azul, verde (fluorescencia)
var stain: String = ""  ## "", gram, esporas (solo con luz blanca)
var circular: bool = true  ## false = cuadro completo, para el modo foto
var show_info: bool = true  ## textos y barra de escala
var pan: Vector2 = Vector2.ZERO
var counting: bool = false
var count_cells: Array = []  ## {pos (disco unidad), dir, in, hit}
var show_labels: bool = true


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	if custom_minimum_size == Vector2.ZERO:
		custom_minimum_size = Vector2(0, 830)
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
	# El mundo es más grande que el campo a 40x: así no se nota que se repite.
	world_um = 110.0
	var gap: float = length * (3.3 - 0.32 * float(p.stage))
	var n: int = clampi(int(world_um * world_um / (gap * gap)), 10, 150)
	for i: int in n:
		cells.append({
			"pos": Vector2(rng.randf_range(0, world_um), rng.randf_range(0, world_um)),
			"dir": rng.randf_range(0, TAU),
			"run": rng.randf_range(0.5, 2.0),
			"phase": rng.randf_range(0, TAU),
			"bud": rng.randf_range(0.0, 0.9) if rng.randf() < 0.6 else -1.0,
			"len": length * rng.randf_range(0.85, 1.15),
			"vit": rng.randf(),
		})


func _ppu() -> float:
	return (_view_r() * 2.0) / (FIELD_K / zoom)


func _view_r() -> float:
	if not circular:
		return size.length() * 0.5
	return minf(size.x, size.y) * 0.5 - 34.0


## Parte de células muertas: crece con los desechos y con la latencia.
func dead_fraction() -> float:
	if plate == null:
		return 0.0
	return clampf(0.03 + plate.waste * 0.003 + (0.08 if plate.dormant else 0.0), 0.0, 0.5)


func _is_dead(cell: Dictionary) -> bool:
	return float(cell.get("vit", 1.0)) < dead_fraction()


## Gram positivas (y levaduras) quedan moradas; Gram negativas, rosas.
func gram_kind() -> String:
	var g: String = str(sp.get("grupo", ""))
	if g.contains("Gram+"):
		return "pos"
	if g.contains("Gram"):
		return "neg"
	return "pos" if str(sp["arte"]["forma"]) == "levadura" else ""


# ---------------------------------------------------------------- conteo

const COUNT_HALF: float = 0.46  ## medio lado del cuadro, en radios del campo


func start_count() -> void:
	counting = true
	count_cells.clear()
	if plate == null:
		return
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.randomize()
	var n: int = clampi(int(round(22.0 + plate.d * 1.6 + rng.randf_range(-4.0, 6.0))), 18, 60)
	var side_limit: float = COUNT_HALF
	for i: int in n:
		# Espiral de girasol con ruido: reparto parejo, sin encimar células.
		var rr: float = sqrt((float(i) + 0.5) / float(n)) * 0.93
		var a: float = float(i) * 2.39996 + rng.randf_range(-0.25, 0.25)
		var pos: Vector2 = Vector2(cos(a), sin(a)) * clampf(rr + rng.randf_range(-0.03, 0.03), 0.0, 0.93)
		# Nadie queda justo sobre la línea del cuadro.
		for ax: int in 2:
			var d_edge: float = absf(pos[ax]) - side_limit
			if absf(d_edge) < 0.035:
				pos[ax] = signf(pos[ax]) * (side_limit + (0.05 if d_edge > 0.0 else -0.05))
		count_cells.append({"pos": pos, "dir": rng.randf_range(0, TAU), "hit": false,
			"in": absf(pos.x) < side_limit and absf(pos.y) < side_limit,
			"len": float(sp["arte"]["largo_um"]), "phase": 0.0, "bud": -1.0, "vit": rng.randf()})
	count_changed.emit(0)
	queue_redraw()


func stop_count() -> void:
	counting = false
	count_cells.clear()
	queue_redraw()


func count_tapped() -> int:
	return count_cells.filter(func(c: Dictionary) -> bool: return bool(c["hit"])).size()


func count_real_in() -> int:
	return count_cells.filter(func(c: Dictionary) -> bool: return bool(c["in"])).size()


## Cuántas veces cabe el cuadro en el campo circular.
func count_factor() -> float:
	return PI / pow(COUNT_HALF * 2.0, 2.0)


func _tap_count(at: Vector2) -> void:
	var c: Vector2 = size * 0.5
	var r: float = _view_r()
	var best: int = -1
	var best_d: float = 56.0
	for i: int in count_cells.size():
		var cc: Dictionary = count_cells[i]
		if not bool(cc["in"]):
			continue
		var d: float = (c + (cc["pos"] as Vector2) * r).distance_to(at)
		if d < best_d:
			best_d = d
			best = i
	if best >= 0:
		count_cells[best]["hit"] = not bool(count_cells[best]["hit"])
		count_changed.emit(count_tapped())
		queue_redraw()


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
	if not is_visible_in_tree() or plate == null or counting:
		return
	time += delta
	var target_um: Vector2 = _screen_to_um(touch_pos)
	var forma: String = str(sp["arte"]["forma"])
	if _moving() and stain == "":
		var spd: float = _speed()
		for cell: Dictionary in cells:
			if _is_dead(cell):
				continue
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
		if counting:
			if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
				_tap_count(mb.position)
			accept_event()
			return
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


## Colores según la luz y la tinción elegidas.
func _look() -> Dictionary:
	match light:
		"oscuro":
			return {"bg": Color("#0D1513"), "dark": true}
		"azul":
			return {"bg": Color("#060A12"), "dark": true}
		"verde":
			return {"bg": Color("#0D0907"), "dark": true}
	if stain == "gram":
		return {"bg": Color("#F7F2EC"), "dark": false}
	if stain == "esporas":
		return {"bg": Color("#F7F0EE"), "dark": false}
	return {"bg": Color("#F6F1E4"), "dark": false}


func _draw() -> void:
	var c: Vector2 = size * 0.5
	var r: float = _view_r()
	if r < 20.0:
		return  # aún sin tamaño: primer cuadro antes de acomodarse
	var look: Dictionary = _look()
	var field: Color = look["bg"]
	if plate != null and plate.in_fridge and light == "blanca":
		field = field.lerp(Color("#D3E7F1"), 0.5)
	draw_rect(Rect2(Vector2.ZERO, size), field)
	if plate == null:
		if circular:
			_draw_eyepiece(c, r)
		return
	var ppu: float = _ppu()
	if counting:
		_draw_count(c, r)
	elif zoom < 12.0:
		_draw_colony_edge(c, r)
	else:
		_draw_field(c, r, ppu)
	for bb: Dictionary in bubbles:
		var t01: float = float(bb["age"]) / 2.2
		draw_arc(bb["pos"] as Vector2, 10.0 + 18.0 * t01, 0, TAU, 16, Color(Pal.LINE, 0.8 * (1.0 - t01)), 3.0, true)
	if touching and not counting:
		var photo: bool = bool(sp["luz"]["fotosintetico"])
		var col: Color = Color(1.0, 0.95, 0.55, 0.35) if photo else Color(0.55, 0.8, 0.85, 0.35)
		draw_circle(touch_pos, 60.0, col)
	if show_info and not counting:
		_draw_scale_bar(c, r, ppu)
	if circular:
		_draw_eyepiece(c, r)
	if show_info:
		var font: Font = get_theme_default_font()
		draw_string(font, Vector2(28, 50), tr("Ilustración"), HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color("#E9E2D3"))
		draw_string(font, Vector2(size.x - 160, 50), "%dx" % int(round(zoom)), HORIZONTAL_ALIGNMENT_RIGHT, 132, 32, Color("#E9E2D3"))


func _draw_field(c: Vector2, r: float, ppu: float) -> void:
	var tiles: int = int(ceil((r * 2.0 / ppu) / world_um)) + 1
	var world_px: float = world_um * ppu
	var shift: Vector2 = Vector2(fposmod(pan.x, world_px), fposmod(pan.y, world_px))
	var origin: Vector2 = c - Vector2(world_um, world_um) * 0.5 * ppu + shift
	var label_cell: Vector2 = Vector2(-1, -1)
	var label_spore: bool = false
	var best: float = INF
	for tx: int in range(-tiles - 1, tiles + 1):
		for ty: int in range(-tiles - 1, tiles + 1):
			var off: Vector2 = Vector2(tx, ty) * world_px
			for cell: Dictionary in cells:
				var at: Vector2 = origin + off + (cell["pos"] as Vector2) * ppu
				var m: float = float(cell["len"]) * ppu
				if circular and at.distance_to(c) > r + m:
					continue
				if at.x < -m or at.y < -m or at.x > size.x + m or at.y > size.y + m:
					continue
				_draw_cell(at, cell, ppu)
				var dd: float = at.distance_to(c + Vector2(-r * 0.2, -r * 0.1))
				if stain == "esporas" and _has_spore(cell):
					dd -= 10000.0  # la etiqueta señala una célula con espora, si la hay
				if dd < best and not _is_dead(cell) and at.distance_to(c) < r * 0.8:
					best = dd
					label_cell = at
					label_spore = _has_spore(cell)
	if show_labels and show_info and label_cell.x >= 0.0:
		_draw_labels(label_cell, ppu, label_spore)


func _draw_count(c: Vector2, r: float) -> void:
	# En el conteo las células se dibujan a un tamaño cómodo para el dedo.
	var k: float = 46.0 / float(sp["arte"]["largo_um"])
	for cc: Dictionary in count_cells:
		_draw_cell(c + (cc["pos"] as Vector2) * r, cc, k)
	var h: float = r * COUNT_HALF
	var sq: Rect2 = Rect2(c - Vector2(h, h), Vector2(h, h) * 2.0)
	draw_rect(sq, Color(Pal.AMBER, 0.10))
	var line_col: Color = Pal.LINE if not bool(_look()["dark"]) else Color("#C9D3D0")
	for i: int in 4:
		var t: float = -h + h * 2.0 * float(i) / 3.0
		draw_dashed_line(c + Vector2(t, -h), c + Vector2(t, h), line_col, 4.0 if i in [0, 3] else 2.5, 12.0)
		draw_dashed_line(c + Vector2(-h, t), c + Vector2(h, t), line_col, 4.0 if i in [0, 3] else 2.5, 12.0)
	for cc: Dictionary in count_cells:
		if bool(cc["hit"]):
			draw_arc(c + (cc["pos"] as Vector2) * r, 32.0, 0, TAU, 32, Color("#D8923E"), 6.0, true)


## Tapa todo lo que queda fuera del ocular: nada puede asomarse del círculo.
func _draw_eyepiece(c: Vector2, r: float) -> void:
	var outer: float = size.length()
	var seg: int = 96
	for i: int in seg:
		var a0: float = TAU * float(i) / float(seg)
		var a1: float = TAU * float(i + 1) / float(seg) + 0.004
		var d0: Vector2 = Vector2(cos(a0), sin(a0))
		var d1: Vector2 = Vector2(cos(a1), sin(a1))
		draw_colored_polygon(PackedVector2Array([c + d0 * r, c + d1 * r, c + d1 * outer, c + d0 * outer]), Color("#1E2A27"))
	draw_arc(c, r + 13.0, 0, TAU, 128, Color("#C49D6C"), 28.0, true)
	draw_arc(c, r, 0, TAU, 128, Pal.LINE, 4.0, true)
	draw_arc(c, r + 27.0, 0, TAU, 128, Pal.LINE, 4.0, true)


func _draw_scale_bar(c: Vector2, r: float, ppu: float) -> void:
	var options: Array[float] = [1.0, 2.0, 5.0, 10.0, 20.0, 50.0, 100.0, 200.0, 500.0, 1000.0]
	var um: float = options[0]
	for o: float in options:
		if o * ppu <= 260.0:
			um = o
	var w: float = um * ppu
	var p0: Vector2 = c + Vector2(-w * 0.5, r * 0.86)
	var ink: Color = Color("#E9E2D3") if bool(_look()["dark"]) else Pal.TEXT
	var font: Font = get_theme_default_font()
	var tw: float = maxf(w, font.get_string_size("%s µm (aprox.)" % Pal.num(um, 0), HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x)
	draw_style_box(Pal.box(Color(_look()["bg"] as Color, 0.85), Color(0, 0, 0, 0), 0, 14, 0), Rect2(p0 + Vector2(-14, -46), Vector2(tw + 28.0, 62)))
	draw_line(p0, p0 + Vector2(w, 0), ink, 8.0)
	draw_string(font, p0 + Vector2(0, -16), "%s µm (aprox.)" % Pal.num(um, 0), HORIZONTAL_ALIGNMENT_LEFT, -1, 26, ink)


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
	var ink: Color = Pal.TEXT
	if light == "oscuro":
		base = Color("#3B4A46")
		ink = Color("#E9E2D3")
	elif light in ["azul", "verde"]:
		base = Color("#5A1F24") if bool(sp["luz"]["fotosintetico"]) and light == "azul" else (Color("#1F5B3A") if light == "azul" else Color("#3A1512"))
		ink = Color("#E9E2D3")
	elif stain == "gram" and gram_kind() != "":
		base = Color("#8E6BB8") if gram_kind() == "pos" else Color("#E59AB0")
	elif stain == "esporas":
		base = Color("#E9A9B4")
	draw_colored_polygon(pts, Color(base.darkened(0.08), 0.95))
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = plate.rng_seed
	for i: int in 260:
		var p: Vector2 = c + Vector2(rng.randf_range(-r, r), rng.randf_range(-r, r))
		if p.x < edge_x and p.distance_to(c) < r:
			draw_circle(p, 2.0, base.darkened(0.35) if light == "blanca" else base.lightened(0.35))
	var font: Font = get_theme_default_font()
	draw_string(font, Vector2(edge_x + 24, c.y), tr("Borde de la colonia"), HORIZONTAL_ALIGNMENT_LEFT, -1, 30, ink)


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
	var moving: bool = _moving() and stain == "" and not counting
	var dead: bool = _is_dead(cell)
	var photo_sp: bool = bool(sp["luz"]["fotosintetico"])
	var fluo: bool = light == "azul" or light == "verde"
	var halo: Color = Color(0, 0, 0, 0)
	var flag_col: Color = Pal.LINE
	if light == "oscuro":
		ln = Color("#E6FBF5") if not dead else Color("#7F8F8A")
		flag_col = Color("#CFF3EA")
		base = Color("#22312D")
	elif light == "azul":
		# Vivas en verde; la clorofila devuelve luz roja; las muertas casi no se ven.
		if photo_sp:
			base = Color("#2A0E12")
			ln = Color("#FF7A7A") if not dead else Color("#3A2A2C")
			halo = Color(1.0, 0.35, 0.35, 0.16) if not dead else halo
		else:
			base = Color("#4FE08A") if not dead else Color("#14251C")
			ln = Color("#A9FFCB") if not dead else Color("#20382B")
			halo = Color(0.35, 1.0, 0.6, 0.16) if not dead else halo
	elif light == "verde":
		# Solo brillan las muertas: el colorante rojo no entra en las vivas.
		base = Color("#FF5A46") if dead else Color("#1C1310")
		ln = Color("#FFB0A2") if dead else Color("#2B1E19")
		halo = Color(1.0, 0.35, 0.25, 0.2) if dead else halo
	elif stain == "gram" and gram_kind() != "":
		base = Color("#7E5AA8") if gram_kind() == "pos" else Color("#E7899F")
		ln = Color("#4B3270") if gram_kind() == "pos" else Color("#9C4A60")
	elif stain == "esporas":
		base = Color("#EC9FAE")
		ln = Color("#A05066")
	elif dead:
		base = base.lerp(Color("#B9B4AA"), 0.6)
	if halo.a > 0.0:
		for k: int in 3:
			draw_circle(pos, length * (0.5 + 0.22 * float(k)) + 6.0, halo)
	var show_flag: bool = stain == "" and not fluo and not counting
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
			if bool(sp["movil"]) and not dormant and show_flag and not dead:
				if forma == "vibrio":
					_flagellum(pos - fw * length * 0.5, -fw, length * 1.1, float(cell["phase"]), moving, lw, 0.85, flag_col)
				else:
					for k: int in 4:
						var t2: float = (float(k) / 3.0) - 0.5
						var basep: Vector2 = pos + fw * t2 * (length - width) + side * width * 0.5 * (1.0 if k % 2 == 0 else -1.0)
						var outd: Vector2 = (side * (1.0 if k % 2 == 0 else -1.0) - fw * 0.8).normalized()
						_flagellum(basep, outd, length * 0.6, float(cell["phase"]) + float(k), moving, lw * (0.5 if light != "oscuro" else 0.8), 0.45 if light != "oscuro" else 0.9, flag_col)
			draw_polyline(pts, ln, width + lw * 2.0, true)
			for tip: Vector2 in [pts[0], pts[seg]]:
				draw_circle(tip, width * 0.5 + lw, ln)
			var body: Color = base
			if light == "blanca" and stain == "":
				body = base.darkened(0.12) if not dormant else base.lerp(Color("#C9C4BA"), 0.5)
			draw_polyline(pts, body, width, true)
			for p: Vector2 in [pts[0], pts[seg]]:
				draw_circle(p, width * 0.5, body)
			if _has_spore(cell):
				var sp_at: Vector2 = pos if dormant else pos + fw * (length - width) * 0.32
				draw_circle(sp_at, width * 0.38, Color("#3FA67C") if stain == "esporas" else (Color("#FFFDF5") if not fluo else base.darkened(0.3)))
				draw_arc(sp_at, width * 0.38, 0, TAU, 14, ln, lw, true)
			elif str(sp["id"]) == "a_fischeri" and plate.stage >= 4 and not dormant and light != "verde" and stain == "":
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
			if show_flag and not dead:
				_flagellum(pos + fw * length * 0.45 + side * rad2 * 0.2, (fw + side * 0.9).normalized(), length * 1.2, float(cell["phase"]), moving, lw, 0.85, flag_col)
				_flagellum(pos + fw * length * 0.45 - side * rad2 * 0.2, (fw - side * 0.9).normalized(), length * 1.2, float(cell["phase"]) + PI, moving, lw, 0.85, flag_col)
			var plain: bool = light == "blanca"
			_ellipse(pos, Vector2(length * 0.5, rad2), dir, Color("#E7F0D8") if plain else base, ln, lw)
			var chloro: Color = Color(str(sp["arte"]["color"]))
			if light == "oscuro":
				chloro = Color("#7FBF7A")
			elif light == "azul":
				chloro = Color("#FF6B6B") if not dead else Color("#33191C")
			elif light == "verde":
				chloro = base.lightened(0.05)
			draw_arc(pos - fw * length * 0.05, rad2 * 0.75, dir + PI * 0.35, dir + PI * 1.65, 20, chloro, rad2 * 0.45, true)
			if not fluo:
				draw_circle(pos + side * rad2 * 0.55 + fw * length * 0.1, maxf(2.0, rad2 * 0.12), Color("#C8452F"))
		_:
			draw_circle(pos, maxf(4.0, width * 0.5), base)
			draw_arc(pos, maxf(4.0, width * 0.5), 0, TAU, 20, ln, lw, true)


func _flagellum(from: Vector2, dir: Vector2, length: float, phase: float, moving: bool, lw: float, alpha: float = 0.85, col: Color = Pal.LINE) -> void:
	var side: Vector2 = Vector2(-dir.y, dir.x)
	var pts: PackedVector2Array = PackedVector2Array()
	var ph: float = phase if moving else 0.0
	for i: int in 13:
		var t: float = float(i) / 12.0
		pts.append(from + dir * t * length + side * sin(t * TAU * 1.5 - ph) * length * 0.08 * t)
	draw_polyline(pts, Color(col, alpha), maxf(1.0, lw), true)


func _ellipse(pos: Vector2, radii: Vector2, rot: float, fill: Color, ln: Color, lw: float) -> void:
	var pts: PackedVector2Array = PackedVector2Array()
	for i: int in 28:
		var a: float = TAU * float(i) / 28.0
		pts.append(pos + Vector2(cos(a) * radii.x, sin(a) * radii.y).rotated(rot))
	draw_colored_polygon(pts, fill)
	pts.append(pts[0])
	draw_polyline(pts, ln, lw, true)


## Endosporas de B. subtilis: todas las células si está dormida; con estrés o hambre, solo algunas.
func _has_spore(cell: Dictionary) -> bool:
	if str(sp["id"]) != "b_subtilis":
		return false
	if plate.dormant or plate.spore_h > 0.0:
		return true
	return (plate.stress_h > 0.0 or plate.nutrients < 40.0) and float(cell.get("vit", 0.0)) > 0.72


func _spore_label(has_spore: bool, dormant: bool) -> String:
	match str(sp["id"]):
		"b_subtilis":
			return "Endospora (verde)" if has_spore else "Sin esporas por ahora"
		"s_cerevisiae":
			return "Ascosporas (4)" if dormant else "Sin esporas por ahora"
	return "No forma endosporas"


func _draw_labels(at: Vector2, ppu: float, has_spore: bool = false) -> void:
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
	if light in ["azul", "verde"]:
		return
	if stain == "esporas":
		items = [_spore_label(has_spore, dormant)]
	elif stain != "":
		items = [items[0]]
	var y: float = -float(items.size() - 1) * 30.0
	var len_px: float = float(sp["arte"]["largo_um"]) * ppu
	for it_v: Variant in items:
		var it: String = str(it_v)
		var anchor: Vector2 = at + Vector2(len_px * 0.2, y * 0.2)
		var text_pos: Vector2 = at + Vector2(len_px * 0.6 + 80.0, y - 10.0)
		var dark_bg: bool = bool(_look()["dark"])
		var tw: float = font.get_string_size(tr(it), HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
		var limit: float = size.x - 60.0
		if circular:
			limit = size.x * 0.5 + minf(size.x, size.y) * 0.5 - 60.0
		var line_end: Vector2 = text_pos + Vector2(-8, -10)
		if text_pos.x + tw + 14.0 > limit:  # no cabe a la derecha: pasa a la izquierda
			text_pos.x = at.x - len_px * 0.6 - 80.0 - tw
			anchor.x = at.x - len_px * 0.2
			line_end = text_pos + Vector2(tw + 8.0, -10)
		draw_line(anchor, line_end, Color("#E9E2D3") if dark_bg else Color(Pal.TEXT, 0.8), 2.0, true)
		draw_style_box(Pal.box(Pal.CARD, Pal.LINE, 2, 14, 0), Rect2(text_pos + Vector2(-14, -34), Vector2(tw + 28.0, 48)))
		draw_string(font, text_pos, tr(it), HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Pal.TEXT)
		y += 60.0
