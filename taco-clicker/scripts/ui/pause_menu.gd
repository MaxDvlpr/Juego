class_name PauseMenu
extends Control
## Menú de pausa. Se muestra solo mientras GameFlow está en PAUSED.
## Reanudar usa GameFlow: este menú no pausa ni reanuda nada por su cuenta.

@onready var _resume_button: Button = %ResumeButton
@onready var _settings_button: Button = %SettingsButton
@onready var _quit_button: Button = %QuitButton


func _ready() -> void:
	_resume_button.pressed.connect(GameFlow.toggle_pause)
	_quit_button.pressed.connect(GameFlow.quit_game)
	# PROVISIONAL: se enciende cuando existan los ajustes (paso 4).
	_settings_button.disabled = true
	GameFlow.state_changed.connect(_on_flow_state_changed)
	_sync_visibility()


func _on_flow_state_changed(_new_state: GameFlow.State) -> void:
	_sync_visibility()


func _sync_visibility() -> void:
	visible = GameFlow.state == GameFlow.State.PAUSED
