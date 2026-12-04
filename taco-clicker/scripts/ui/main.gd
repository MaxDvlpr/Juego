
extends Control

## Qué pregunta está abierta en el diálogo de confirmación.
enum Question { EXIT_TO_TITLE, EXIT_APP, DELETE_SLOT, RESET_SETTINGS }

@onready var _shop_panel: Control = %ShopPanel
@onready var _shop_button: Button = %ShopButton
@onready var _stats_panel: StatsPanel = %StatsPanel
@onready var _stats_button: Button = %StatsButton
@onready var _title_screen: TitleScreen = %TitleScreen
@onready var _slots_screen: SlotsScreen = %SlotsScreen
@onready var _settings_screen: SettingsScreen = %SettingsScreen
@onready var _pause_menu: PauseMenu = %PauseMenu
@onready var _confirm_dialog: ConfirmDialog = %ConfirmDialog

var _question: Question = Question.EXIT_TO_TITLE
## Hueco al que se refiere la pregunta de borrar.
var _pending_slot: int = 0


func _ready() -> void:
	_shop_panel.visible = false
	_shop_button.pressed.connect(_toggle_window.bind(_shop_panel))
	_stats_button.pressed.connect(_toggle_window.bind(_stats_panel))
	_title_screen.continue_requested.connect(_on_continue_requested)
	_title_screen.slots_requested.connect(_slots_screen.open)
	_slots_screen.load_requested.connect(_load_and_play)
	_slots_screen.create_requested.connect(_on_create_requested)
	_slots_screen.delete_requested.connect(_on_delete_requested)
	_pause_menu.exit_requested.connect(_request_exit.bind(false))
	_confirm_dialog.answered.connect(_on_confirm_answered)
	SaveManager.quit_requested.connect(_on_window_close_requested)
	_title_screen.settings_requested.connect(_settings_screen.open)
	_pause_menu.settings_requested.connect(_settings_screen.open)
	_settings_screen.reset_requested.connect(_on_reset_settings_requested)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_shop"):
		_toggle_window(_shop_panel)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"toggle_stats"):
		_toggle_window(_stats_panel)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"cancel") and _close_top_window():
		# Esc cierra primero la ventana de delante; si no hay ninguna, llega a GameFlow y pausa.
		get_viewport().set_input_as_handled()


func _on_continue_requested() -> void:
	_load_and_play(SaveManager.get_latest_slot())


func _load_and_play(slot: int) -> void:
	if slot == 0 or not SaveManager.load_slot(slot):
		return
	_slots_screen.close()
	GameFlow.set_state(GameFlow.State.PLAYING)
	# Solo hace algo si la partida se guardó antes de que empezara el día 1.
	DayCycle.begin_first_day()


func _on_create_requested(slot: int) -> void:
	SaveManager.new_game(slot)
	_slots_screen.close()
	GameFlow.set_state(GameFlow.State.PLAYING)
	# PROVISIONAL: sin tutorial, el día 1 arranca solo al empezar la partida.
	# El tutorial (paso 6) sustituirá esta línea.
	DayCycle.begin_first_day()


func _on_delete_requested(slot: int) -> void:
	_question = Question.DELETE_SLOT
	_pending_slot = slot
	_confirm_dialog.ask("CONFIRM_DELETE_SLOT", false, {"slot": slot})


func _on_reset_settings_requested() -> void:
	_question = Question.RESET_SETTINGS
	_confirm_dialog.ask("CONFIRM_RESET_SETTINGS", false)


## Cerrar la ventana (X). Si hay que preguntar, antes se congela la partida.
func _on_window_close_requested() -> void:
	if SaveManager.needs_exit_confirmation() and GameFlow.state == GameFlow.State.PLAYING:
		GameFlow.set_state(GameFlow.State.PAUSED)
	_request_exit(true)


## Punto único de salida: del menú de pausa (al inicio) o de la X de la ventana (cerrar).
func _request_exit(exit_app: bool) -> void:
	if SaveManager.needs_exit_confirmation():
		_question = Question.EXIT_APP if exit_app else Question.EXIT_TO_TITLE
		_confirm_dialog.ask("CONFIRM_SAVE_BEFORE_EXIT")
	else:
		_finish_exit(exit_app, SaveManager.has_unsaved_changes())


func _on_confirm_answered(choice: ConfirmDialog.Choice) -> void:
	if _question == Question.RESET_SETTINGS:
		if choice == ConfirmDialog.Choice.YES:
			Settings.reset_to_defaults()
		return

	if _question == Question.DELETE_SLOT:
		if choice == ConfirmDialog.Choice.YES:
			SaveManager.delete_slot(_pending_slot)
		return

	var exit_app: bool = _question == Question.EXIT_APP
	match choice:
		ConfirmDialog.Choice.YES:
			_finish_exit(exit_app, true)
		ConfirmDialog.Choice.NO:
			_finish_exit(exit_app, false)
		# CANCEL: no pasa nada, se queda donde estaba.


func _finish_exit(exit_app: bool, save_first: bool) -> void:
	if save_first:
		SaveManager.save_current()
	SaveManager.close_game()
	if exit_app:
		get_tree().quit()
	else:
		GameFlow.set_state(GameFlow.State.TITLE)


func _toggle_window(window: Control) -> void:
	window.visible = not window.visible
	if window.visible:
		window.move_to_front()


## Cierra la ventana abierta que está delante (la última en el árbol). true si cerró alguna.
func _close_top_window() -> bool:
	var top: Control = null
	for window: Control in [_shop_panel, _stats_panel]:
		if window.visible and (top == null or window.get_index() > top.get_index()):
			top = window
	if top == null:
		return false
	top.hide()
	return true
