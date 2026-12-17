extends Control
## Coordina la pantalla principal: inicio, partidas, tutorial, preguntas (ConfirmDialog)
## y salida. Las pantallas solo emiten señales; aquí se decide qué hacer.

## Qué pregunta está abierta en el diálogo de confirmación.
enum Question { EXIT_TO_TITLE, EXIT_APP, DELETE_SLOT, RESET_SETTINGS, WATCH_TUTORIAL }

## z_index de las ventanas en la pantalla de inicio: encima de TitleScreen (20) y debajo de
## Partidas (22), Ajustes (24) y el diálogo de confirmación (30).
const TITLE_WINDOWS_Z: int = 21
## Pasos de la lección del Rush, en orden. Cada uno es un consejo con su zona enmarcada.
const RUSH_LESSON: Array[StringName] = [&"rush_intro", &"rush_result", &"rush_popularity"]

@onready var _shop_panel: Control = %ShopPanel
@onready var _shop_button: Button = %ShopButton
@onready var _stats_panel: StatsPanel = %StatsPanel
@onready var _stats_button: Button = %StatsButton
@onready var _title_screen: TitleScreen = %TitleScreen
@onready var _slots_screen: SlotsScreen = %SlotsScreen
@onready var _settings_screen: SettingsScreen = %SettingsScreen
@onready var _pause_menu: PauseMenu = %PauseMenu
@onready var _confirm_dialog: ConfirmDialog = %ConfirmDialog
@onready var _windows: Control = %Windows
@onready var _day_summary: Control = %DaySummary

var _question: Question = Question.EXIT_TO_TITLE
## Hueco al que se refiere la pregunta abierta (borrar o ver el tutorial).
var _pending_slot: int = 0
## Hueco donde se guardará la partida al terminar el tutorial.
var _tutorial_slot: int = 0
## El consejo de "ya puedes comprar una mejora" sale como mucho una vez por sesión.
var _upgrade_tip_done: bool = false
## Pasos de la lección del Rush que faltan por mostrar.
var _lesson_queue: Array[StringName] = []
## La partida cargada está marcada y hay que avisar al empezar a jugar.
var _integrity_warning_pending: bool = false
## Informe de "Mientras no estabas" pendiente de mostrar ({} si no hay).
var _offline_report: Dictionary = {}

@onready var _offline_summary: OfflineSummary = %OfflineSummary


func _ready() -> void:
	_shop_panel.visible = false
	_shop_button.pressed.connect(_toggle_window.bind(_shop_panel))
	_stats_button.pressed.connect(_toggle_window.bind(_stats_panel))
	_title_screen.continue_requested.connect(_on_continue_requested)
	_title_screen.slots_requested.connect(_slots_screen.open)
	_title_screen.settings_requested.connect(_settings_screen.open)
	_slots_screen.load_requested.connect(_load_and_play)
	_slots_screen.create_requested.connect(_on_create_requested)
	_slots_screen.delete_requested.connect(_on_delete_requested)
	_pause_menu.exit_requested.connect(_request_exit.bind(false))
	_pause_menu.settings_requested.connect(_settings_screen.open)
	_settings_screen.reset_requested.connect(_on_reset_settings_requested)
	_confirm_dialog.answered.connect(_on_confirm_answered)
	SaveManager.quit_requested.connect(_on_window_close_requested)
	Tutorial.finished.connect(_on_tutorial_finished)
	_title_screen.stats_requested.connect(_stats_panel.show)
	GameFlow.state_changed.connect(_on_flow_state_changed)
	Wallet.tacos_changed.connect(_on_tacos_changed)
	DayCycle.day_time_changed.connect(_on_day_time_changed)
	DayCycle.state_changed.connect(_update_bonus_panel)
	DayCycle.day_started.connect(_update_bonus_panel)
	SaveManager.game_loaded.connect(_update_bonus_panel)
	Tips.closed.connect(_on_tip_closed)
	TrustedTime.warning_needed.connect(_on_integrity_warning_needed)
	Offline.report_ready.connect(_on_offline_report_ready)
	_update_bonus_panel()
	_on_flow_state_changed(GameFlow.state)
	_check_first_launch()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_shop"):
		_toggle_window(_shop_panel)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"toggle_stats") and not Tutorial.is_active():
		_toggle_window(_stats_panel)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"cancel") and _close_top_window():
		# Esc cierra primero la ventana de delante; si no hay ninguna, llega a GameFlow y pausa.
		get_viewport().set_input_as_handled()


# --- Empezar a jugar ---

## Primer inicio (nunca se creó una partida): sin pantalla de inicio, directo al tutorial.
func _check_first_launch() -> void:
	if Stats.get_value(Stats.GAMES_CREATED, Stats.Scope.GLOBAL) > 0.0 or SaveManager.has_any_slot():
		return
	var slot: int = SaveManager.get_first_empty_slot()
	if slot != 0:
		_start_tutorial(slot)


func _on_continue_requested() -> void:
	_load_and_play(SaveManager.get_latest_slot())


func _load_and_play(slot: int) -> void:
	if slot == 0 or not SaveManager.load_slot(slot):
		return
	_enter_game()
	# Solo hace algo si la partida se guardó antes de que empezara el día 1.
	DayCycle.begin_first_day()


func _on_create_requested(slot: int) -> void:
	_question = Question.WATCH_TUTORIAL
	_pending_slot = slot
	_confirm_dialog.ask("CONFIRM_WATCH_TUTORIAL")


func _start_new_game(slot: int) -> void:
	SaveManager.new_game(slot)
	_enter_game()
	DayCycle.begin_first_day()


## El tutorial juega una partida sin hueco; se guarda en `slot` al terminar.
func _start_tutorial(slot: int) -> void:
	_tutorial_slot = slot
	SaveManager.start_unsaved_game()
	_enter_game()
	Tutorial.start(_tutorial_targets(), _tutorial_reveals(), _shop_panel, _shop_panel.get_node("%Tabs"))


func _on_tutorial_finished(_skipped: bool) -> void:
	DayCycle.begin_first_day()
	SaveManager.claim_slot(_tutorial_slot)


func _enter_game() -> void:
	_slots_screen.close()
	_close_windows()
	GameFlow.set_state(GameFlow.State.PLAYING)


## Zonas que el tutorial puede resaltar (las pide Tutorial.TARGET_IDS).
func _tutorial_targets() -> Dictionary:
	var tabs: TabContainer = _shop_panel.get_node("%Tabs")
	var employees: Node = _shop_panel.get_node("%Employees")
	return {
		&"taco": $TacoButton,
		&"counter": $CurrencyCounter,
		&"shop_button": _shop_button,
		&"shop_tabs": tabs.get_tab_bar(),
		&"first_employee": employees.get_child(0) if employees.get_child_count() > 0 else null,
		&"tps": $CurrencyCounter/Content/TpsLabel,
		&"shop_title_bar": _shop_panel.get_node("%TitleBar"),
		&"shop_close": _shop_panel.get_node("%CloseButton"),
		&"day_bar": $DayBar,
		&"sign": $SignButton,
	}


## Lo que el tutorial oculta al empezar y muestra poco a poco (Tutorial.REVEAL_IDS).
func _tutorial_reveals() -> Dictionary:
	return {
		&"shop_button": _shop_button,
		&"tps": $CurrencyCounter/Content/TpsLabel,
		&"day_bar": $DayBar,
		&"sign": $SignButton,
		&"stats_button": _stats_button,
	}


# --- Preguntas ---

func _on_delete_requested(slot: int) -> void:
	_question = Question.DELETE_SLOT
	_pending_slot = slot
	_confirm_dialog.ask("CONFIRM_DELETE_SLOT", false, {"slot": slot})


func _on_reset_settings_requested() -> void:
	_question = Question.RESET_SETTINGS
	_confirm_dialog.ask("CONFIRM_RESET_SETTINGS", false)


func _on_confirm_answered(choice: ConfirmDialog.Choice) -> void:
	var yes: bool = choice == ConfirmDialog.Choice.YES
	match _question:
		Question.DELETE_SLOT:
			if yes:
				SaveManager.delete_slot(_pending_slot)
		Question.RESET_SETTINGS:
			if yes:
				Settings.reset_to_defaults()
		Question.WATCH_TUTORIAL:
			if yes:
				_start_tutorial(_pending_slot)
			elif choice == ConfirmDialog.Choice.NO:
				_start_new_game(_pending_slot)
		Question.EXIT_TO_TITLE, Question.EXIT_APP:
			# CANCEL: no pasa nada, se queda donde estaba.
			if choice != ConfirmDialog.Choice.CANCEL:
				_finish_exit(_question == Question.EXIT_APP, yes)


# --- Salir ---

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


func _finish_exit(exit_app: bool, save_first: bool) -> void:
	if save_first:
		SaveManager.save_current()
	Tutorial.cancel()
	SaveManager.close_game()
	if exit_app:
		get_tree().quit()
	else:
		_close_windows()
		GameFlow.set_state(GameFlow.State.TITLE)


# --- Ventanas ---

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


func _close_windows() -> void:
	_shop_panel.hide()
	_stats_panel.hide()


func _on_flow_state_changed(state: GameFlow.State) -> void:
	var on_title: bool = state == GameFlow.State.TITLE
	_place_windows(on_title)
	_stats_panel.set_game_scope_available(not on_title)
	# Al empezar a jugar: primero "Mientras no estabas"; al cerrarla se vuelve a PLAYING y
	# entonces sale la advertencia de integridad, si la hay.
	if state == GameFlow.State.PLAYING:
		if not _offline_report.is_empty():
			_show_offline_summary.call_deferred()
		elif _integrity_warning_pending:
			_show_integrity_warning.call_deferred()


## Godot dibuja según z_index, pero reparte los clics según el orden del árbol: hay que
## mover las dos cosas a la vez para que ambas coincidan.
## En el inicio, las ventanas van justo después de TitleScreen; jugando, antes de DaySummary.
func _place_windows(on_title: bool) -> void:
	if on_title and _windows.get_index() < _title_screen.get_index():
		move_child(_windows, _title_screen.get_index())
	elif not on_title and _windows.get_index() > _day_summary.get_index():
		move_child(_windows, _day_summary.get_index())
	_windows.z_index = TITLE_WINDOWS_Z if on_title else 0


# --- Consejos ---

## Avisa la primera vez que se puede pagar una mejora en una partida que aún no tiene
## ninguna. Deja de mirar en cuanto el consejo sale o se compra la primera mejora.
func _on_tacos_changed(_amount: float) -> void:
	if _upgrade_tip_done or not GameFlow.is_playing():
		return
	if Upgrades.get_owned_count() > 0:
		_upgrade_tip_done = true
		return
	for data: UpgradeData in Upgrades.get_available():
		if Wallet.can_afford(data.cost):
			_upgrade_tip_done = Tips.show_tip(&"upgrade_ready", _shop_button)
			return


# --- Lección del Rush ---

## A las 13:55 del primer día con Rush, el juego se congela y explica lo que viene.
func _on_day_time_changed(_progress: float) -> void:
	if _lesson_queue.is_empty() and GameFlow.is_playing() and Rush.is_intro_due():
		Rush.intro_seen = true
		_update_bonus_panel()
		_lesson_queue = RUSH_LESSON.duplicate()
		_show_next_lesson_step()


func _show_next_lesson_step() -> void:
	if _lesson_queue.is_empty():
		return
	var id: StringName = _lesson_queue.pop_front()
	Tips.show_tip(id, _lesson_target(id))


func _lesson_target(id: StringName) -> Control:
	match id:
		&"rush_intro":
			return $DayBar
		&"rush_popularity":
			return $BonusPanel
	return null


func _on_tip_closed(_id: StringName) -> void:
	if not _lesson_queue.is_empty():
		_show_next_lesson_step.call_deferred()


## El panel de bonos aparece con la lección del Rush o al terminar el primer día
## (si se jugó en Descanso). Antes, no hay nada que mostrar en él.
func _update_bonus_panel(_value: Variant = null) -> void:
	$BonusPanel.visible = Rush.intro_seen or DayCycle.day_number > 1 \
			or DayCycle.state == DayCycle.State.SUMMARY


# --- Integridad ---

func _on_integrity_warning_needed() -> void:
	_integrity_warning_pending = true


## Una sola vez por partida: se guarda que ya se avisó.
func _show_integrity_warning() -> void:
	if not _integrity_warning_pending or not GameFlow.is_playing():
		return
	if Tips.show_tip(&"integrity_warning"):
		_integrity_warning_pending = false
		TrustedTime.warned = true
		SaveManager.save_if_automatic()


# --- Mientras no estabas ---

func _on_offline_report_ready(report: Dictionary) -> void:
	_offline_report = report


func _show_offline_summary() -> void:
	if _offline_report.is_empty() or not GameFlow.is_playing():
		return
	var report: Dictionary = _offline_report
	_offline_report = {}
	_offline_summary.open(report)
