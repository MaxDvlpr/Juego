extends Node
## Única fuente de tiempo del juego.
## game_tick: tiempo de juego, afectado por time_scale. Lo usa la producción.
## day_tick: tiempo del día, NO afectado por time_scale. Lo usa el cronómetro de la jornada.
## La pausa no vive aquí: la maneja GameFlow con la pausa nativa del árbol, que detiene
## este _process automáticamente.

signal game_tick(delta: float)
signal day_tick(delta: float)

## Un fotograma nunca aporta más que esto (en segundos). Protege contra suspensiones del
## equipo y tirones largos, que de otro modo regalarían producción de golpe.
const MAX_FRAME_DELTA: float = 1.0

var time_scale: float = 1.0


func _process(delta: float) -> void:
	delta = minf(delta, MAX_FRAME_DELTA)
	day_tick.emit(delta)
	game_tick.emit(delta * time_scale)
