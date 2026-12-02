extends Control

@onready var _shop_panel: Control = %ShopPanel
@onready var _shop_button: Button = %ShopButton


func _ready() -> void:
	_shop_panel.visible = false
	_shop_button.pressed.connect(_toggle_shop)
	# PROVISIONAL: sin pantalla de inicio ni tutorial, la partida arranca sola.
	# La pantalla de inicio (paso 2) y el tutorial sustituirán estas dos líneas.
	GameFlow.set_state(GameFlow.State.PLAYING)
	DayCycle.begin_first_day()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_shop"):
		_toggle_shop()
		get_viewport().set_input_as_handled()


func _toggle_shop() -> void:
	_shop_panel.visible = not _shop_panel.visible
	if _shop_panel.visible:
		_shop_panel.move_to_front()
