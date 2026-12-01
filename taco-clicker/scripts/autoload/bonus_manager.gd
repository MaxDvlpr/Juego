extends Node
## Estrellas (modo idle) y popularidad (modo activo).
## Solo hay un bono vivo a la vez: el del letrero con el que empezó el día.
## Si el día termina con un letrero distinto al de inicio, el bono del letrero nuevo
## empieza desde cero.
## Al terminar cada día emite day_report_ready con los datos del resumen.

enum DayResult { BAD, REGULAR, EXCELLENT }

signal stars_changed(stars: int)
signal popularity_changed(level: int)
## report: day, mode, tacos, clicks, result (-1 si no se evaluó), was_reset, bonus.
signal day_report_ready(report: Dictionary)

## Multiplicador según el número de estrellas (índice 0 a 5).
const STAR_MULTIPLIERS: Array[float] = [1.0, 1.1, 1.2, 1.3, 1.4, 1.5]
## Multiplicador según el nivel de popularidad (índice 0 a 5).
const POPULARITY_MULTIPLIERS: Array[float] = [1.0, 1.2, 1.4, 1.6, 1.8, 2.0]
## PROVISIONAL (hasta el Rush, Hito 5): clics por jornada para cada resultado.
const CLICKS_EXCELLENT: int = 150
const CLICKS_REGULAR: int = 50
## Nombre con el que este sistema registra su bono en GameState.
const BONUS_ID: StringName = &"restaurant"

var stars: int = 0
var popularity: int = 0

## Letrero al que pertenece el bono vigente (valores de DayCycle.Mode).
var _bonus_mode: int = DayCycle.Mode.ACTIVE
var _clicks_today: int = 0
var _tacos_at_day_start: float = 0.0


func _ready() -> void:
	GameState.clicked.connect(_on_clicked)
	DayCycle.day_started.connect(_on_day_started)
	DayCycle.day_finished.connect(_on_day_finished)
	_apply_bonus()


func _on_clicked() -> void:
	if DayCycle.state == DayCycle.State.RUNNING:
		_clicks_today += 1


func _on_day_started(_day_number: int) -> void:
	_clicks_today = 0
	_tacos_at_day_start = GameState.tacos_earned_total
	# Si el letrero cambió entre un día y otro (durante el resumen), el bono nuevo empieza de cero.
	if DayCycle.day_start_mode != _bonus_mode:
		_reset_to_mode(DayCycle.day_start_mode)
	_apply_bonus()


func _on_day_finished(day_number: int) -> void:
	var result: int = -1
	var was_reset: bool = false
	if DayCycle.mode != DayCycle.day_start_mode:
		# Empezó en un letrero y terminó en otro: el letrero nuevo empieza de cero.
		_reset_to_mode(DayCycle.mode)
		was_reset = true
	elif DayCycle.mode == DayCycle.Mode.IDLE:
		_set_stars(mini(stars + 1, STAR_MULTIPLIERS.size() - 1))
	else:
		result = _evaluate_day()
		match result:
			DayResult.EXCELLENT:
				_set_popularity(mini(popularity + 1, POPULARITY_MULTIPLIERS.size() - 1))
			DayResult.BAD:
				_set_popularity(0)
			# REGULAR: se mantiene.
	_apply_bonus()
	day_report_ready.emit({
		"day": day_number,
		"mode": DayCycle.mode,
		"tacos": GameState.tacos_earned_total - _tacos_at_day_start,
		"clicks": _clicks_today,
		"result": result,
		"was_reset": was_reset,
		"bonus": GameState.get_global_multiplier(),
	})


## PROVISIONAL: sustituir por el criterio real cuando exista el Rush.
func _evaluate_day() -> DayResult:
	if _clicks_today >= CLICKS_EXCELLENT:
		return DayResult.EXCELLENT
	if _clicks_today >= CLICKS_REGULAR:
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


## Registra en GameState el bono vigente (el del letrero con el que empezó el día).
func _apply_bonus() -> void:
	if _bonus_mode == DayCycle.Mode.IDLE:
		GameState.set_bonus(BONUS_ID, STAR_MULTIPLIERS[stars])
	else:
		GameState.set_bonus(BONUS_ID, POPULARITY_MULTIPLIERS[popularity])
