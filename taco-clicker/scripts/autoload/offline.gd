extends Node
## Progreso mientras el jugador no estaba. Se calcula al cargar una partida, con el tiempo que
## pasó desde su último guardado (TrustedTime). Cuenta la producción con todas las mejoras,
## pero sin la popularidad: jugar siempre paga más que estar fuera. La popularidad no se
## pierde y el día se queda donde estaba. Menos de MIN_SECONDS fuera no cuenta para nada; si
## el reloj no es confiable, tampoco.
## No conoce la interfaz: emite report_ready y main.gd muestra "Mientras no estabas".

## Informe: {"seconds": int, "tacos": float}.
signal report_ready(report: Dictionary)

const MIN_SECONDS: int = 60


func _ready() -> void:
	SaveManager.game_loaded.connect(_on_game_loaded)


## Tacos que se generan en una ausencia. `tps` es la producción con la popularidad incluida.
func tacos_for(seconds: float, tps: float, popularity_multiplier: float) -> float:
	return tps / maxf(popularity_multiplier, 1.0) * seconds


func _on_game_loaded() -> void:
	var saved_at: int = SaveManager.get_loaded_saved_at()
	if saved_at <= 0 or not TrustedTime.clock_trusted:
		return
	var seconds: int = TrustedTime.now() - saved_at
	if seconds < MIN_SECONDS:
		return
	var tacos: float = tacos_for(seconds, Employees.tacos_per_second, BonusManager.get_current_multiplier())
	if tacos > 0.0:
		Wallet.add_tacos(tacos, Wallet.SOURCE_PRODUCTION)
		BonusManager.exclude_from_day(tacos)
	report_ready.emit({"seconds": seconds, "tacos": tacos})
