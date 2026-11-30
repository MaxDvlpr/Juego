extends Label
## Muestra la producción total por segundo bajo el contador de tacos.


func _ready() -> void:
	GameState.production_changed.connect(_on_production_changed)
	_refresh()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_refresh()


func _on_production_changed(_tps: float) -> void:
	_refresh()


func _refresh() -> void:
	text = tr("TPS_LABEL").format({"rate": NumberFormat.rate(GameState.tacos_per_second)})
