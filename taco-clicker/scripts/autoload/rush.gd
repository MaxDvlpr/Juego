extends Node
## El Rush: una vez al día, sola, llega la hora pico. Empieza a una hora al azar entre la 1 y
## las 2 de la tarde y termina entre las 3 y las 4 (de 40 a 120 s reales). Aparecen mini tacos
## en el centro de la pantalla: cada uno atrapado sube el multiplicador del clic y de la
## producción mientras dure el Rush. Ese multiplicador es el premio: no hay castigo por
## hacerlo mal, y si nadie toca nada el Rush pasa sin más y no cuenta en las estadísticas.
##
## Ritmo: curva exponencial, muchos al principio y una cola que se va espaciando.
## Tacos quemados: unos pocos, según el total del día. No cuentan en el total y desaparecen
## solos; tocarlos quita mini tacos atrapados (también según el total del día).
## Extra: con un Rush excelente, el multiplicador sigue unos segundos más. La primera mitad
## es el recuento; al terminarla, si se atraparon todos, es un Rush perfecto y el
## multiplicador se duplica la segunda mitad.
## Mini tacos de regalo (mejoras futuras): aparecen, pero no cuentan en el total (35/30).
## No conoce la interfaz: avisa con señales y RushLayer dibuja los tacos.

signal started(total: int)
signal taco_spawned(index: int, at: Vector2, lifetime: float, burnt: bool)
signal taco_caught(index: int, caught: int, multiplier: float)
## Se tocó un taco quemado: `lost` son los mini tacos que quitó.
signal burnt_touched(index: int, lost: int, caught: int, multiplier: float)
## Empieza el extra por Rush excelente.
signal bonus_time_started(seconds: float)
## A mitad del extra, si se atraparon todos: Rush perfecto.
signal perfect_started(multiplier: float)
signal finished(caught: int, total: int)

enum State { WAITING, RUNNING, DONE }
## Cómo salió un Rush (solo para las estadísticas y el cartel). NONE: nadie participó.
enum Result { NONE, BAD, REGULAR, EXCELLENT, PERFECT }

## Parte de los mini tacos que hay que atrapar para cada resultado.
const REGULAR_RATIO: float = 0.33
const EXCELLENT_RATIO: float = 0.66

## Cada día se sortea a qué hora empieza y a qué hora termina.
const START_MIN_HOUR: float = 13.0
const START_MAX_HOUR: float = 14.0
const END_MIN_HOUR: float = 15.0
const END_MAX_HOUR: float = 16.0
## Cinco minutos (del juego) antes del primer Rush aparece su lección, una vez por partida.
const INTRO_BEFORE_HOURS: float = 5.0 / 60.0
## Segundos de extra si el Rush sale excelente (las mejoras los suben con Modifiers).
## La mitad es el recuento; la otra mitad, la distinción (×2 si es perfecta).
const BASE_BONUS_SECONDS: float = 5.0
## Cuánto multiplica el bono un Rush perfecto.
const PERFECT_MULTIPLIER: float = 2.0
## Si se carga una partida (o se salta el tiempo) más allá de esto, el Rush se da por perdido.
const LATE_START_HOURS: float = 0.1
## Cantidad de mini tacos (al azar entre estos valores; las mejoras los suben con Modifiers).
const BASE_MIN_TACOS: float = 25.0
const BASE_MAX_TACOS: float = 50.0
## Cuánto suma al multiplicador cada mini taco atrapado. Era 0.2 cuando el Rush duraba 40 s;
## ahora dura el doble de media, así que cada taco da menos para que el día no dependa de él.
const BASE_STEP: float = 0.08
## Tacos quemados: cuántos salen y cuántos mini tacos quita cada uno, como parte del total.
const BURNT_COUNT_RATIO: float = 0.1
const BURNT_PENALTY_RATIO: float = 0.1
## Qué tan rápido decae el ritmo: con 2.0, cerca de la mitad sale en el primer cuarto.
const DECAY: float = 2.0
## Segundos reales que dura cada mini taco en pantalla (las mejoras los suben con Modifiers).
const BASE_TACO_LIFETIME: float = 2.5
## Zona donde aparecen: 320x180 centrada en la pantalla de 640x360.
const AREA_SIZE := Vector2(320.0, 180.0)
const SCREEN_SIZE := Vector2(640.0, 360.0)
## Separación mínima entre mini tacos, y zona del taco grande donde nunca sale uno quemado
## (quien esté haciendo clics ahí lo tocaría sin querer).
const MIN_DISTANCE: float = 24.0
const BIG_TACO_ZONE := Rect2(272.0, 132.0, 96.0, 96.0)
## Fuente con la que el Rush registra su multiplicador en Modifiers.
const SOURCE: StringName = &"rush"

var state: State = State.WAITING
## ¿Ya se vio la lección del Rush en esta partida? (la pone main.gd al mostrarla)
var intro_seen: bool = false
## Mini tacos que cuentan para el resultado (los de regalo no suman aquí).
var total: int = 0
var caught: int = 0
## ¿El jugador tocó algún mini taco en este Rush?
var participated: bool = false

## Horario del Rush de hoy.
var _start_hour: float = START_MIN_HOUR
var _end_hour: float = END_MIN_HOUR
var _spawned: int = 0
## true durante los segundos de premio, y cuánto dura este premio.
var _bonus_time: bool = false
var _bonus_seconds: float = 0.0
## true si se atraparon todos (se confirma a mitad del extra).
var _perfect: bool = false
var _perfect_checked: bool = false
## Cada mini taco que va a salir, por orden: {"hour": float, "burnt": bool}.
var _plan: Array[Dictionary] = []
## índice -> {"expires": float, "at": Vector2, "burnt": bool} de los que están en pantalla.
var _alive: Dictionary = {}
## Se cargó una partida guardada en pleno Rush: se da por terminado con lo atrapado.
var _finish_on_load: bool = false


func _ready() -> void:
	DayCycle.day_started.connect(_on_day_started)
	DayCycle.day_time_changed.connect(_on_day_time_changed)
	SaveManager.register_section(&"rush", self)
	SaveManager.game_loaded.connect(_on_game_loaded)


# --- Consultas ---

func is_running() -> bool:
	return state == State.RUNNING


## ¿Toca mostrar la lección? Una vez por partida, poco antes del Rush.
func is_intro_due() -> bool:
	if intro_seen or state != State.WAITING or DayCycle.state != DayCycle.State.RUNNING:
		return false
	var hour: float = DayCycle.get_hour()
	return hour >= _start_hour - INTRO_BEFORE_HOURS and hour < _start_hour


## Hora a la que empieza el Rush de hoy.
func get_start_hour() -> float:
	return _start_hour


## Segundos que dura cada mini taco en pantalla, con mejoras.
func get_taco_lifetime() -> float:
	return maxf(Modifiers.get_value(Modifiers.RUSH_LIFETIME, BASE_TACO_LIFETIME), 0.5)


## Cuántos tacos quemados salen (o cuántos quita cada uno) con este total: al menos 1.
func burnt_amount(day_total: int, ratio: float) -> int:
	return maxi(roundi(day_total * ratio), 1)


func is_bonus_time() -> bool:
	return state == State.RUNNING and _bonus_time


## ¿Se atraparon todos los mini tacos del Rush? (se confirma a mitad del extra)
func is_perfect() -> bool:
	return _perfect


## Duración del extra por Rush excelente, con mejoras.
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
	var span: float = _seconds_to_hours(_bonus_seconds) if _bonus_time else _end_hour - _start_hour
	if span <= 0.0:
		return 0.0
	return clampf((_current_end_hour() - DayCycle.get_hour()) / span, 0.0, 1.0)


## Toca un mini taco. true si estaba en pantalla y el Rush sigue en curso.
## Los normales suman uno; los quemados quitan varios.
func catch_taco(index: int) -> bool:
	if state != State.RUNNING or _bonus_time or not _alive.has(index):
		return false
	var taco: Dictionary = _alive[index]
	_alive.erase(index)
	if DayCycle.get_hour() > taco["expires"]:
		return false
	participated = true
	if taco["burnt"]:
		var lost: int = mini(burnt_amount(total, BURNT_PENALTY_RATIO), caught)
		caught -= lost
		_apply_multiplier()
		burnt_touched.emit(index, lost, caught, get_multiplier())
	else:
		caught += 1
		_apply_multiplier()
		taco_caught.emit(index, caught, get_multiplier())
	return true


# --- Ciclo del Rush ---

func _on_day_started(_day_number: int) -> void:
	_reset()


func _on_day_time_changed(_progress: float) -> void:
	var hour: float = DayCycle.get_hour()
	match state:
		State.WAITING:
			if hour < _start_hour:
				return
			if hour < _start_hour + LATE_START_HOURS:
				start()
			else:
				state = State.DONE
		State.RUNNING:
			while not _bonus_time and _spawned < _plan.size() and hour >= _plan[_spawned]["hour"]:
				_spawn(_spawned)
				_spawned += 1
			if _bonus_time and not _perfect_checked \
					and hour >= _end_hour + _seconds_to_hours(_bonus_seconds / 2.0):
				_check_perfect()
			if hour >= _current_end_hour():
				if not _bonus_time and get_result() == Result.EXCELLENT:
					_start_bonus_time()
				else:
					_finish()


## Empieza el Rush ahora (lo llama el ciclo del día).
func start() -> void:
	if state == State.RUNNING:
		return
	var more: int = roundi(Modifiers.get_value(Modifiers.RUSH_TACOS, 0.0))
	var gifts: int = maxi(roundi(Modifiers.get_value(Modifiers.RUSH_BONUS_TACOS, 0.0)), 0)
	total = maxi(randi_range(int(BASE_MIN_TACOS), int(BASE_MAX_TACOS)) + more, 1)
	caught = 0
	participated = false
	_spawned = 0
	_bonus_time = false
	_perfect = false
	_perfect_checked = false
	_alive.clear()
	_start_hour = DayCycle.get_hour()
	_make_plan(total + gifts, burnt_amount(total, BURNT_COUNT_RATIO))
	state = State.RUNNING
	_apply_multiplier()
	started.emit(total)


## Reparte los mini tacos por el Rush con la curva; el último desaparece justo al final.
## Los quemados siguen el mismo ritmo, mezclados entre los demás.
func _make_plan(normal: int, burnt: int) -> void:
	var window: float = maxf(_end_hour - _start_hour - _seconds_to_hours(get_taco_lifetime()), 0.0)
	_plan.clear()
	for i: int in normal:
		var share: float = (i + randf_range(0.1, 0.9)) / normal
		_plan.append({"hour": _start_hour + window * _decay_curve(share), "burnt": false})
	for i: int in burnt:
		_plan.append({"hour": _start_hour + window * _decay_curve(randf()), "burnt": true})
	_plan.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["hour"] < b["hour"])


## Posición en la ventana (0 a 1) de la parte `share` de los tacos, con ritmo que decae
## de forma exponencial: inversa de F(t) = (1 - e^(-k t)) / (1 - e^(-k)).
func _decay_curve(share: float) -> float:
	return -log(1.0 - clampf(share, 0.0, 1.0) * (1.0 - exp(-DECAY))) / DECAY


## Resultado que corresponde a una parte atrapada (0 a 1).
func result_for_ratio(ratio: float) -> Result:
	if ratio >= EXCELLENT_RATIO:
		return Result.EXCELLENT
	if ratio >= REGULAR_RATIO:
		return Result.REGULAR
	return Result.BAD


## Cómo va (o cómo salió) el Rush de hoy.
func get_result() -> Result:
	if not participated or total <= 0:
		return Result.NONE
	return Result.PERFECT if _perfect else result_for_ratio(get_ratio())


## Extra por Rush excelente: unos segundos más con el multiplicador, sin mini tacos.
func _start_bonus_time() -> void:
	_bonus_time = true
	_bonus_seconds = get_bonus_seconds()
	_alive.clear()
	bonus_time_started.emit(_bonus_seconds)


## Rush perfecto: se atraparon todos los mini tacos. Duplica el multiplicador.
func _check_perfect() -> void:
	_perfect_checked = true
	if total <= 0 or caught < total:
		return
	_perfect = true
	_apply_multiplier()
	perfect_started.emit(get_multiplier())


func _current_end_hour() -> float:
	return _end_hour + (_seconds_to_hours(_bonus_seconds) if _bonus_time else 0.0)


func _spawn(index: int) -> void:
	var burnt: bool = _plan[index]["burnt"]
	var at: Vector2 = _pick_position(burnt)
	var lifetime: float = get_taco_lifetime()
	_alive[index] = {"expires": DayCycle.get_hour() + _seconds_to_hours(lifetime), "at": at, "burnt": burnt}
	taco_spawned.emit(index, at, lifetime, burnt)


## Un punto al azar de la zona, lejos de los que ya están en pantalla (si hay hueco).
func _pick_position(burnt: bool) -> Vector2:
	var corner: Vector2 = (SCREEN_SIZE - AREA_SIZE) / 2.0
	var hour: float = DayCycle.get_hour()
	var at: Vector2 = corner
	for _try: int in 20:
		at = (Vector2(randf() * AREA_SIZE.x, randf() * AREA_SIZE.y) + corner).round()
		if burnt and BIG_TACO_ZONE.has_point(at):
			continue
		var free: bool = true
		for other: Dictionary in _alive.values():
			if hour <= other["expires"] and at.distance_to(other["at"]) < MIN_DISTANCE:
				free = false
				break
		if free:
			return at
	# Sin hueco: el último punto, salvo un quemado sobre el taco grande.
	return corner if burnt and BIG_TACO_ZONE.has_point(at) else at


func _finish() -> void:
	state = State.DONE
	_bonus_time = false
	_alive.clear()
	Modifiers.remove_source(SOURCE)
	finished.emit(caught, total)


## Día nuevo: se borra el Rush anterior y se sortea el horario de hoy.
func _reset() -> void:
	if state == State.RUNNING:
		Modifiers.remove_source(SOURCE)
	state = State.WAITING
	total = 0
	caught = 0
	participated = false
	_spawned = 0
	_bonus_time = false
	_perfect = false
	_perfect_checked = false
	_alive.clear()
	_plan.clear()
	_roll_schedule()


func _roll_schedule() -> void:
	_start_hour = randf_range(START_MIN_HOUR, START_MAX_HOUR)
	_end_hour = randf_range(END_MIN_HOUR, END_MAX_HOUR)


func _apply_multiplier() -> void:
	var value: float = get_multiplier()
	Modifiers.set_modifier(Modifiers.CLICK, SOURCE, Modifiers.Op.MULT, value)
	Modifiers.set_modifier(Modifiers.TPS, SOURCE, Modifiers.Op.MULT, value)


## Segundos reales convertidos a horas del reloj del juego.
func _seconds_to_hours(seconds: float) -> float:
	return seconds * (DayCycle.CLOSE_HOUR - DayCycle.OPEN_HOUR) / DayCycle.DAY_DURATION


# --- Guardado ---

func save_data() -> Dictionary:
	return {
		"state": state, "total": total, "caught": caught, "perfect": _perfect,
		"participated": participated, "intro_seen": intro_seen,
		"start_hour": _start_hour, "end_hour": _end_hour,
	}


## Un Rush a medias no se reanuda: al cargar se da por terminado con lo que se atrapó.
func load_data(data: Dictionary) -> void:
	Modifiers.remove_source(SOURCE)
	_alive.clear()
	_plan.clear()
	_spawned = 0
	_bonus_time = false
	_perfect = data.get("perfect", false) == true
	intro_seen = data.get("intro_seen", false) == true
	_perfect_checked = true
	total = SaveManager.read_int(data, "total", 0, 0, 1000)
	caught = SaveManager.read_int(data, "caught", 0, 0, 2000)
	participated = data.get("participated", caught > 0) == true
	_roll_schedule()
	_start_hour = SaveManager.read_float(data, "start_hour", _start_hour, START_MIN_HOUR, END_MIN_HOUR)
	_end_hour = SaveManager.read_float(data, "end_hour", _end_hour, END_MIN_HOUR, END_MAX_HOUR)
	var saved_state: int = SaveManager.read_int(data, "state", State.WAITING, 0, State.size() - 1)
	_finish_on_load = saved_state == State.RUNNING
	state = State.DONE if _finish_on_load else saved_state as State


func _on_game_loaded() -> void:
	if _finish_on_load:
		_finish_on_load = false
		_perfect = total > 0 and caught >= total
		finished.emit(caught, total)