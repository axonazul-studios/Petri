class_name PhotoStore
extends RefCounted
## Guarda las fotos del microscopio en user://fotos y las lee de vuelta.

const DIR: String = "user://fotos"

static var _cache: Dictionary = {}


static func save(img: Image, caption: String, p: PlateState) -> Dictionary:
	if img == null or img.is_empty():
		return {}
	DirAccess.make_dir_recursive_absolute(DIR)
	var file: String = "foto_%d_%d.png" % [int(Time.get_unix_time_from_system()), Time.get_ticks_msec() % 100000]
	if img.save_png(DIR + "/" + file) != OK:
		return {}
	return {"archivo": file, "texto": caption, "placa": p.pet_name, "especie": p.species_id, "fecha": Time.get_date_string_from_system()}


static func texture(file: String) -> Texture2D:
	if _cache.has(file):
		return _cache[file]
	var path: String = DIR + "/" + file.get_file()
	if not FileAccess.file_exists(path):
		return null
	var img: Image = Image.load_from_file(path)
	if img == null or img.is_empty():
		return null
	img.generate_mipmaps()
	var t: ImageTexture = ImageTexture.create_from_image(img)
	_cache[file] = t
	return t


static func remove(file: String) -> void:
	_cache.erase(file)
	var path: String = DIR + "/" + file.get_file()
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)


static func remove_all() -> void:
	_cache.clear()
	for f: String in DirAccess.get_files_at(DIR) if DirAccess.dir_exists_absolute(DIR) else PackedStringArray():
		DirAccess.remove_absolute(DIR + "/" + f)
