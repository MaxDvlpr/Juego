extends Node
## El Rush de las 2 de la tarde: durante una hora del reloj del juego (40 s reales) van
## apareciendo mini tacos en el centro de la pantalla. Cada uno atrapado sube el multiplicador
## del clic y de la producción mientras dure el Rush; la parte atrapada decide la jornada.
## Solo ocurre en jornadas que empezaron en modo activo y mientras el letrero siga en Abierto.
##
## Ritmo: los mini tacos se reparten por los 40 s con una curva exponencial: muchos al
## principio y una cola que se va espaciando hasta el final. Si al terminar la parte atrapada
## da una jornada excelente, el Rush se alarga unos segundos de premio: ya no salen tacos,
## pero el multiplicador sigue. La primera mitad del premio es el recuento; al terminarla, si
## se atraparon todos los mini tacos del Rush, es una jornada perfecta y el multiplicador se
## duplica la segunda mitad. Las mejoras alargan el premio (las dos mitades por igual). Las mejoras futuras pueden añadir mini tacos de regalo:
## aparecen, pero no cuentan en el total (se puede llegar a 35/30).
## No conoce la interfaz: avisa con señales y RushLayer dibuja los tacos.

signal started(total: int)
signal taco_spawned(index: int, at: Vector2, lifetime: float)
signal taco_caught(index: int, caught: int, multiplier: float)
## Empieza el premio por jornada excelente.
signal bonus_time_started(seconds: float)
## A mitad del premio, si se atraparon todos: jornada perfecta.
signal perfect_started(multiplier: float)
signal finished(caught: int, total: int)

enum State { WAITING, RUNNING, DONE }

const START_HOUR: float = 14.0
## Cinco minutos antes del primer Rush aparece su lección (una vez por partida).
const INTRO_HOUR: float = START_HOUR - 5.0 / 60.0
## Duración en segundos reales (una hora del reloj del juego).
const DURATION_SECONDS: float = 40.0
## Segundos de premio si la jornada sale excelente (las mejoras los suben con Modifiers).
## La mitad es el recuento; la otra mitad, la distinción (×2 si es perfecta).
const BASE_BONUS_SECONDS: float = 5.0
## Cuánto multiplica el bono del Rush una jornada perfecta.
const PERFECT_MULTIPLIER: float = 2.0
## Si se carga una partida (o se salta el tiempo) más allá de esto, el Rush se da por perdido.
const LATE_START_HOURS: float = 0.1
## Cantidad de mini tacos (al azar entre estos valores; las mejoras los suben con Modifiers).
const BASE_MIN_TACOS: float = 25.0
const BASE_MAX_TACOS: float = 50.0
## Cuánto suma al multiplicador cada mini taco atrapado.
const BASE_STEP: float = 0.2
## Qué tan rápido decae el ritmo: con 2.0, cerca de la mitad sale en el primer cuarto.
const DECAY: float = 2.0
## Segundos reales que dura cada mini taco en pantalla.
const TACO_LIFETIME: float = 2.5
## Zona donde aparecen: 320x180 centrada en la pantalla de 640x360.
const AREA_SIZE := Vector2(320.0, 180.0)
const SCREEN_SIZE := Vector2(640.0, 360.0)
## Fuente con la que el Rush registra su multiplicador en Modifiers.
const SOURCE: StringName = &"rush"

var state: State = State.WAITING
## ¿Ya se vio la lección del Rush en esta partida? (la pone main.gd al mostrarla)
var intro_seen: bool = false
## Mini tacos que cuentan para el resultado (los de regalo no suman aquí).
var total: int = 0
var caught: int = 0

var _start_hour: float = 0.0
var _spawned: int = 0
## true durante los segundos de premio, y cuánto dura este premio.
var _bonus_time: bool = false
var _bonus_seconds: float = 0.0
## true si la jornada salió perfecta (se queda hasta el día siguiente, para el resumen).
var _perfect: bool = false
var _perfect_checked: bool = false
## Hora del reloj del juego en la que aparece cada mini taco (normales y de regalo).
var _spawn_hours: Array[float] = []
## índice -> hora en la que deja de poder atraparse.
var _alive: Dictionary = {}


func _ready() -> void:
	DayCycle.day_started.connect(_on_day_started)
	DayCycle.day_time_changed.connect(_on_day_time_changed)
	DayCycle.mode_changed.connect(_on_mode_changed)
	SaveManager.register_section(&"rush", self)


# --- Consultas ---

func is_running() -> bool:
	return state == State.RUNNING


## ¿Toca mostrar la lección? Una vez por partida, a las 13:55 de un día que tendrá Rush.
func is_intro_due() -> bool:
	if intro_seen or state != State.WAITING or not _can_run():
		return false
	var hour: float = DayCycle.get_hour()
	return hour >= INTRO_HOUR and hour < START_HOUR


func is_bonus_time() -> bool:
	return state == State.RUNNING and _bonus_time


## ¿Se atraparon todos los mini tacos del Rush? (la jornada perfecta se confirma en el premio)
func is_perfect() -> bool:
	return _perfect


## Duración del premio por jornada excelente, con mejoras.
func get_bonus_seconds() -> float:
	return maxf(Modifiers.get_value(Modifiers.RUSH_BONUS_SECONDS, BASE_BONUS_SECONDS), 0.0)


## Parte atrapada (puede pasar de 1 con mini tacos de regalo). Sin Rush, 0.
func get_ratio() -> float:
	return float(caught) / total if total > 0 else 0.0


func get_multiplier() -> float:
	var value: float = 1.0 + caught * Modifiers.get_value(Modifiers.RUSH_STEP, BASE_STEP)
	return value * PERFECT_MULTIPLIER if _perfect else value


## Tiempo que queda del tramo actual (Rush o premio), de 1 a 0.
func get_time_left_ratio() -> float:
	if state != State.RUNNING:
		return 0.0
	var seconds: float = _bonus_seconds if _bonus_time else DURATION_SECONDS
	if seconds <= 0.0:
		return 0.0
	var span: float = _seconds_to_hours(seconds)
	return clampf((_current_end_hour() - DayCycle.get_hour()) / span, 0.0, 1.0)


## Atrapa un mini taco. true si contaba (existe, sigue vivo y el Rush está en curso).
func catch_taco(index: int) -> bool:
	if state != State.RUNNING or _bonus_time or not _alive.has(index):
		return false
	var expires_at: float = _alive[index]
	_alive.erase(index)
	if DayCycle.get_hour() > expires_at:
		return false
	caught += 1
	_apply_multiplier()
	taco_caught.emit(index, caught, get_multiplier())
	return true


# --- Ciclo del Rush ---

func _can_run() -> bool:
	return DayCycle.state == DayCycle.State.RUNNING \
			and DayCycle.day_start_mode == DayCycle.Mode.ACTIVE \
			and DayCycle.mode == DayCycle.Mode.ACTIVE


func _on_day_started(_day_number: int) -> void:
	_reset()


func _on_day_time_changed(_progress: float) -> void:
	var hour: float = DayCycle.get_hour()
	match state:
		State.WAITING:
			if hour < START_HOUR:
				return
			if hour < START_HOUR + LATE_START_HOURS and _can_run():
				start()
			else:
				state = State.DONE
		State.RUNNING:
			while _spawned < _spawn_hours.size() and hour >= _spawn_hours[_spawned]:
				_spawn(_spawned)
				_spawned += 1
			if _bonus_time and not _perfect_checked \
					and hour >= _start_hour + _seconds_to_hours(DURATION_SECONDS + _bonus_seconds / 2.0):
				_check_perfect()
			if hour >= _current_end_hour():
				if not _bonus_time and _is_excellent():
					_start_bonus_time()
				else:
					_finish()


## Cambiar el letrero a Descanso corta el Rush: lo que falte cuenta como no atrapado.
func _on_mode_changed(_new_mode: DayCycle.Mode) -> void:
	if state == State.RUNNING and not _can_run():
		_finish()


## Empieza el Rush ahora (lo llama el ciclo del día).
func start() -> void:
	if state == State.RUNNING:
		return
	var low: int = roundi(Modifiers.get_value(Modifiers.RUSH_MIN_TACOS, BASE_MIN_TACOS))
	var high: int = maxi(low, roundi(Modifiers.get_value(Modifiers.RUSH_MAX_TACOS, BASE_MAX_TACOS)))
	var gifts: int = maxi(roundi(Modifiers.get_value(Modifiers.RUSH_BONUS_TACOS, 0.0)), 0)
	total = randi_range(low, high)
	caught = 0
	_spawned = 0
	_bonus_time = false
	_perfect = false
	_perfect_checked = false
	_alive.clear()
	_start_hour = DayCycle.get_hour()
	# Los tacos se reparten con la curva por los 40 s; el último desaparece justo al final.
	var window: float = _seconds_to_hours(DURATION_SECONDS - TACO_LIFETIME)
	var count: int = total + gifts
	_spawn_hours.clear()
	for i: int in count:
		var share: float = (i + randf_range(0.1, 0.9)) / count
		_spawn_hours.append(_start_hour + window * _decay_curve(share))
	state = State.RUNNING
	_apply_multiplier()
	started.emit(total)


## Posición en la ventana (0 a 1) de la parte `share` de los tacos, con ritmo que decae
## de forma exponencial: inversa de F(t) = (1 - e^(-k t)) / (1 - e^(-k)).
func _decay_curve(share: float) -> float:
	return -log(1.0 - clampf(share, 0.0, 1.0) * (1.0 - exp(-DECAY))) / DECAY


func _is_excellent() -> bool:
	return BonusManager.result_for_ratio(get_ratio()) == BonusManager.DayResult.EXCELLENT


## Premio por jornada excelente: unos segundos más con el multiplicador, sin mini tacos.
func _start_bonus_time() -> void:
	_bonus_time = true
	_bonus_seconds = get_bonus_seconds()
	_alive.clear()
	_spawned = _spawn_hours.size()
	bonus_time_started.emit(_bonus_seconds)


## Jornada perfecta: se atraparon todos los mini tacos del Rush. Duplica el multiplicador.
func _check_perfect() -> void:
	_perfect_checked = true
	if total <= 0 or caught < total:
		return
	_perfect = true
	_apply_multiplier()
	perfect_started.emit(get_multiplier())


func _current_end_hour() -> float:
	var seconds: float = DURATION_SECONDS + (_bonus_seconds if _bonus_time else 0.0)
	return _start_hour + _seconds_to_hours(seconds)


func _spawn(index: int) -> void:
	var corner: Vector2 = (SCREEN_SIZE - AREA_SIZE) / 2.0
	var at := Vector2(randf() * AREA_SIZE.x, randf() * AREA_SIZE.y) + corner
	_alive[index] = DayCycle.get_hour() + _seconds_to_hours(TACO_LIFETIME)
	taco_spawned.emit(index, at.round(), TACO_LIFETIME)


func _finish() -> void:
	state = State.DONE
	_bonus_time = false
	_alive.clear()
	Modifiers.remove_source(SOURCE)
	finished.emit(caught, total)


func _reset() -> void:
	if state == State.RUNNING:
		Modifiers.remove_source(SOURCE)
	state = State.WAITING
	total = 0
	caught = 0
	_spawned = 0
	_bonus_time = false
	_perfect = false
	_perfect_checked = false
	_alive.clear()
	_spawn_hours.clear()


func _apply_multiplier() -> void:
	var value: float = get_multiplier()
	Modifiers.set_modifier(Modifiers.CLICK, SOURCE, Modifiers.Op.MULT, value)
	Modifiers.set_modifier(Modifiers.TPS, SOURCE, Modifiers.Op.MULT, value)


## Segundos reales convertidos a horas del reloj del juego.
func _seconds_to_hours(seconds: float) -> float:
	return seconds * (DayCycle.CLOSE_HOUR - DayCycle.OPEN_HOUR) / DayCycle.DAY_DURATION


# --- Guardado ---

func save_data() -> Dictionary:
	return {"state": state, "total": total, "caught": caught, "perfect": _perfect, "intro_seen": intro_seen}


## Un Rush a medias no se reanuda: queda terminado con lo que se atrapó.
func load_data(data: Dictionary) -> void:
	Modifiers.remove_source(SOURCE)
	_alive.clear()
	_spawn_hours.clear()
	_spawned = 0
	_bonus_time = false
	_perfect = data.get("perfect", false) == true
	intro_seen = data.get("intro_seen", false) == true
	_perfect_checked = true
	total = SaveManager.read_int(data, "total", 0, 0, 1000)
	caught = SaveManager.read_int(data, "caught", 0, 0, 2000)
	var saved_state: int = SaveManager.read_int(data, "state", State.WAITING, 0, State.size() - 1)
	state = State.DONE if saved_state == State.RUNNING else saved_state as State
