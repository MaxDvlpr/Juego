extends Node
## Estado de la aplicación: en qué "pantalla" está el juego.
## Es el único dueño de la pausa nativa de Godot (get_tree().paused).
## Solo PLAYING deja correr el juego; los demás estados lo congelan.

## TIP: un consejo abierto (congela el juego sin mostrar el menú de pausa).
enum State { TITLE, PLAYING, PAUSED, CINEMATIC, TIP }

signal state_changed(new_state: State)

var state: State = State.TITLE


func _ready() -> void:
	# Este nodo debe seguir recibiendo input con el árbol pausado;
	# si no, nadie podría quitar la pausa.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_apply_pause()


## Cambia el estado de la aplicación y pausa o reanuda el árbol según corresponda.
func set_state(new_state: State) -> void:
	if new_state == state:
		return
	state = new_state
	_apply_pause()
	state_changed.emit(state)


## Alterna entre jugar y pausar. Fuera de esos dos estados no hace nada
## (no se puede pausar desde la pantalla de inicio ni en una cinemática).
func toggle_pause() -> void:
	match state:
		State.PLAYING:
			set_state(State.PAUSED)
		State.PAUSED:
			set_state(State.PLAYING)


func is_playing() -> bool:
	return state == State.PLAYING


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause"):
		toggle_pause()
		get_viewport().set_input_as_handled()


func _apply_pause() -> void:
	get_tree().paused = state != State.PLAYING
	


## Cierra el juego guardando antes la partida en curso (si la hay y el guardado es automático).
func quit_game() -> void:
	SaveManager.save_if_automatic()
	get_tree().quit()
