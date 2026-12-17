extends Node
## Estrellas (modo idle) y popularidad (modo activo).
## Solo hay un bono vivo a la vez: el del letrero con el que empezó el día.
## Si el día termina con un letrero distinto al de inicio, el bono del letrero nuevo
## empieza desde cero.
## El multiplicador es 1 + nivel * escalón. El escalón base está aquí; las mejoras lo
## modifican a través de Modifiers (STAR_STEP y POPULARITY_STEP).
## Al terminar cada día emite day_report_ready con un DayReport.

enum DayResult { BAD, REGULAR, EXCELLENT }

signal stars_changed(stars: int)
signal popularity_changed(level: int)
signal day_report_ready(report: DayReport)
## Se emite cada vez que cambia el bono vigente (nivel, letrero o escalón).
signal bonus_changed

## Nivel máximo de estrellas y de popularidad.
const MAX_LEVEL: int = 5
## Aporte base de cada nivel: 5 estrellas = 1.5x; popularidad al máximo = 2.0x.
const BASE_STAR_STEP: float = 0.1
const BASE_POPULARITY_STEP: float = 0.2
## Parte de los mini tacos del Rush que hay que atrapar: menos de REGULAR es una jornada
## mala; desde REGULAR, regular; desde EXCELLENT, excelente.
const RUSH_REGULAR_RATIO: float = 0.33
const RUSH_EXCELLENT_RATIO: float = 0.66
## Nombre con el que este sistema registra su modificador en Modifiers.
const BONUS_ID: StringName = &"restaurant"

var stars: int = 0
var popularity: int = 0

## Letrero al que pertenece el bono vigente (valores de DayCycle.Mode).
var _bonus_mode: int = DayCycle.Mode.ACTIVE
var _clicks_today: int = 0
## Total de tacos ganados al cierre del día anterior (o al abrir el día 1).
var _tacos_at_day_start: float = 0.0

## Reporte del último día terminado (se guarda para que el resumen reaparezca al cargar).
var _last_report: DayReport = null


func _ready() -> void:
	Wallet.clicked.connect(_on_clicked)
	DayCycle.day_started.connect(_on_day_started)
	DayCycle.day_finished.connect(_on_day_finished)
	Modifiers.stat_changed.connect(_on_stat_changed)
	_apply_bonus()
	SaveManager.register_section(&"bonus", self)
	SaveManager.game_loaded.connect(_on_game_loaded)


## Multiplicador que da el bono vigente (estrellas o popularidad).
func get_current_multiplier() -> float:
	return multiplier_for_level(get_level())


## Nivel del bono vigente: estrellas en descanso, popularidad en activo.
func get_level() -> int:
	return stars if _bonus_mode == DayCycle.Mode.IDLE else popularity


## Multiplicador que daría el bono vigente con este nivel (1 + nivel * escalón).
func multiplier_for_level(level: int) -> float:
	if _bonus_mode == DayCycle.Mode.IDLE:
		return 1.0 + level * Modifiers.get_value(Modifiers.STAR_STEP, BASE_STAR_STEP)
	return 1.0 + level * Modifiers.get_value(Modifiers.POPULARITY_STEP, BASE_POPULARITY_STEP)


## Nivel que tendría el bono vigente si la jornada terminara ahora (la interfaz lo muestra
## como "Mañana"). Fuera de la jornada, el nivel actual.
func get_projected_level() -> int:
	if DayCycle.state != DayCycle.State.RUNNING:
		return get_level()
	if DayCycle.mode != DayCycle.day_start_mode:
		return 0
	if DayCycle.mode == DayCycle.Mode.IDLE:
		return mini(stars + 1, MAX_LEVEL)
	# Antes del Rush todavía no se sabe: se muestra como que se mantiene.
	if Rush.state == Rush.State.WAITING:
		return popularity
	match _evaluate_day():
		DayResult.EXCELLENT:
			return mini(popularity + 1, MAX_LEVEL)
		DayResult.BAD:
			return 0
	return popularity


func _on_clicked() -> void:
	if DayCycle.state == DayCycle.State.RUNNING:
		_clicks_today += 1


func _on_day_started(day_number: int) -> void:
	_clicks_today = 0
	# El día 1 parte de lo ganado hasta ahora (la introducción no cuenta). Desde el día 2,
	# el contador de tacos arrancó al terminar el día anterior, para no perder lo ganado
	# durante el resumen.
	if day_number == 1:
		_tacos_at_day_start = Wallet.tacos_earned_total
	# Si el letrero cambió entre un día y otro (durante el resumen), el bono nuevo empieza de cero.
	if DayCycle.day_start_mode != _bonus_mode:
		_reset_to_mode(DayCycle.day_start_mode)
	_apply_bonus()


func _on_stat_changed(stat: StringName) -> void:
	# Si una mejora cambia el escalón, el bono vigente se recalcula al instante.
	if stat == Modifiers.STAR_STEP or stat == Modifiers.POPULARITY_STEP:
		_apply_bonus()


func _on_day_finished(day_number: int) -> void:
	var result: int = DayReport.NO_RESULT
	var was_reset: bool = false
	if DayCycle.mode != DayCycle.day_start_mode:
		# Empezó en un letrero y terminó en otro: el letrero nuevo empieza de cero.
		_reset_to_mode(DayCycle.mode)
		was_reset = true
	elif DayCycle.mode == DayCycle.Mode.IDLE:
		_set_stars(mini(stars + 1, MAX_LEVEL))
	else:
		result = _evaluate_day()
		match result:
			DayResult.EXCELLENT:
				_set_popularity(mini(popularity + 1, MAX_LEVEL))
			DayResult.BAD:
				_set_popularity(0)
			# REGULAR: se mantiene.
	_apply_bonus()

	var report := DayReport.new()
	report.day = day_number
	report.mode = DayCycle.mode
	report.tacos = Wallet.tacos_earned_total - _tacos_at_day_start
	report.clicks = _clicks_today
	report.rush_caught = Rush.caught
	report.rush_total = Rush.total
	report.rush_perfect = Rush.is_perfect() and result == DayResult.EXCELLENT
	report.result = result
	report.was_reset = was_reset
	report.bonus = get_current_multiplier()
	# El día siguiente cuenta desde aquí: lo que se gane con el resumen abierto será suyo.
	_tacos_at_day_start = Wallet.tacos_earned_total
	day_report_ready.emit(report)
	_last_report = report


## La jornada activa se mide con el Rush: qué parte de los mini tacos se atrapó.
func _evaluate_day() -> DayResult:
	return result_for_ratio(Rush.get_ratio())


## Resultado que corresponde a una parte atrapada del Rush (0 a 1).
func result_for_ratio(ratio: float) -> DayResult:
	if ratio >= RUSH_EXCELLENT_RATIO:
		return DayResult.EXCELLENT
	if ratio >= RUSH_REGULAR_RATIO:
		return DayResult.REGULAR
	return DayResult.BAD


## Pone en cero los dos bonos y deja como vigente el del letrero dado.
func _reset_to_mode(new_mode: int) -> void:
	_set_stars(0)
	_set_popularity(0)
	_bonus_mode = new_mode


func _set_stars(value: int) -> void:
	if value == stars:
		return
	stars = value
	stars_changed.emit(stars)


func _set_popularity(value: int) -> void:
	if value == popularity:
		return
	popularity = value
	popularity_changed.emit(popularity)


## Registra en Modifiers el bono vigente como multiplicador de la producción.
func _apply_bonus() -> void:
	Modifiers.set_modifier(Modifiers.TPS, BONUS_ID, Modifiers.Op.MULT, get_current_multiplier())
	bonus_changed.emit()


# --- Guardado ---

func save_data() -> Dictionary:
	return {
		"stars": stars,
		"popularity": popularity,
		"bonus_mode": _bonus_mode,
		"clicks_today": _clicks_today,
		"tacos_at_day_start": _tacos_at_day_start,
		"last_report": _last_report.to_dict() if _last_report != null else {},
	}


func load_data(data: Dictionary) -> void:
	stars = SaveManager.read_int(data, "stars", 0, 0, MAX_LEVEL)
	popularity = SaveManager.read_int(data, "popularity", 0, 0, MAX_LEVEL)
	_bonus_mode = SaveManager.read_int(data, "bonus_mode", DayCycle.Mode.ACTIVE, 0, DayCycle.Mode.size() - 1)
	_clicks_today = SaveManager.read_int(data, "clicks_today", 0)
	# Wallet ya cargó (va antes en Autoloads): este contador nunca supera lo ganado.
	_tacos_at_day_start = SaveManager.read_float(data, "tacos_at_day_start", 0.0, 0.0, Wallet.tacos_earned_total)
	var raw_report: Variant = data.get("last_report")
	_last_report = null
	if raw_report is Dictionary and not (raw_report as Dictionary).is_empty():
		_last_report = DayReport.new()
		_last_report.load_from(raw_report)


func _on_game_loaded() -> void:
	_apply_bonus()
	stars_changed.emit(stars)
	popularity_changed.emit(popularity)
	# Si se guardó con el resumen del día abierto, vuelve a mostrarse.
	if DayCycle.state == DayCycle.State.SUMMARY and _last_report != null:
		day_report_ready.emit(_last_report)


## Letrero al que pertenece el bono vigente (valores de DayCycle.Mode).
func get_bonus_mode() -> int:
	return _bonus_mode


## Progreso offline con el letrero en Abierto: se pierden los bonos. Devuelve el nivel perdido.
func lose_bonus_offline() -> int:
	var lost: int = get_level()
	_reset_to_mode(DayCycle.Mode.ACTIVE)
	_apply_bonus()
	return lost


## Progreso offline en Descanso: pasaron días completos. El bono queda en estrellas y la
## jornada en curso empieza a contar desde aquí.
func apply_offline_stars(new_stars: int) -> void:
	_set_popularity(0)
	_bonus_mode = DayCycle.Mode.IDLE
	_set_stars(clampi(new_stars, 0, MAX_LEVEL))
	_clicks_today = 0
	_tacos_at_day_start = Wallet.tacos_earned_total
	_last_report = null
	_apply_bonus()


## ¿Se perdería el bono vigente si la jornada termina con el letrero actual?
func is_bonus_at_risk() -> bool:
	if DayCycle.state != DayCycle.State.RUNNING or DayCycle.mode == DayCycle.day_start_mode:
		return false
	var level: int = stars if _bonus_mode == DayCycle.Mode.IDLE else popularity
	return level > 0
