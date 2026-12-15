extends Control
## Resumen del día.
## Modo activo: panel con el botón "Siguiente día" (la producción espera).
## Modo idle: aviso breve que no bloquea nada.
## Solo muestra el informe que emite BonusManager; no calcula nada.

const TOAST_SECONDS: float = 3.0
const TOAST_FADE_SECONDS: float = 0.5
## Claves de traducción en el orden de BonusManager.DayResult: BAD, REGULAR, EXCELLENT.
const RESULT_KEYS: Array[String] = [
	"SUMMARY_RESULT_BAD",
	"SUMMARY_RESULT_REGULAR",
	"SUMMARY_RESULT_EXCELLENT",
]

@onready var _panel: PanelContainer = %Panel
@onready var _title_label: Label = %TitleLabel
@onready var _tacos_label: Label = %TacosLabel
@onready var _clicks_label: Label = %ClicksLabel
@onready var _result_label: Label = %ResultLabel
@onready var _bonus_label: Label = %BonusLabel
@onready var _note_label: Label = %NoteLabel
@onready var _next_button: Button = %NextButton
@onready var _toast: Label = %Toast

var _toast_tween: Tween


func _ready() -> void:
	_panel.hide()
	_toast.hide()
	BonusManager.day_report_ready.connect(_on_report_ready)
	DayCycle.day_started.connect(_on_day_started)
	DayCycle.state_changed.connect(_on_day_state_changed)
	_next_button.pressed.connect(_on_next_pressed)


func _on_report_ready(report: DayReport) -> void:
	if report.mode == DayCycle.Mode.IDLE:
		_show_toast(report)
	else:
		_show_panel(report)


func _on_day_started(_day_number: int) -> void:
	# Cubre "Siguiente día" y el caso de pasar a idle con el resumen abierto.
	_panel.hide()


func _on_next_pressed() -> void:
	DayCycle.next_day()


func _show_panel(report: DayReport) -> void:
	var evaluated: bool = report.result != DayReport.NO_RESULT
	_title_label.text = tr("SUMMARY_TITLE").format({"day": report.day})
	_tacos_label.text = tr("SUMMARY_TACOS").format({"amount": _format_tacos(report.tacos)})
	if report.rush_total > 0:
		_clicks_label.text = tr("SUMMARY_RUSH").format({"caught": report.rush_caught, "total": report.rush_total})
	else:
		_clicks_label.text = tr("SUMMARY_CLICKS").format({"count": report.clicks})
	_result_label.visible = evaluated
	if evaluated:
		_result_label.text = tr("SUMMARY_RESULT_PERFECT") if report.rush_perfect else tr(RESULT_KEYS[report.result])
	_bonus_label.text = tr("SUMMARY_BONUS").format({"bonus": _format_bonus(report.bonus)})
	_note_label.visible = report.was_reset
	_note_label.text = tr("SUMMARY_RESET_NOTE")
	_next_button.text = tr("SUMMARY_NEXT")
	_panel.show()


func _show_toast(report: DayReport) -> void:
	_toast.text = tr("SUMMARY_TOAST").format({
		"day": report.day,
		"amount": _format_tacos(report.tacos),
	})
	_toast.modulate.a = 1.0
	_toast.show()
	if _toast_tween:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_interval(TOAST_SECONDS)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, TOAST_FADE_SECONDS)
	_toast_tween.tween_callback(_toast.hide)


func _format_tacos(amount: float) -> String:
	return NumberFormat.short(amount)


func _format_bonus(bonus: float) -> String:
	return str(snappedf(bonus, 0.01))


## Al cargar otra partida, el panel de un resumen anterior no debe quedarse abierto.
## (Si la partida cargada también estaba en el resumen, BonusManager lo vuelve a mostrar.)
func _on_day_state_changed(new_state: DayCycle.State) -> void:
	if new_state != DayCycle.State.SUMMARY:
		_panel.hide()
