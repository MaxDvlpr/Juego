extends Button
## Letrero Abierto/Descanso: alterna entre modo activo e idle.


func _ready() -> void:
	pressed.connect(_on_pressed)
	DayCycle.mode_changed.connect(_on_mode_changed)
	_refresh()


func _on_pressed() -> void:
	if DayCycle.mode == DayCycle.Mode.ACTIVE:
		DayCycle.set_mode(DayCycle.Mode.IDLE)
	else:
		DayCycle.set_mode(DayCycle.Mode.ACTIVE)


func _on_mode_changed(_new_mode: int) -> void:
	_refresh()


func _refresh() -> void:
	if DayCycle.mode == DayCycle.Mode.ACTIVE:
		text = tr("SIGN_ACTIVE")
	else:
		text = tr("SIGN_IDLE")

	if BonusManager.is_bonus_at_risk():
		var idle: bool = BonusManager.get_bonus_mode() == DayCycle.Mode.IDLE
		Tips.show_tip(&"sign_change", self, {
			"kind": tr("TIP_BONUS_STARS" if idle else "TIP_BONUS_POPULARITY"),
			"bonus": "x%s" % snappedf(BonusManager.get_current_multiplier(), 0.01),
		})
