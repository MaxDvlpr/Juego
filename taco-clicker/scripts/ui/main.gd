extends Control

@onready var _shop_panel: Control = %ShopPanel
@onready var _shop_button: Button = %ShopButton
@onready var _title_screen: TitleScreen = %TitleScreen
@onready var _pause_menu: PauseMenu = %PauseMenu
@onready var _confirm_dialog: ConfirmDialog = %ConfirmDialog

## true si la pregunta de guardar viene de cerrar el juego; false si viene de salir al inicio.
var _exiting_app: bool = false


func _ready() -> void:
	_shop_panel.visible = false
	_shop_button.pressed.connect(_toggle_shop)
	_title_screen.new_game_requested.connect(_on_new_game_requested)
	_title_screen.continue_requested.connect(_on_continue_requested)
	_pause_menu.exit_requested.connect(_request_exit.bind(false))
	_confirm_dialog.answered.connect(_on_confirm_answered)
	SaveManager.quit_requested.connect(_on_window_close_requested)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_shop"):
		_toggle_shop()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"cancel") and _shop_panel.visible:
		# Esc cierra primero la ventana abierta; si no hay ninguna, llega a GameFlow y pausa.
		_shop_panel.hide()
		get_viewport().set_input_as_handled()


func _on_new_game_requested() -> void:
	SaveManager.new_game(SaveManager.PROVISIONAL_SLOT)
	GameFlow.set_state(GameFlow.State.PLAYING)
	# PROVISIONAL: sin tutorial, el día 1 arranca solo al empezar la partida.
	# El tutorial (paso 6) sustituirá esta línea.
	DayCycle.begin_first_day()


func _on_continue_requested() -> void:
	if not SaveManager.load_slot(SaveManager.PROVISIONAL_SLOT):
		return
	GameFlow.set_state(GameFlow.State.PLAYING)
	# Solo hace algo si la partida se guardó antes de que empezara el día 1.
	DayCycle.begin_first_day()


## Cerrar la ventana (X). Si hay que preguntar, antes se congela la partida.
func _on_window_close_requested() -> void:
	if SaveManager.needs_exit_confirmation() and GameFlow.state == GameFlow.State.PLAYING:
		GameFlow.set_state(GameFlow.State.PAUSED)
	_request_exit(true)


## Punto único de salida: del menú de pausa (al inicio) o de la X de la ventana (cerrar).
func _request_exit(exit_app: bool) -> void:
	if SaveManager.needs_exit_confirmation():
		_exiting_app = exit_app
		_confirm_dialog.ask("CONFIRM_SAVE_BEFORE_EXIT")
	else:
		_finish_exit(exit_app, SaveManager.has_unsaved_changes())


func _on_confirm_answered(choice: ConfirmDialog.Choice) -> void:
	match choice:
		ConfirmDialog.Choice.YES:
			_finish_exit(_exiting_app, true)
		ConfirmDialog.Choice.NO:
			_finish_exit(_exiting_app, false)
		# CANCEL: no pasa nada, se queda donde estaba.


func _finish_exit(exit_app: bool, save_first: bool) -> void:
	if save_first:
		SaveManager.save_current()
	SaveManager.close_game()
	if exit_app:
		get_tree().quit()
	else:
		GameFlow.set_state(GameFlow.State.TITLE)


func _toggle_shop() -> void:
	_shop_panel.visible = not _shop_panel.visible
	if _shop_panel.visible:
		_shop_panel.move_to_front()
