extends Node
## Única fuente de "la hora actual" del juego (segundos Unix) y guardián de la integridad de
## la partida. PROVISIONAL hasta el Hito 9: usa el reloj del ordenador; con Steam se comparará
## con la hora de sus servidores sin que cambie el resto del juego.
##
## Recuerda la hora más alta vista en tres sitios: su propio archivo, cada partida y las
## estadísticas globales. Al cargar una partida, si el reloj va por detrás de esa hora (más del
## margen) o algún archivo no tiene una firma válida, la partida queda marcada para siempre:
## sus estadísticas no contarán en clasificaciones ni clanes. El jugador lo sabe por una
## advertencia que sale una sola vez por partida. Nada se borra.

## Se emite al cargar una partida marcada cuya advertencia todavía no se mostró.
signal warning_needed

const FILE_PATH: String = "user://clock.json"
const FILE_VERSION: int = 1
## Segundos que el reloj puede ir por detrás antes de considerar que se movió.
const BACKWARD_TOLERANCE: int = 120

## Partida en curso marcada (reloj o archivos alterados). No se quita nunca.
var tampered: bool = false
## ¿Ya se mostró la advertencia en esta partida?
var warned: bool = false
## ¿Se puede confiar en el tiempo que pasó desde el último guardado? (lo usa el offline)
var clock_trusted: bool = true

## Solo para pruebas (DebugTools): segundos que se suman a la hora del ordenador.
var debug_offset: int = 0

var _highest_seen: int = 0
var _file_signature_ok: bool = true
var _load_signature_ok: bool = true
var _loaded_highest: int = 0


func _ready() -> void:
	_load_file()
	SaveManager.register_section(&"integrity", self)
	SaveManager.game_loaded.connect(_on_game_loaded)


func now() -> int:
	return int(Time.get_unix_time_from_system()) + debug_offset


func get_highest_seen() -> int:
	return _highest_seen


## Recuerda una hora vista (la actual, la de una partida o la de las estadísticas globales).
func note(seen: int) -> void:
	if seen <= _highest_seen:
		return
	_highest_seen = seen
	_save_file()


## ¿El reloj del ordenador va por detrás de la hora más alta vista? (se movió hacia atrás)
func is_clock_behind() -> bool:
	return now() < _highest_seen - BACKWARD_TOLERANCE


## Solo para pruebas: vuelve a la hora real y olvida las horas futuras que dejó el reloj de
## prueba, para que las partidas de verdad no queden marcadas al volver.
func debug_reset_clock() -> void:
	debug_offset = 0
	_highest_seen = mini(_highest_seen, now())
	_save_file()


## SaveManager avisa, antes de entregar una partida cargada, si su firma era válida.
func begin_load(signature_ok: bool) -> void:
	_load_signature_ok = signature_ok


## Marca la partida en curso. Las estadísticas globales recuerdan que hubo una marcada.
func mark_tampered() -> void:
	if tampered:
		return
	tampered = true
	Stats.mark_global_tampered()


# --- Guardado ---

func save_data() -> Dictionary:
	return {"tampered": tampered, "warned": warned, "highest_seen": _highest_seen}


func load_data(data: Dictionary) -> void:
	tampered = data.get("tampered", false) == true
	warned = data.get("warned", false) == true
	_loaded_highest = SaveManager.read_int(data, "highest_seen", 0, 0, 9999999999)


## Con todo cargado: primero se junta la hora más alta de los tres sitios, después se juzga
## el reloj y, solo al final, se recuerda la hora actual.
func _on_game_loaded() -> void:
	note(_loaded_highest)
	clock_trusted = not is_clock_behind()
	if not clock_trusted or not _load_signature_ok or not _file_signature_ok:
		mark_tampered()
	if OS.is_debug_build():
		print("TrustedTime: ahora %s | más alta vista %s | reloj confiable %s | firma de la partida %s | archivo del reloj %s | marcada %s | avisada %s" % [
				NumberFormat.date(now()), NumberFormat.date(_highest_seen), clock_trusted,
				_load_signature_ok, _file_signature_ok, tampered, warned])
	_load_signature_ok = true
	note(now())
	if tampered and not warned:
		warning_needed.emit()


# --- Archivo propio ---

func _load_file() -> void:
	var data: Dictionary = SaveManager.read_json_with_backup(FILE_PATH, "highest_seen")
	if data.is_empty():
		return
	if FileSignature.check(data) == FileSignature.Result.INVALID:
		_file_signature_ok = false
		return
	_highest_seen = SaveManager.read_int(data, "highest_seen", 0, 0, 9999999999)


func _save_file() -> void:
	var error: String = SaveManager.write_json_safely(FILE_PATH, {
		"format_version": FILE_VERSION,
		"highest_seen": _highest_seen,
	})
	if error != "":
		push_error("TrustedTime: %s" % error)
