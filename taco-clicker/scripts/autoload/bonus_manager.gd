extends Node
## Popularidad: el bono que se gana jugando bien el Rush. Multiplica la producción de forma
## permanente hasta el siguiente Rush y cambia sola al terminar cada uno:
## excelente (o perfecto) sube un nivel, regular la mantiene y malo la baja un nivel.
## El multiplicador es 1 + nivel * escalón; las mejoras suben el escalón (POPULARITY_STEP).
## Al terminar cada día emite day_report_ready con un DayReport.

enum DayResult { BAD, REGULAR, EXCELLENT }

signal popularity_changed(level: int)
signal day_report_ready(report: DayReport)
## Se emite cada vez que cambia el bono (nivel o escalón).
signal bonus_changed

const MAX_LEVEL: int = 5
## Aporte base de cada nivel: con 5, la producción es x2.
const BASE_POPULARITY_STEP: float = 0.2
## Parte de los mini tacos del Rush que hay que atrapar: menos de REGULAR es una jornada
## mala; desde REGULAR, regular; desde EXCELLENT, excelente.
const RUSH_REGULAR_RATIO: float = 0.33
const RUSH_EXCELLENT_RATIO: float = 0.66
## Nombre con el que este sistema registra su modificador en Modifiers.
const BONUS_ID: StringName = &"restaurant"

var popularity: int = 0

var _clicks_today: int = 0
## Total de tacos ganados al cierre del día anterior (o al abrir el día 1).
var _tacos_at_day_start: float = 0.0


func _ready() -> void:
	Wallet.clicked.connect(_on_clicked)
	DayCycle.day_started.connect(_on_day_started)
	DayCycle.day_finished.connect(_on_day_finished)
	Rush.finished.connect(_on_rush_finished)
	Modifiers.stat_changed.connect(_on_stat_changed)
	_apply_bonus()
	SaveManager.register_section(&"bonus", self)
	SaveManager.game_loaded.connect(_on_game_loaded)


func get_current_multiplier() -> float:
	return multiplier_for_level(popularity)


## Multiplicador que da un nivel de popularidad (1 + nivel * escalón).
func multiplier_for_level(level: int) -> float:
	return 1.0 + level * Modifiers.get_value(Modifiers.POPULARITY_STEP, BASE_POPULARITY_STEP)


## Resultado que corresponde a una parte atrapada del Rush (0 a 1).
func result_for_ratio(ratio: float) -> DayResult:
	if ratio >= RUSH_EXCELLENT_RATIO:
		return DayResult.EXCELLENT
	if ratio >= RUSH_REGULAR_RATIO:
		return DayResult.REGULAR
	return DayResult.BAD


## Nivel al que pasa la popularidad si el Rush termina con esta parte atrapada.
func level_after_rush(ratio: float) -> int:
	match result_for_ratio(ratio):
		DayResult.EXCELLENT:
			return mini(popularity + 1, MAX_LEVEL)
		DayResult.BAD:
			return maxi(popularity - 1, 0)
	return popularity


## Lo ganado mientras el jugador no estaba no cuenta en el informe del día en curso.
func exclude_from_day(tacos: float) -> void:
	_tacos_at_day_start += tacos


func _on_clicked() -> void:
	if DayCycle.state == DayCycle.State.RUNNING:
		_clicks_today += 1


func _on_rush_finished(_caught: int, _total: int) -> void:
	_set_popularity(level_after_rush(Rush.get_ratio()))
	_apply_bonus()


func _on_day_started(day_number: int) -> void:
	_clicks_today = 0
	# El día 1 parte de lo ganado hasta ahora (la introducción no cuenta).
	if day_number == 1:
		_tacos_at_day_start = Wallet.tacos_earned_total


func _on_stat_changed(stat: StringName) -> void:
	# Si una mejora cambia el escalón, el bono se recalcula al instante.
	if stat == Modifiers.POPULARITY_STEP:
		_apply_bonus()


func _on_day_finished(day_number: int) -> void:
	var report := DayReport.new()
	report.day = day_number
	report.tacos = maxf(Wallet.tacos_earned_total - _tacos_at_day_start, 0.0)
	report.clicks = _clicks_today
	report.rush_caught = Rush.caught
	report.rush_total = Rush.total
	report.rush_perfect = Rush.is_perfect()
	if Rush.total > 0:
		report.result = result_for_ratio(Rush.get_ratio())
	_tacos_at_day_start = Wallet.tacos_earned_total
	day_report_ready.emit(report)


func _set_popularity(value: int) -> void:
	if value == popularity:
		return
	popularity = value
	popularity_changed.emit(popularity)


## Registra en Modifiers la popularidad como multiplicador de la producción.
func _apply_bonus() -> void:
	Modifiers.set_modifier(Modifiers.TPS, BONUS_ID, Modifiers.Op.MULT, get_current_multiplier())
	bonus_changed.emit()


# --- Guardado ---

func save_data() -> Dictionary:
	return {
		"popularity": popularity,
		"clicks_today": _clicks_today,
		"tacos_at_day_start": _tacos_at_day_start,
	}


func load_data(data: Dictionary) -> void:
	popularity = SaveManager.read_int(data, "popularity", 0, 0, MAX_LEVEL)
	_clicks_today = SaveManager.read_int(data, "clicks_today", 0)
	# Wallet ya cargó (va antes en Autoloads): este contador nunca supera lo ganado.
	_tacos_at_day_start = SaveManager.read_float(data, "tacos_at_day_start", 0.0, 0.0, Wallet.tacos_earned_total)


func _on_game_loaded() -> void:
	_apply_bonus()
	popularity_changed.emit(popularity)
