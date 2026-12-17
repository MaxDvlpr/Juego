extends Node
## Máquina de estados del día. Solo lleva la jornada: no sabe nada de pausa,
## menús ni cinemáticas (De eso se encarga GameFlow).

## WAITING: antes del día 1. La producción corre, el reloj del día espera.
## RUNNING: la jornada corre. SUMMARY: la jornada terminó.
enum State { WAITING, RUNNING, SUMMARY }
## El orden debe coincidir con PHASE_START_HOURS.
enum Phase { MORNING, AFTERNOON, EVENING, NIGHT }
## ACTIVE = letrero "Abierto"; IDLE = letrero en modo pasivo.
enum Mode { ACTIVE, IDLE }

signal state_changed(new_state: State)
signal day_started(day_number: int)
signal day_finished(day_number: int)
signal day_time_changed(progress: float)
signal phase_changed(new_phase: Phase)
signal mode_changed(new_mode: Mode)

## Duración de la jornada en segundos (8 minutos).
const DAY_DURATION: float = 480.0
## Hora del reloj al abrir y al cerrar.
const OPEN_HOUR: float = 8.0
const CLOSE_HOUR: float = 20.0
## Hora a la que empieza cada fase, en el orden de Phase.
const PHASE_START_HOURS: Array[float] = [8.0, 12.0, 17.0, 19.0]

var state: State = State.WAITING
var phase: Phase = Phase.MORNING
var mode: Mode = Mode.ACTIVE
## Letrero con el que empezó la jornada actual. Se compara con `mode` al terminar el día.
var day_start_mode: Mode = Mode.ACTIVE
var day_number: int = 1
var day_time: float = 0.0


func _ready() -> void:
	GameClock.day_tick.connect(_on_day_tick)
	SaveManager.register_section(&"day_cycle", self)
	SaveManager.game_loaded.connect(_on_game_loaded)


## 0.0 al abrir, 1.0 al terminar la jornada.
func get_progress() -> float:
	return day_time / DAY_DURATION


## Hora del reloj del juego (por ejemplo 14.5 = 14:30).
func get_hour() -> float:
	return lerpf(OPEN_HOUR, CLOSE_HOUR, get_progress())


## Hora como texto, por ejemplo "14:30".
func get_clock_text() -> String:
	var hour: float = get_hour()
	var whole_hours: int = int(hour)
	var minutes: int = int((hour - whole_hours) * 60.0)
	return "%02d:%02d" % [whole_hours, minutes]


## Fase que corresponde a la hora actual.
func get_phase() -> Phase:
	var hour: float = get_hour()
	var result: Phase = Phase.MORNING
	for i: int in PHASE_START_HOURS.size():
		if hour >= PHASE_START_HOURS[i]:
			result = i as Phase
	return result


## ¿La producción debe correr ahora? Solo se detiene en el resumen del día.
## En modo idle el resumen nunca bloquea (el día siguiente arranca solo).
func is_production_active() -> bool:
	return state != State.SUMMARY


## Arranca la primera jornada. Antes de esto el reloj del día espera (estado WAITING).
func begin_first_day() -> void:
	if state != State.WAITING:
		return
	day_number = 1
	day_time = 0.0
	day_start_mode = mode
	phase = get_phase()
	day_time_changed.emit(get_progress())
	state = State.RUNNING
	state_changed.emit(state)
	day_started.emit(day_number)


## Cambia el modo (letrero). Qué bono corresponde lo decide BonusManager al terminar el día.
func set_mode(new_mode: Mode) -> void:
	if new_mode == mode:
		return
	mode = new_mode
	mode_changed.emit(mode)
	# Si se pasa a idle mientras se ve el resumen, se continúa solo.
	if mode == Mode.IDLE and state == State.SUMMARY:
		next_day()


## Se llama desde el botón "Siguiente día" o solo, en modo idle.
func next_day() -> void:
	if state != State.SUMMARY:
		return
	day_number += 1
	day_time = 0.0
	day_start_mode = mode
	day_time_changed.emit(get_progress())
	_update_phase()
	state = State.RUNNING
	state_changed.emit(state)
	day_started.emit(day_number)


## Progreso offline en Descanso: pasaron `days` jornadas completas (sin resumen ni fin de día,
## que no cuentan en las estadísticas) y la jornada en curso queda en `new_day_time`.
func apply_offline(days: int, new_day_time: float) -> void:
	if days > 0:
		day_number += days
		day_start_mode = mode
		state = State.RUNNING
	day_time = clampf(new_day_time, 0.0, DAY_DURATION)
	phase = get_phase()
	# Las mismas señales que al cargar, para que la barra, el fondo y el letrero se pongan al día.
	_on_game_loaded()
	if days > 0:
		day_started.emit(day_number)


func _on_day_tick(delta: float) -> void:
	if state != State.RUNNING:
		return
	day_time = minf(day_time + delta, DAY_DURATION)
	day_time_changed.emit(get_progress())
	_update_phase()
	if day_time >= DAY_DURATION:
		state = State.SUMMARY
		state_changed.emit(state)
		day_finished.emit(day_number)
		if mode == Mode.IDLE:
			next_day()


func _update_phase() -> void:
	var new_phase: Phase = get_phase()
	if new_phase == phase:
		return
	phase = new_phase
	phase_changed.emit(phase)


# --- Guardado ---

func save_data() -> Dictionary:
	return {
		"state": state,
		"mode": mode,
		"day_start_mode": day_start_mode,
		"day_number": day_number,
		"day_time": day_time,
	}


func save_summary() -> Dictionary:
	return {"day": day_number}


func load_data(data: Dictionary) -> void:
	state = SaveManager.read_int(data, "state", State.WAITING, 0, State.size() - 1) as State
	mode = SaveManager.read_int(data, "mode", Mode.ACTIVE, 0, Mode.size() - 1) as Mode
	day_start_mode = SaveManager.read_int(data, "day_start_mode", Mode.ACTIVE, 0, Mode.size() - 1) as Mode
	day_number = SaveManager.read_int(data, "day_number", 1, 1)
	day_time = SaveManager.read_float(data, "day_time", 0.0, 0.0, DAY_DURATION)
	phase = get_phase()


## Al cargar se avisa del estado nuevo con las señales de siempre, para que la barra del
## día, el fondo y el letrero se pongan al día solos.
func _on_game_loaded() -> void:
	day_time_changed.emit(get_progress())
	phase_changed.emit(phase)
	mode_changed.emit(mode)
	state_changed.emit(state)
