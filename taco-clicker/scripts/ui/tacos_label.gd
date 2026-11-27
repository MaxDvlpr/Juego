extends Label


func _ready() -> void:
	GameState.tacos_changed.connect(_on_tacos_changed)
	_on_tacos_changed(GameState.tacos)


func _on_tacos_changed(new_amount: float) -> void:
	text = "Tacos: %d" % int(new_amount)
