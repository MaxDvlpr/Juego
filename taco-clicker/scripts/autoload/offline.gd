extends Node
## Progreso mientras el jugador no estaba. Se calcula al cargar una partida, con el tiempo que
## pasó desde su último guardado (TrustedTime), y también si el equipo se suspendió con el
## juego abierto: se nota porque la hora salta de un fotograma al siguiente. Cuenta la producción con todas las mejoras
## (nunca el multiplicador del Rush) y el día se queda donde estaba. Menos de MIN_SECONDS fuera no cuenta para nada; si
## el reloj no es confiable, tampoco.
## No conoce la interfaz: emite report_ready y main.gd muestra "Mientras no estabas".

## Informe: {"seconds": int, "tacos": float}.
signal report_ready(report: Dictionary)

const MIN_SECONDS: int = 60

## Última hora vista con el juego abierto. Nunca baja: mover el reloj atrás y adelante no
## paga dos veces.
var _last_seen: int = 0


func _ready() -> void:
	# La suspensión también cuenta con el juego en pausa.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_last_seen = TrustedTime.now()
	SaveManager.game_loaded.connect(_on_game_loaded)


func _process(_delta: float) -> void:
	var now: int = TrustedTime.now()
	var seconds: int = now - _last_seen
	if seconds <= 0:
		return
	_last_seen = now
	# Sin partida guardada (inicio o tutorial) no hay nada que pagar.
	if seconds >= MIN_SECONDS and SaveManager.current_slot != 0:
		TrustedTime.note(now)
		_pay(seconds)


func _on_game_loaded() -> void:
	_last_seen = maxi(_last_seen, TrustedTime.now())
	var saved_at: int = SaveManager.get_loaded_saved_at()
	if saved_at <= 0 or not TrustedTime.clock_trusted:
		return
	var seconds: int = TrustedTime.now() - saved_at
	if seconds < MIN_SECONDS:
		return
	_pay(seconds)


## Producción por segundo sin el multiplicador del Rush.
func get_base_production() -> float:
	if Rush.is_running():
		return Employees.tacos_per_second / Rush.get_multiplier()
	return Employees.tacos_per_second


func _pay(seconds: int) -> void:
	var tacos: float = get_base_production() * seconds
	if tacos > 0.0:
		Wallet.add_tacos(tacos, Wallet.SOURCE_PRODUCTION)
		DayLog.exclude_from_day(tacos)
	report_ready.emit({"seconds": seconds, "tacos": tacos})
