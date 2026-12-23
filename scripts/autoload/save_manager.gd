extends Node
## Guardado JSON versionado en user:// con migraciones.

const PATH: String = "user://petri_save.json"
const VERSION: int = 2
const AUTOSAVE_S: float = 20.0

var _timer: float = 0.0
var _pending: float = -1.0
var disabled: bool = false  ## modo demostración/capturas: no toca el guardado real


func _process(delta: float) -> void:
	_timer += delta
	if _pending > 0.0:
		_pending -= delta
		if _pending <= 0.0:
			save_game()
	if _timer >= AUTOSAVE_S:
		_timer = 0.0
		if GameState.dirty:
			save_game()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST \
			or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		save_game()


## Guarda un segundo después de la última acción (varios toques seguidos = un solo guardado).
func request_save() -> void:
	_pending = 1.0


func save_game() -> void:
	if disabled:
		return
	var data: Dictionary = GameState.to_dict()
	data["version"] = VERSION
	data["saved_unix"] = Time.get_unix_time_from_system()
	var tmp: String = PATH + ".tmp"
	var f: FileAccess = FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_error("No se pudo guardar: %s" % FileAccess.get_open_error())
		return
	f.store_string(JSON.stringify(data))
	f.close()
	DirAccess.rename_absolute(tmp, PATH)
	GameState.dirty = false


func load_game() -> bool:
	if disabled:
		return false
	if not FileAccess.file_exists(PATH):
		return false
	var f: FileAccess = FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		return false
	var data: Variant = JSON.parse_string(f.get_as_text())
	if not data is Dictionary:
		push_error("Guardado dañado; se empieza de nuevo.")
		return false
	var d: Dictionary = _migrate(data)
	GameState.from_dict(d)
	return true


func _migrate(d: Dictionary) -> Dictionary:
	var v: int = int(d.get("version", 0))
	if v < 1:
		d["version"] = 1
	if v < 2:
		_migrate_to_2(d)
		d["version"] = 2
	return d


## 0.1.x guardaba una sola placa en "plate". En la 0.2 hay una lista y un pedestal.
func _migrate_to_2(d: Dictionary) -> void:
	var list: Array = []
	if d.get("plate") is Dictionary:
		var p: Dictionary = d["plate"]
		p["uid"] = 1
		p["slot"] = 0
		list.append(p)
		d["pedestal_uid"] = 1
		d["observed_uid"] = 1
		d["lab_h"] = float(p.get("t_h", 0.0))
		d["lab_day"] = int(floor(float(p.get("t_h", 0.0)) / 24.0))
		d["reached_stage3"] = int(p.get("stage", 1)) >= 3
	d.erase("plate")
	d["plates"] = list
	d["next_uid"] = list.size() + 1
	if not (d.get("bank", []) as Array).is_empty():
		d["reached_stage3"] = true


func delete_save() -> void:
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)
