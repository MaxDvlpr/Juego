extends Node
## Registro del día: cuenta lo que se gana en cada jornada y, al terminarla, emite
## day_report_ready con un DayReport (lo usan el aviso de fin de día y las estadísticas).

signal day_report_ready(report: DayReport)

## Total de tacos ganados al empezar el día en curso.
var _tacos_at_day_start: float = 0.0


func _ready() -> void:
	DayCycle.day_started.connect(_on_day_started)
	DayCycle.day_finished.connect(_on_day_finished)
	SaveManager.register_section(&"day_log", self)


## Lo ganado mientras el jugador no estaba no cuenta en el informe del día en curso.
func exclude_from_day(tacos: float) -> void:
	_tacos_at_day_start += tacos


func _on_day_started(_day_number: int) -> void:
	_tacos_at_day_start = Wallet.tacos_earned_total


func _on_day_finished(day_number: int) -> void:
	var report := DayReport.new()
	report.day = day_number
	report.tacos = maxf(Wallet.tacos_earned_total - _tacos_at_day_start, 0.0)
	day_report_ready.emit(report)


# --- Guardado ---

func save_data() -> Dictionary:
	return {"tacos_at_day_start": _tacos_at_day_start}


func load_data(data: Dictionary) -> void:
	# Wallet ya cargó (va antes en Autoloads): este contador nunca supera lo ganado.
	var earned: float = Wallet.tacos_earned_total
	_tacos_at_day_start = SaveManager.read_float(data, "tacos_at_day_start", earned, 0.0, earned)
