class_name SlotsScreen
extends Control
## Pantalla Partidas: lista con scroll de huecos. Solo informa qué quiere el jugador
## (cargar, crear o borrar); main.gd lo ejecuta. Se abre con open() y se cierra con
## Volver o Esc. La lista sale de SaveManager.SLOT_COUNT.

signal load_requested(slot: int)
signal create_requested(slot: int)
signal delete_requested(slot: int)

const SLOT_CARD: PackedScene = preload("res://scenes/ui/slot_card.tscn")

@onready var _list: VBoxContainer = %List
@onready var _back_button: Button = %BackButton

var _cards: Array[SlotCard] = []


func _ready() -> void:
	hide()
	_back_button.pressed.connect(close)
	for slot: int in range(1, SaveManager.SLOT_COUNT + 1):
		var card: SlotCard = SLOT_CARD.instantiate()
		_list.add_child(card)
		card.setup(slot)
		card.primary_pressed.connect(_on_primary_pressed)
		card.delete_pressed.connect(delete_requested.emit)
		_cards.append(card)
	SaveManager.slots_changed.connect(_refresh)


func open() -> void:
	show()
	_refresh()


func close() -> void:
	hide()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"cancel"):
		close()
		get_viewport().set_input_as_handled()


func _on_primary_pressed(slot: int) -> void:
	if SaveManager.slot_exists(slot):
		load_requested.emit(slot)
	else:
		create_requested.emit(slot)


func _refresh() -> void:
	if not visible:
		return
	for card: SlotCard in _cards:
		card.refresh()
