extends Label
## Número principal de tacos (formato compact). Se rehace al cambiar el idioma.

var _amount: float = 0.0


func _ready() -> void:
	GameState.tacos_changed.connect(_on_tacos_changed)
	_amount = GameState.tacos
	_refresh()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED:
		_refresh()


func _on_tacos_changed(new_amount: float) -> void:
	_amount = new_amount
	_refresh()


func _refresh() -> void:
	text = NumberFormat.compact(_amount)
