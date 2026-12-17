extends Node
## Guardado y carga de partidas. No conoce el contenido de cada sistema: cada autoload se
## registra con register_section() y aporta save_data() / load_data(data) (y, si quiere,
## save_summary() para la ficha del hueco). Cargar y empezar de cero son lo mismo:
## load_data({}) deja un sistema en sus valores por defecto.
## Los datos se cargan en el orden de registro (el de Autoloads): BonusManager va después
## de Wallet y DayCycle porque se sanea contra ellos.
## Todo archivo que escribe va firmado (FileSignature); al cargar una partida, TrustedTime
## sabe si su firma era válida. La hora de guardado sale de TrustedTime.

signal saved(slot: int)
signal save_failed(slot: int)
## Se emite al terminar de cargar o de empezar una partida: cada sistema refresca lo suyo.
signal game_loaded
## Se pidió cerrar la ventana (X). main.gd decide si guardar o preguntar antes de salir.
signal quit_requested
## Cambió algún hueco (se guardó o se borró): las listas visibles se actualizan.
signal slots_changed
## Se creó o se borró una partida de un hueco real (las estadísticas globales lo cuentan).
signal game_created(slot: int)
signal game_deleted(slot: int)


const FORMAT_VERSION: int = 1
const SAVE_DIR: String = "user://saves"
const BACKUP_SUFFIX: String = ".bak"
const TEMP_SUFFIX: String = ".tmp"
## Cantidad de huecos de partida (los muestra la pantalla Partidas).
const SLOT_COUNT: int = 3
## Hueco que usan las teclas de depuración L y B de DebugTools.
const DEBUG_SLOT: int = 1
const DEFAULT_AUTOSAVE_SECONDS: float = 60.0

## Segundos entre autoguardados. 0 = solo guardado manual (lo asigna Settings).
var autosave_seconds: float = DEFAULT_AUTOSAVE_SECONDS
## Hueco de la partida en curso; 0 = no hay partida en curso (no se guarda nada).
var current_slot: int = 0

var _sections: Dictionary = {}
var _since_save: float = 0.0
## Texto del estado en el último guardado de la partida en curso (para detectar cambios).
var _last_saved_text: String = ""
## Hora de guardado de la partida que se cargó (0 si es nueva). La usa el progreso offline.
var _loaded_saved_at: int = 0


func _ready() -> void:
	# El cierre de la ventana lo gestiona main.gd (puede preguntar si guardar).
	get_tree().auto_accept_quit = false
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	# GameFlow y DayCycle se crean después de este autoload: se conectan ya con todo listo.
	_connect_game_signals.call_deferred()


func _process(delta: float) -> void:
	# Con el árbol pausado este _process no corre, así que solo cuenta tiempo jugando.
	if current_slot == 0 or autosave_seconds <= 0.0:
		return
	_since_save += delta
	if _since_save >= autosave_seconds:
		save_current()


func _notification(what: int) -> void:
	if what != NOTIFICATION_WM_CLOSE_REQUEST:
		return
	# Sin nadie escuchando, se guarda (si es automático) y se cierra aquí mismo.
	if quit_requested.get_connections().is_empty():
		save_if_automatic()
		get_tree().quit()
	else:
		quit_requested.emit()


## Un sistema se da de alta con un nombre único. Debe tener save_data() y load_data(data).
func register_section(key: StringName, section: Object) -> void:
	if not (section.has_method("save_data") and section.has_method("load_data")):
		push_error("SaveManager: la sección '%s' no tiene save_data() y load_data()" % key)
		return
	_sections[key] = section


func slot_path(slot: int) -> String:
	return "%s/slot_%d.json" % [SAVE_DIR, slot]


func slot_exists(slot: int) -> bool:
	return FileAccess.file_exists(slot_path(slot)) \
			or FileAccess.file_exists(slot_path(slot) + BACKUP_SUFFIX)


## Empieza una partida nueva en un hueco: todo a valores por defecto, y se guarda ya.
func new_game(slot: int) -> void:
	start_unsaved_game()
	claim_slot(slot)


## Partida nueva sin hueco todavía (la del tutorial): no se guarda nada hasta claim_slot().
func start_unsaved_game() -> void:
	close_game()
	_loaded_saved_at = 0
	apply_systems({})


## La partida en curso pasa a ocupar un hueco: se guarda ya y cuenta como creada.
func claim_slot(slot: int) -> void:
	current_slot = slot
	save_current()
	game_created.emit(slot)


## Primer hueco libre (1 a SLOT_COUNT); 0 si están todos ocupados.
func get_first_empty_slot() -> int:
	for slot: int in range(1, SLOT_COUNT + 1):
		if not slot_exists(slot):
			return slot
	return 0


## Carga un hueco (el principal o, si está dañado, el respaldo). false si no se pudo.
func load_slot(slot: int) -> bool:
	var data: Dictionary = _read_slot(slot)
	if data.is_empty():
		return false
	_loaded_saved_at = read_int(data, "saved_at", 0, 0, 9999999999)
	TrustedTime.begin_load(FileSignature.check(data) != FileSignature.Result.INVALID)
	apply_systems(data["systems"])
	current_slot = slot
	return true


## true si algún hueco tiene archivo (aunque esté dañado).
func has_any_slot() -> bool:
	for slot: int in range(1, SLOT_COUNT + 1):
		if slot_exists(slot):
			return true
	return false


## Entrega a cada sistema su sección (o {} si falta) y avisa de que terminó la carga.
func apply_systems(systems: Dictionary) -> void:
	for key: StringName in _sections:
		var saved_data: Variant = systems.get(str(key), {})
		var section: Object = _sections[key]
		section.call("load_data", saved_data if saved_data is Dictionary else {})
	_since_save = 0.0
	game_loaded.emit()
	_last_saved_text = _systems_text()


func save_current() -> bool:
	if current_slot == 0:
		return false
	return save_slot(current_slot)


## Guarda solo si hay partida en curso y el autoguardado está activado.
func save_if_automatic() -> void:
	if current_slot != 0 and autosave_seconds > 0.0:
		save_current()


## Escribe el estado actual en un hueco, de forma segura (temporal + respaldo).
func save_slot(slot: int) -> bool:
	_since_save = 0.0
	var data: Dictionary = build_save()
	var error: String = write_json_safely(slot_path(slot), data)
	if error != "":
		return _fail(slot, error)
	if slot == current_slot:
		_last_saved_text = JSON.stringify(data["systems"])
	slots_changed.emit()
	saved.emit(slot)
	return true


func delete_slot(slot: int) -> void:
	var existed: bool = slot_exists(slot)
	var path: String = slot_path(slot)
	for file_path: String in [path, path + BACKUP_SUFFIX, path + TEMP_SUFFIX]:
		if FileAccess.file_exists(file_path):
			DirAccess.remove_absolute(file_path)
	if current_slot == slot:
		current_slot = 0
	slots_changed.emit()
	# Solo cuentan los huecos reales: el de pruebas (99) no.
	if existed and slot >= 1 and slot <= SLOT_COUNT:
		game_deleted.emit(slot)


## Todo lo que va al archivo: cabecera, ficha del hueco (summary) y una sección por sistema.
func build_save() -> Dictionary:
	# Nunca antes de la hora más alta vista: guardar con el reloj atrasado no puede
	# "fabricar" tiempo fuera para el progreso offline.
	TrustedTime.note(TrustedTime.now())
	var saved_at: int = TrustedTime.get_highest_seen()
	var systems: Dictionary = {}
	var summary: Dictionary = {}
	for key: StringName in _sections:
		var section: Object = _sections[key]
		systems[str(key)] = section.call("save_data")
		if section.has_method("save_summary"):
			_merge_summary(summary, section.call("save_summary"))
	return {
		"format_version": FORMAT_VERSION,
		"game_version": str(ProjectSettings.get_setting("application/config/version", "")),
		"saved_at": saved_at,
		"summary": summary,
		"systems": systems,
	}


## Hora de guardado (Unix) de la partida que se cargó; 0 si la partida es nueva.
func get_loaded_saved_at() -> int:
	return _loaded_saved_at


# --- Lectura con saneo (las usan los sistemas dentro de load_data) ---

## Número del archivo, o `fallback` si falta, no es número o no es finito; recortado a [min, max].
func read_float(data: Dictionary, key: String, fallback: float,
		min_value: float = 0.0, max_value: float = INF) -> float:
	var value: Variant = data.get(key, fallback)
	if not (value is float or value is int):
		return fallback
	var number: float = float(value)
	if not is_finite(number):
		return fallback
	return clampf(number, min_value, max_value)


func read_int(data: Dictionary, key: String, fallback: int,
		min_value: int = 0, max_value: int = 2147483647) -> int:
	var value: Variant = data.get(key, fallback)
	if not (value is float or value is int):
		return fallback
	var number: float = float(value)
	if not is_finite(number):
		return fallback
	return int(clampf(number, float(min_value), float(max_value)))


# --- Interno ---

func _connect_game_signals() -> void:
	GameFlow.state_changed.connect(_on_flow_state_changed)
	DayCycle.day_finished.connect(_on_day_finished)


func _on_flow_state_changed(new_state: GameFlow.State) -> void:
	if new_state == GameFlow.State.PAUSED:
		save_if_automatic()


func _on_day_finished(_day: int) -> void:
	# Aplazado: en idle el día siguiente arranca justo después de esta señal y el
	# guardado debe captarlo ya empezado.
	save_if_automatic.call_deferred()


func _fail(slot: int, reason: String) -> bool:
	push_error("SaveManager: %s" % reason)
	save_failed.emit(slot)
	return false


## Datos válidos del hueco: el principal y, si está dañado, el respaldo. {} si no hay.
## Con `quiet` no se escriben avisos (la lista de partidas lee todos los huecos).
func _read_slot(slot: int, quiet: bool = false) -> Dictionary:
	var path: String = slot_path(slot)
	for file_path: String in [path, path + BACKUP_SUFFIX]:
		var data: Dictionary = _read_file(file_path)
		if not _is_valid(data):
			if FileAccess.file_exists(file_path) and not quiet:
				push_warning("SaveManager: %s está dañado; se prueba el respaldo" % file_path)
			continue
		if int(data["format_version"]) > FORMAT_VERSION:
			if not quiet:
				push_error("SaveManager: %s es de una versión más nueva del juego" % file_path)
			return {}
		return data
	return {}


func _read_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK:
		return {}
	if json.data is Dictionary:
		return json.data
	return {}


func _is_valid(data: Dictionary) -> bool:
	var version: Variant = data.get("format_version")
	return (version is float or version is int) and data.get("systems") is Dictionary


## Junta las fichas de varios sistemas. Los diccionarios (como "currencies") se mezclan por
## dentro, para que cada moneda nueva aporte la suya sin pisar a las demás.
func _merge_summary(summary: Dictionary, part: Dictionary) -> void:
	for key: String in part:
		var value: Variant = part[key]
		if value is Dictionary and summary.get(key) is Dictionary:
			(summary[key] as Dictionary).merge(value, true)
		else:
			summary[key] = value


# --- Cambios sin guardar y cierre de la partida ---

## ¿Cambió algo desde el último guardado de la partida en curso?
func has_unsaved_changes() -> bool:
	return current_slot != 0 and _systems_text() != _last_saved_text


## Solo en guardado manual y con cambios hay que preguntar antes de salir.
func needs_exit_confirmation() -> bool:
	return autosave_seconds <= 0.0 and has_unsaved_changes()


## Termina la partida en curso: desde aquí no se guarda nada hasta empezar o cargar otra.
func close_game() -> void:
	current_slot = 0


func _systems_text() -> String:
	return JSON.stringify(build_save()["systems"])


# --- Lista de partidas ---

## Ficha de un hueco para la pantalla Partidas. {} si está vacío; {"valid": false} si
## existe pero no se puede leer; si no: {valid, saved_at, day, currencies}.
func get_slot_info(slot: int) -> Dictionary:
	if not slot_exists(slot):
		return {}
	var data: Dictionary = _read_slot(slot, true)
	if data.is_empty():
		return {"valid": false}
	var raw_summary: Variant = data.get("summary", {})
	var summary: Dictionary = raw_summary if raw_summary is Dictionary else {}
	return {
		"valid": true,
		"saved_at": read_int(data, "saved_at", 0, 0, 9999999999),
		"day": read_int(summary, "day", 1, 1),
		"played_seconds": read_float(summary, "played_seconds", 0.0),
		"currencies": _read_amounts(summary, "currencies"),
		"lifetime": _read_amounts(summary, "lifetime"),
	}


## Cantidades por moneda de la ficha ({"tacos": 13000.0}); {} si falta o está dañada.
func _read_amounts(summary: Dictionary, key: String) -> Dictionary:
	var amounts: Dictionary = {}
	var raw: Variant = summary.get(key, {})
	if raw is Dictionary:
		var saved_amounts: Dictionary = raw
		for currency: String in saved_amounts:
			amounts[currency] = read_float(saved_amounts, currency, 0.0)
	return amounts


## Hueco legible guardado más recientemente (para "Continuar"). 0 si no hay ninguno.
func get_latest_slot() -> int:
	var best_slot: int = 0
	var best_time: int = -1
	for slot: int in range(1, SLOT_COUNT + 1):
		var info: Dictionary = get_slot_info(slot)
		if info.get("valid", false) != true:
			continue
		if int(info["saved_at"]) > best_time:
			best_time = int(info["saved_at"])
			best_slot = slot
	return best_slot


# --- Archivos JSON seguros (los usan las partidas y las estadísticas globales) ---

## Escribe un diccionario como JSON de forma segura y firmado: archivo temporal, comprobación
## de que se lee de vuelta y, solo entonces, el anterior pasa a respaldo. Devuelve "" si salió bien o
## el motivo del fallo.
func write_json_safely(path: String, data: Dictionary) -> String:
	if not data.has("game_version"):
		data["game_version"] = str(ProjectSettings.get_setting("application/config/version", ""))
	FileSignature.sign_data(data)
	var temp_path: String = path + TEMP_SUFFIX
	var backup_path: String = path + BACKUP_SUFFIX
	var file: FileAccess = FileAccess.open(temp_path, FileAccess.WRITE)
	if file == null:
		return "no se pudo abrir %s (error %d)" % [temp_path, FileAccess.get_open_error()]
	var written: bool = file.store_string(JSON.stringify(data, "\t"))
	file.close()
	if not written or _read_file(temp_path).is_empty():
		DirAccess.remove_absolute(temp_path)
		return "la escritura de %s no es legible" % temp_path
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(backup_path)
		DirAccess.rename_absolute(path, backup_path)
	var error: Error = DirAccess.rename_absolute(temp_path, path)
	if error != OK:
		return "no se pudo renombrar %s (error %d)" % [temp_path, error]
	return ""


## Lee un JSON con su respaldo: el archivo principal y, si está dañado, el .bak. Es válido
## si es un diccionario con `format_version` numérico y la clave requerida. {} si no hay ninguno.
func read_json_with_backup(path: String, required_key: String) -> Dictionary:
	for file_path: String in [path, path + BACKUP_SUFFIX]:
		var data: Dictionary = _read_file(file_path)
		var version: Variant = data.get("format_version")
		if (version is float or version is int) and data.has(required_key):
			return data
		if FileAccess.file_exists(file_path):
			push_warning("SaveManager: %s está dañado; se prueba el respaldo" % file_path)
	return {}
