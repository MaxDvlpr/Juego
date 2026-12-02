extends HBoxContainer
## Barra de título de una ventana: arrastrarla mueve la ventana; la X la cierra.
## "La ventana" es el nodo raíz de la escena donde vive esta barra (owner).
## La ventana nunca sale de la pantalla: se reajusta al arrastrar, al abrirse y al
## cambiar de tamaño.

@onready var _window: Control = owner as Control
@onready var _close_button: Button = %CloseButton

var _dragging: bool = false
var _grab_offset: Vector2 = Vector2.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_close_button.pressed.connect(_on_close_pressed)
	_window.resized.connect(_keep_window_inside)
	_window.visibility_changed.connect(_on_window_visibility_changed)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.button_index == MOUSE_BUTTON_LEFT:
			_dragging = button.pressed
			if _dragging:
				_window.move_to_front()
				_grab_offset = _window.get_global_mouse_position() - _window.global_position
	elif event is InputEventMouseMotion and _dragging:
		_move_window(_window.get_global_mouse_position() - _grab_offset)


func _on_window_visibility_changed() -> void:
	if _window.visible:
		_keep_window_inside()


func _keep_window_inside() -> void:
	_move_window(_window.global_position)


func _move_window(target: Vector2) -> void:
	# La ventana no puede salirse de la pantalla del juego.
	var bounds: Vector2 = get_viewport_rect().size - _window.size
	_window.global_position = Vector2(
		roundf(clampf(target.x, 0.0, maxf(bounds.x, 0.0))),
		roundf(clampf(target.y, 0.0, maxf(bounds.y, 0.0)))
	)


func _on_close_pressed() -> void:
	_window.hide()
