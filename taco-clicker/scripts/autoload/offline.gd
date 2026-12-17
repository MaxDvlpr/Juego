extends Node
## Progreso mientras el jugador no estaba. Se calcula al cargar una partida, con el tiempo que
## pasó desde su último guardado (TrustedTime). Cuenta el 100 % de la producción con mejoras.
##  - Si se salió con el letrero en Abierto: se pierden los bonos (popularidad a 0), la
##    producción cuenta sin bono y el día se queda donde estaba.
##  - Si se salió en Descanso: el tiempo cuenta como si el juego hubiera seguido abierto en
##    descanso. Termina el día en curso, corren días completos y cada uno suma una estrella
##    (hasta 5); cada día produce con el bono de las estrellas con que empezó.
##  - Menos de MIN_SECONDS fuera no cuenta para nada. Si el reloj no es confiable, tampoco.
## Los días que pasan fuera no cuentan como días jugados en las estadísticas.
## No conoce la interfaz: emite report_ready y main.gd muestra "Mientras no estabas".

## Informe: {seconds, tacos, mode, days, stars_before, stars_after, popularity_lost}.
signal report_ready(report: Dictionary)

const MIN_SECONDS: int = 60


func _ready() -> void:
	SaveManager.game_loaded.connect(_on_game_loaded)


## Simulación pura de una ausencia en Descanso: solo hace cuentas, no toca nada del juego
## (por eso las autopruebas pueden llamarla con números inventados).
## `running`: el día en curso aún no terminó. `started_idle`: empezó en Descanso (si no, al
## terminarlo el bono pasa a Descanso desde cero). Devuelve {tacos, days, day_time, stars}.
func simulate_idle(seconds: float, base_tps: float, day_time: float, stars: int,
		started_idle: bool, running: bool, star_step: float) -> Dictionary:
	var day: float = DayCycle.DAY_DURATION
	var top: int = BonusManager.MAX_LEVEL
	var left: float = seconds
	var tacos: float = 0.0
	var days: int = 0
	var multiplier: float = 1.0 + stars * star_step
	if running:
		var remaining: float = maxf(day - day_time, 0.0)
		if left < remaining:
			return {"tacos": base_tps * multiplier * left, "days": 0, "day_time": day_time + left, "stars": stars}
		tacos += base_tps * multiplier * remaining
		left -= remaining
		days += 1
		stars = mini(stars + 1, top) if started_idle else 0
	# Días completos mientras las estrellas siguen subiendo.
	while left >= day and stars < top:
		tacos += base_tps * (1.0 + stars * star_step) * day
		left -= day
		days += 1
		stars += 1
	# Con las estrellas al máximo el bono ya no cambia: el resto se calcula de una vez.
	if left >= day:
		var full_days: float = floorf(left / day)
		tacos += base_tps * (1.0 + stars * star_step) * day * full_days
		left -= full_days * day
		days += int(full_days)
	tacos += base_tps * (1.0 + stars * star_step) * left
	return {"tacos": tacos, "days": days, "day_time": left, "stars": stars}


func _on_game_loaded() -> void:
	var saved_at: int = SaveManager.get_loaded_saved_at()
	if saved_at <= 0 or not TrustedTime.clock_trusted:
		return
	var seconds: int = TrustedTime.now() - saved_at
	if seconds < MIN_SECONDS:
		return
	var report: Dictionary = {
		"seconds": seconds, "tacos": 0.0, "mode": DayCycle.mode, "days": 0,
		"stars_before": BonusManager.stars, "stars_after": BonusManager.stars, "popularity_lost": 0,
	}
	if DayCycle.mode == DayCycle.Mode.IDLE and DayCycle.state != DayCycle.State.WAITING:
		_apply_idle(seconds, report)
	else:
		# Abierto (o antes del día 1): sin bonos y el día no avanza.
		report["popularity_lost"] = BonusManager.lose_bonus_offline()
		report["tacos"] = Employees.tacos_per_second * seconds
		_pay(report["tacos"])
	report_ready.emit(report)


func _pay(tacos: float) -> void:
	if tacos > 0.0:
		Wallet.add_tacos(tacos, Wallet.SOURCE_PRODUCTION)


func _apply_idle(seconds: int, report: Dictionary) -> void:
	var multiplier: float = BonusManager.get_current_multiplier()
	var base_tps: float = Employees.tacos_per_second / multiplier if multiplier > 0.0 else 0.0
	var started_idle: bool = DayCycle.day_start_mode == DayCycle.Mode.IDLE \
			and BonusManager.get_bonus_mode() == DayCycle.Mode.IDLE
	var result: Dictionary = simulate_idle(float(seconds), base_tps, DayCycle.day_time, BonusManager.stars,
			started_idle, DayCycle.state == DayCycle.State.RUNNING,
			Modifiers.get_value(Modifiers.STAR_STEP, BonusManager.BASE_STAR_STEP))
	report["tacos"] = result["tacos"]
	report["days"] = result["days"]
	# Primero se pagan los tacos: así no cuentan en el informe del día que sigue en curso.
	_pay(result["tacos"])
	if result["days"] > 0:
		BonusManager.apply_offline_stars(result["stars"])
		report["stars_after"] = result["stars"]
	DayCycle.apply_offline(result["days"], result["day_time"])
