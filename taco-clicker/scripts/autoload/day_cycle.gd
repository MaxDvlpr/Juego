extends Node
## Máquina de estados del día. Solo lleva la jornada: no sabe nada de pausa,
## menús ni cinemáticas (eso lo decidirá GameFlow más adelante).

enum State { RUNNING, SUMMARY }

signal state_changed(new_state: State)
signal day_started(day_number: int)
signal day_finished(day_number: int)

## Duración de la jornada en segundos (8 minutos).
const DAY_DURATION: float = 480.0

var state: State = State.RUNNING
var day_number: int = 1
var day_time: float = 0.0


func _ready() -> void:
	GameClock.day_tick.connect(_on_day_tick)


## 0.0 al abrir, 1.0 al terminar la jornada.
func get_progress() -> float:
	return day_time / DAY_DURATION


## ¿La producción debe correr ahora? (En el paso 4 dependerá también del modo.)
func is_production_active() -> bool:
	return state == State.RUNNING


## Se llama desde el botón "Siguiente día" (paso 6).
func next_day() -> void:
	if state != State.SUMMARY:
		return
	day_number += 1
	day_time = 0.0
	state = State.RUNNING
	state_changed.emit(state)
	day_started.emit(day_number)


func _on_day_tick(delta: float) -> void:
	if state != State.RUNNING:
		return
	day_time += delta
	if day_time >= DAY_DURATION:
		day_time = DAY_DURATION
		state = State.SUMMARY
		state_changed.emit(state)
		day_finished.emit(day_number)
