class_name TitleScreen
extends Control
## Pantalla de inicio. Solo informa qué eligió el jugador mediante señales: no arranca
## partidas ni carga nada (eso lo decide main.gd).
## Se muestra sola mientras GameFlow está en TITLE.

signal continue_requested
signal slots_requested
signal settings_requested
signal stats_requested

@onready var _continue_button: Button = %ContinueButton
@onready var _slots_button: Button = %SlotsButton
@onready var _settings_button: Button = %SettingsButton
@onready var _stats_button: Button = %StatsButton
@onready var _quit_button: Button = %QuitButton


func _ready() -> void:
	_continue_button.pressed.connect(continue_requested.emit)
	_slots_button.pressed.connect(slots_requested.emit)
	_quit_button.pressed.connect(GameFlow.quit_game)
	_settings_button.pressed.connect(settings_requested.emit)
	_stats_button.pressed.connect(stats_requested.emit)
	GameFlow.state_changed.connect(_on_flow_state_changed)
	SaveManager.slots_changed.connect(_refresh_buttons)
	_sync_visibility()


func _on_flow_state_changed(_new_state: GameFlow.State) -> void:
	_sync_visibility()


func _sync_visibility() -> void:
	visible = GameFlow.state == GameFlow.State.TITLE
	_refresh_buttons()


## Continuar solo se enciende si hay alguna partida legible que cargar.
func _refresh_buttons() -> void:
	if visible:
		_continue_button.disabled = SaveManager.get_latest_slot() == 0
