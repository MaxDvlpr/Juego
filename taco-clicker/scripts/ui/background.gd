extends ColorRect
## Fondo provisional: un color por fase del día (hasta el arte final, Hito 6).

## El orden debe coincidir con DayCycle.Phase: mañana, tarde, atardecer, noche.
const PHASE_COLORS: Array[Color] = [
	Color("f2d28b"),
	Color("7ec8e3"),
	Color("e0703a"),
	Color("1b1f4a"),
]
const FADE_SECONDS: float = 1.0

var _tween: Tween


func _ready() -> void:
	color = PHASE_COLORS[DayCycle.phase]
	DayCycle.phase_changed.connect(_on_phase_changed)


func _on_phase_changed(new_phase: int) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "color", PHASE_COLORS[new_phase], FADE_SECONDS)
