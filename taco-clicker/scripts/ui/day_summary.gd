extends Control
## Aviso breve al terminar cada día: qué día fue y cuántos tacos se ganaron. No detiene
## nada. Solo muestra el informe que emite BonusManager.

const TOAST_SECONDS: float = 3.0
const TOAST_FADE_SECONDS: float = 0.5

var _toast_tween: Tween

@onready var _toast: Label = %Toast


func _ready() -> void:
	_toast.hide()
	BonusManager.day_report_ready.connect(_on_report_ready)


func _on_report_ready(report: DayReport) -> void:
	_toast.text = tr("SUMMARY_TOAST").format({
		"day": report.day,
		"amount": NumberFormat.short(report.tacos),
	})
	_toast.modulate.a = 1.0
	_toast.show()
	if _toast_tween:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_interval(TOAST_SECONDS)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, TOAST_FADE_SECONDS)
	_toast_tween.tween_callback(_toast.hide)
