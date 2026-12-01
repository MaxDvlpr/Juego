extends Node
## Máquina de estados del día. Solo lleva la jornada: no sabe nada de pausa,
## menús ni cinemáticas (eso lo decidirá GameFlow más adelante).

enum State { RUNNING, SUMMARY }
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

var state: State = State.RUNNING
var phase: Phase = Phase.MORNING
var mode: Mode = Mode.ACTIVE
var day_number: int = 1
var day_time: float = 0.0
## true si se cambió de modo durante la jornada: ese día no cuenta para rachas.
## Se reinicia al empezar el día siguiente, después de day_finished.
var mode_switched_today: bool = false


func _ready() -> void:
	GameClock.day_tick.connect(_on_day_tick)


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


## ¿La producción debe correr ahora?
## En modo idle el resumen nunca bloquea (el día siguiente arranca solo).
func is_production_active() -> bool:
	return state == State.RUNNING


## Cambia el modo (letrero). Si se cambia a mitad de jornada, el día no cuenta para rachas.
func set_mode(new_mode: Mode) -> void:
	if new_mode == mode:
		return
	mode = new_mode
	if state == State.RUNNING:
		mode_switched_today = true
	mode_changed.emit(mode)
	# Si se pasa a idle mientras se ve el resumen, se continúa solo.
	if mode == Mode.IDLE and state == State.SUMMARY:
		next_day()


## Se llama desde el botón "Siguiente día" (paso 6) o solo, en modo idle.
func next_day() -> void:
	if state != State.SUMMARY:
		return
	day_number += 1
	day_time = 0.0
	mode_switched_today = false
	day_time_changed.emit(get_progress())
	_update_phase()
	state = State.RUNNING
	state_changed.emit(state)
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
