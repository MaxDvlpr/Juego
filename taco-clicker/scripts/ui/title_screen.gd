class_name TitleScreen
extends Control
## Pantalla de inicio. Solo informa qué eligió el jugador mediante señales: no arranca
## partidas ni carga nada (eso lo decide main.gd).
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
	_quit_button.pressed.connect(GameFlow.quit_game)
	# PROVISIONAL: se enciende cuando existan los ajustes (paso 4).
	_settings_button.disabled = true
	GameFlow.state_changed.connect(_on_flow_state_changed)
	_sync_visibility()


func _on_flow_state_changed(_new_state: GameFlow.State) -> void:
	_sync_visibility()


func _sync_visibility() -> void:
	visible = GameFlow.state == GameFlow.State.TITLE
	if visible:
		_refresh_buttons()


## PROVISIONAL (hasta el gestor de partidas, fase 3C): hay un solo hueco. Con partida
## guardada solo se puede continuar, para no sobrescribirla por error.
func _refresh_buttons() -> void:
	var has_save: bool = SaveManager.slot_exists(SaveManager.PROVISIONAL_SLOT)
	_continue_button.disabled = not has_save
	_new_game_button.disabled = has_save
