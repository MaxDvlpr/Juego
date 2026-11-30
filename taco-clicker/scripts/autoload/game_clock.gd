extends Node
## Única fuente de tiempo del juego.
## game_tick: tiempo de juego, afectado por time_scale. Lo usa la producción.

signal game_tick(delta: float)

var time_scale: float = 1.0
var paused: bool = false


func _process(delta: float) -> void:
	if paused:
		return
	game_tick.emit(delta * time_scale)
