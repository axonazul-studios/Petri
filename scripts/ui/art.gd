class_name Art
extends RefCounted
## Texturas de res://arte y su lugar en la escena del laboratorio (lienzo de diseño 390 × 420).

const DESIGN_W: float = 390.0
const DESIGN_H: float = 420.0

## Rectángulos [x, y, ancho, alto] que devolvió la exportación de cada objeto.
const POS: Dictionary = {
	"esc_fondo": Rect2(0, 0, 390, 420),
	"esc_archivo": Rect2(0, 0, 390, 420),
	"esc_corcho": Rect2(279.5, 27.44, 75.11, 67.17),
	"esc_repisa": Rect2(11.56, 55.97, 109.06, 51.64),
	"esc_ventana": Rect2(127.47, 11.56, 135.06, 115.19),
	"esc_microscopio": Rect2(18.06, 152.96, 109.37, 145.48),
	"esc_incubadora": Rect2(258.97, 143.93, 118.13, 159.15),
	"esc_pedestal": Rect2(129.28, 258.56, 97.14, 46.94),
	"esc_repisa_equipo": Rect2(105.44, 107.25, 277.33, 21.67),
	"eq_refrigerador": Rect2(13.99, 148.06, 95.92, 149.86),
	"eq_agitador": Rect2(116.01, 220.5, 74.03, 77.41),
	"eq_campana": Rect2(202.0, 132.03, 176.04, 165.89),
	"eq_lampara": Rect2(25.95, 39.95, 69.06, 87.12),
	"eq_dosificador": Rect2(118.04, 44.01, 62.07, 67.93),
	"eq_bomba": Rect2(190.71, 65.9, 80.12, 46.04),
	"eq_camara": Rect2(292.05, 58.0, 77.86, 53.94),
	"eqx_refrigerador": Rect2(11.56, 147.33, 101.11, 151.31),
	"eqx_agitador": Rect2(111.22, 219.56, 83.42, 79.08),
	"eqx_campana": Rect2(199.33, 129.28, 181.28, 169.36),
	"eqx_lampara": Rect2(19.5, 33.58, 79.08, 97.14),
	"eqx_dosificador": Rect2(113.39, 43.33, 71.14, 69.33),
	"eqx_bomba": Rect2(189.22, 49.47, 85.22, 63.19),
	"eqx_camara": Rect2(287.44, 51.28, 87.03, 61.39),
}


static var _cache: Dictionary = {}


## Se guarda la referencia: un dibujo hecho en _draw() no la conserva y saldría en blanco.
static func tex(id: String) -> Texture2D:
	if not _cache.has(id):
		var path: String = "res://arte/%s.png" % id
		_cache[id] = load(path) as Texture2D if id != "" and ResourceLoader.exists(path) else null
	return _cache[id]


static func img(id: String, px: float) -> TextureRect:
	var t: TextureRect = TextureRect.new()
	t.texture = tex(id)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(px, px)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


## Mascota de una especie con su ánimo encima ("", "frio", "calor", "feliz", "hambre", "duda", "zzz").
static func mascot(species_id: String, mood: String, px: float) -> Control:
	var box: Control = Control.new()
	box.custom_minimum_size = Vector2(px, px * 0.94)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var layers: Array = [["ani_sombra", 1.0], ["mas_" + species_id, 1.18]]
	if mood != "":
		layers.append(["ani_" + mood, 1.0])
	for l: Array in layers:
		var t: TextureRect = img(str(l[0]), 0)
		box.add_child(t)
		t.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		if str(l[0]).begins_with("mas_"):
			# La mascota ocupa casi todo el cuadro; el ánimo se dibuja alrededor.
			var grow: float = px * (float(l[1]) - 1.0) * 0.5
			t.offset_left = -grow
			t.offset_right = grow
			t.offset_top = -grow + px * 0.045
			t.offset_bottom = grow + px * 0.045
	return box


static func locked_mascot(species_id: String, px: float) -> TextureRect:
	var t: TextureRect = img("mas_" + species_id, px)
	t.modulate = Color(0.45, 0.5, 0.48, 0.28)
	return t
