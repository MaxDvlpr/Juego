extends Control

@onready var _shop_panel: Control = %ShopPanel
@onready var _shop_button: Button = %ShopButton
@onready var _title_screen: TitleScreen = %TitleScreen


func _ready() -> void:
	_shop_panel.visible = false
	_shop_button.pressed.connect(_toggle_shop)
	_title_screen.new_game_requested.connect(_on_new_game_requested)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_shop"):
		_toggle_shop()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"cancel") and _shop_panel.visible:
		# Esc cierra primero la ventana abierta; si no hay ninguna, llega a GameFlow y pausa.
		_shop_panel.hide()
		get_viewport().set_input_as_handled()


func _on_new_game_requested() -> void:
	GameFlow.set_state(GameFlow.State.PLAYING)
	# PROVISIONAL: sin tutorial, el día 1 arranca solo al empezar la partida.
	# El tutorial (Hito 4) sustituirá esta línea.
	DayCycle.begin_first_day()


func _toggle_shop() -> void:
	_shop_panel.visible = not _shop_panel.visible
	if _shop_panel.visible:
		_shop_panel.move_to_front()
