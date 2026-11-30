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


# --- PRUEBA TEMPORAL: borrar este bloque al terminar ---
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_3:
			day_time = DAY_DURATION - 5.0
			print("Saltando a 5 s del final del día %d" % day_number)
		elif event.keycode == KEY_4:
			next_day()
			print("next_day() -> día %d, estado %s" % [day_number, State.keys()[state]])
		elif event.keycode == KEY_5:
			GameState.set_employee_level(&"tortillera", 25)
			print("Tortillera a nivel 25")
# --- FIN PRUEBA TEMPORAL ---
