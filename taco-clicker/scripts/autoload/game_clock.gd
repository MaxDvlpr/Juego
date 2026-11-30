extends Node
## Única fuente de tiempo del juego.
## game_tick: tiempo de juego, afectado por time_scale. Lo usa la producción.
## day_tick: tiempo del día, NO afectado por time_scale. Lo usa el cronómetro de la jornada.

signal game_tick(delta: float)
signal day_tick(delta: float)

var time_scale: float = 1.0
var paused: bool = false


func _process(delta: float) -> void:
	if paused:
		return
	day_tick.emit(delta)
	game_tick.emit(delta * time_scale)
