extends Button
## Letrero Abierto/Descanso: alterna entre modo activo e idle.
## Si el cambio pone en juego un bono, muestra el consejo correspondiente.


func _ready() -> void:
	pressed.connect(_on_pressed)
	DayCycle.mode_changed.connect(_on_mode_changed)
	_refresh()


## Al cambiar el idioma en caliente, el texto se vuelve a traducir.
## is_node_ready() evita que corra antes de _ready (la notificación llega al entrar al árbol).
func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_refresh()


func _on_pressed() -> void:
	if DayCycle.mode == DayCycle.Mode.ACTIVE:
		DayCycle.set_mode(DayCycle.Mode.IDLE)
	else:
		DayCycle.set_mode(DayCycle.Mode.ACTIVE)
	_check_bonus_tip()


func _on_mode_changed(_new_mode: int) -> void:
	_refresh()


## Solo pinta el texto. Se llama al cambiar de modo, al cargar y al cambiar de idioma.
func _refresh() -> void:
	text = tr("SIGN_ACTIVE") if DayCycle.mode == DayCycle.Mode.ACTIVE else tr("SIGN_IDLE")


## Solo tras pulsar el letrero: si el bono está en riesgo, se explica por qué.
func _check_bonus_tip() -> void:
	if not BonusManager.is_bonus_at_risk():
		return
	var idle: bool = BonusManager.get_bonus_mode() == DayCycle.Mode.IDLE
	Tips.show_tip(&"sign_change", self, {
		"kind": tr("TIP_BONUS_STARS" if idle else "TIP_BONUS_POPULARITY"),
		"bonus": "x%s" % snappedf(BonusManager.get_current_multiplier(), 0.01),
	})
