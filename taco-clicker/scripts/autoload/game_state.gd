extends Node

signal tacos_changed(new_amount: float)

var tacos: float = 1008999.0


func add_tacos(amount: float) -> void:
	tacos += amount
	tacos_changed.emit(tacos)
