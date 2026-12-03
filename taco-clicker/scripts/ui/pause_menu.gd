class_name PauseMenu
extends Control
## Menú de pausa. Se muestra solo mientras GameFlow está en PAUSED.
## Reanudar y guardar usan GameFlow y SaveManager. "Salir al inicio" solo se pide por
## señal: main.gd decide si hay que preguntar si guardar antes.

signal exit_requested

@onready var _resume_button: Button = %ResumeButton
@onready var _save_button: Button = %SaveButton
@onready var _settings_button: Button = %SettingsButton
@onready var _exit_button: Button = %ExitButton


func _ready() -> void:
	_resume_button.pressed.connect(GameFlow.toggle_pause)
	_save_button.pressed.connect(SaveManager.save_current)
	_exit_button.pressed.connect(exit_requested.emit)
	# PROVISIONAL: se enciende cuando existan los ajustes (paso 4).
	_settings_button.disabled = true
	GameFlow.state_changed.connect(_on_flow_state_changed)
	_sync_visibility()


func _on_flow_state_changed(_new_state: GameFlow.State) -> void:
	_sync_visibility()


func _sync_visibility() -> void:
	visible = GameFlow.state == GameFlow.State.PAUSED
	if visible:
		# Sin partida en curso (por ejemplo durante el tutorial) no hay nada que guardar.
		_save_button.disabled = SaveManager.current_slot == 0
