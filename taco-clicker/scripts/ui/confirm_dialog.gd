class_name ConfirmDialog
extends Control
## Pregunta con hasta tres respuestas. Solo informa qué eligió el jugador (answered):
## quien pregunta decide qué hacer. Esc equivale a Cancelar (o a No si no hay Cancelar).

enum Choice { YES, NO, CANCEL }

signal answered(choice: Choice)

@onready var _message_label: Label = %MessageLabel
@onready var _yes_button: Button = %YesButton
@onready var _no_button: Button = %NoButton
@onready var _cancel_button: Button = %CancelButton


func _ready() -> void:
	hide()
	_yes_button.pressed.connect(_answer.bind(Choice.YES))
	_no_button.pressed.connect(_answer.bind(Choice.NO))
	_cancel_button.pressed.connect(_answer.bind(Choice.CANCEL))


## Muestra la pregunta. `message_key` es una clave de traducción; `values` rellena sus {marcas}.
func ask(message_key: String, allow_cancel: bool = true, values: Dictionary = {}) -> void:
	_message_label.text = tr(message_key).format(values)
	_cancel_button.visible = allow_cancel
	show()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"cancel"):
		# Se consume aquí para que Esc no llegue a GameFlow y pause.
		_answer(Choice.CANCEL if _cancel_button.visible else Choice.NO)
		get_viewport().set_input_as_handled()


func _answer(choice: Choice) -> void:
	hide()
	answered.emit(choice)
