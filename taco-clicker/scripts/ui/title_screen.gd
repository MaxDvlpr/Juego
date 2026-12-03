class_name TitleScreen
extends Control
## Pantalla de inicio. Solo informa qué eligió el jugador mediante señales: no arranca
## partidas ni carga nada (eso lo decide main.gd y, más adelante, el guardado).
## Se muestra sola mientras GameFlow está en TITLE.

signal new_game_requested
signal continue_requested

@onready var _new_game_button: Button = %NewGameButton
@onready var _continue_button: Button = %ContinueButton
@onready var _settings_button: Button = %SettingsButton
@onready var _quit_button: Button = %QuitButton


func _ready() -> void:
	_new_game_button.pressed.connect(new_game_requested.emit)
	_continue_button.pressed.connect(continue_requested.emit)
	_quit_button.pressed.connect(get_tree().quit)
	# PROVISIONAL: se encienden cuando existan el guardado (paso 3) y los ajustes (paso 4).
	_continue_button.disabled = true
	_settings_button.disabled = true
	GameFlow.state_changed.connect(_on_flow_state_changed)
	_sync_visibility()


func _on_flow_state_changed(_new_state: GameFlow.State) -> void:
	_sync_visibility()


func _sync_visibility() -> void:
	visible = GameFlow.state == GameFlow.State.TITLE
