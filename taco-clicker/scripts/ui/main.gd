extends Control

@onready var _shop_panel: Control = %ShopPanel
@onready var _shop_button: Button = %ShopButton


func _ready() -> void:
	_shop_panel.visible = false
	_shop_button.pressed.connect(_on_shop_button_pressed)
	# PROVISIONAL: sin tutorial, el día 1 arranca solo. El tutorial (Hito 4) sustituirá esta línea.
	DayCycle.begin_first_day()


func _on_shop_button_pressed() -> void:
	_shop_panel.visible = not _shop_panel.visible
	if _shop_panel.visible:
		_shop_panel.move_to_front()
