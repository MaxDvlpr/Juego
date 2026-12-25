class_name EconomySimulator
extends RefCounted
## Juega una partida entera en un momento, sin tocar la partida real: lee los mismos datos
## (empleados, mejoras y constantes del Rush) y calcula en qué minuto llega cada cosa.
## Sirve para equilibrar: se cambia un precio en el Inspector y se vuelve a correr.
##
## El jugador simulado compra siempre lo que antes se paga solo. Una persona real compra
## peor, así que los tiempos reales serán algo más largos.

## Tipos de jugador. clicks = clics por segundo de media; click_minutes = durante cuántos
## minutos hace clics (0 = siempre); rush = parte de los mini tacos que atrapa.
const PROFILES: Array[Dictionary] = [
	{"name": "Activo", "clicks": 3.0, "click_minutes": 0.0, "rush": 0.85},
	{"name": "Casual", "clicks": 1.0, "click_minutes": 0.0, "rush": 0.5},
	{"name": "Idle", "clicks": 3.0, "click_minutes": 5.0, "rush": 0.0},
]
const STEP_SECONDS: float = 1.0
const MAX_HOURS: float = 200.0
## Todo lo que cueste menos que estos segundos de ingresos se compra sin pensarlo.
const CHEAP_SECONDS: float = 20.0
## Meta del roadmap: algo nuevo cada 15 a 30 minutos.
const MAX_GAP_MINUTES: float = 30.0

## Lo que pasó: {"time": segundos, "text": String, "tps": float}. Solo novedades
## (empleado nuevo, mejora, hito de nivel), no cada nivel comprado.
var events: Array[Dictionary] = []
var levels: Dictionary = {}
var owned: Dictionary = {}
var time: float = 0.0
var tacos: float = 0.0
var earned: float = 0.0
## Por cada hora: {"all": ganado, "clicks": por clics (con su parte del Rush), "rush": lo que añadió el Rush}.
var hours_log: Array[Dictionary] = []
## true si llegó a comprarlo todo antes de MAX_HOURS.
var completed: bool = false

var _profile: Dictionary = {}
var _employees: Array[EmployeeData] = []
var _upgrades: Array[UpgradeData] = []
# Producción y clic sin el Rush, y datos del Rush con las mejoras compradas.
var _tps: float = 0.0
var _click: float = 0.0
var _rush_step: float = 0.0
var _rush_tacos: float = 0.0
var _rush_bonus_seconds: float = 0.0


func _init(employees: Array[EmployeeData], upgrades: Array[UpgradeData]) -> void:
	_employees = employees
	_upgrades = upgrades


## Simula con un perfil hasta comprarlo todo o llegar a `hours`.
func run(profile: Dictionary, hours: float = MAX_HOURS) -> void:
	_profile = profile
	events.clear()
	levels.clear()
	owned.clear()
	time = 0.0
	tacos = 0.0
	earned = 0.0
	hours_log.clear()
	completed = false
	_recalculate()
	var goal: Dictionary = _pick_goal()
	while time < hours * 3600.0:
		_earn()
		while not goal.is_empty() and tacos >= goal["cost"]:
			_buy(goal)
			goal = _pick_goal()
		if goal.is_empty():
			completed = true
			return
		# Los ingresos cambian con el Rush: cada tanto se vuelve a pensar la meta.
		if int(time) % 30 == 0:
			goal = _pick_goal()


func get_tps() -> float:
	return _tps


func get_click() -> float:
	return _click


# --- Ingresos ---

func _earn() -> void:
	var mult: float = _rush_multiplier(fmod(time, DayCycle.DAY_DURATION))
	var from_clicks: float = _clicks_per_second() * _click * STEP_SECONDS
	var from_team: float = _tps * STEP_SECONDS
	var amount: float = (from_clicks + from_team) * mult
	tacos += amount
	earned += amount
	var hour: int = floori(time / 3600.0)
	if hour >= hours_log.size():
		hours_log.append({"all": 0.0, "clicks": 0.0, "rush": 0.0})
	hours_log[hour]["all"] += amount
	hours_log[hour]["clicks"] += from_clicks * mult
	hours_log[hour]["rush"] += (from_clicks + from_team) * (mult - 1.0)
	time += STEP_SECONDS


func _clicks_per_second() -> float:
	var minutes: float = _profile["click_minutes"]
	return _profile["clicks"] if minutes <= 0.0 or time < minutes * 60.0 else 0.0


## Multiplicador del Rush en este segundo del día, con el horario y la cantidad medios.
func _rush_multiplier(day_second: float) -> float:
	var skill: float = _profile["rush"]
	if skill <= 0.0:
		return 1.0
	var start: float = _hour_to_second((Rush.START_MIN_HOUR + Rush.START_MAX_HOUR) / 2.0)
	var end: float = _hour_to_second((Rush.END_MIN_HOUR + Rush.END_MAX_HOUR) / 2.0)
	var top: float = _rush_tacos * skill * _rush_step
	if day_second < start:
		return 1.0
	if day_second < end:
		var part: float = (day_second - start) / (end - start)
		return 1.0 + top * (1.0 - exp(-Rush.DECAY * part)) / (1.0 - exp(-Rush.DECAY))
	if skill >= Rush.EXCELLENT_RATIO and day_second < end + _rush_bonus_seconds:
		return 1.0 + top
	return 1.0


func _hour_to_second(hour: float) -> float:
	return (hour - DayCycle.OPEN_HOUR) / (DayCycle.CLOSE_HOUR - DayCycle.OPEN_HOUR) * DayCycle.DAY_DURATION


## Ingreso medio por segundo a lo largo de un día.
func _average_income() -> float:
	var skill: float = _profile["rush"]
	var extra: float = 0.0
	if skill > 0.0:
		var length: float = (Rush.END_MIN_HOUR + Rush.END_MAX_HOUR - Rush.START_MIN_HOUR - Rush.START_MAX_HOUR) \
				/ 2.0 * DayCycle.DAY_DURATION / (DayCycle.CLOSE_HOUR - DayCycle.OPEN_HOUR)
		# Media de la curva del Rush: 1 / (1 - e^-k) - 1 / k.
		var mean: float = 1.0 / (1.0 - exp(-Rush.DECAY)) - 1.0 / Rush.DECAY
		var seconds: float = length * mean
		if skill >= Rush.EXCELLENT_RATIO:
			seconds += _rush_bonus_seconds
		extra = _rush_tacos * skill * _rush_step * seconds / DayCycle.DAY_DURATION
	return (_clicks_per_second() * _click + _tps) * (1.0 + extra)


## Misma cuenta que Modifiers: (base + sumas) * multiplicadores.
func _recalculate() -> void:
	var click_mult: float = 1.0
	var team_mult: float = 1.0
	var employee_mult: Dictionary = {}
	_rush_step = Rush.BASE_STEP
	_rush_tacos = (Rush.BASE_MIN_TACOS + Rush.BASE_MAX_TACOS) / 2.0
	_rush_bonus_seconds = Rush.BASE_BONUS_SECONDS
	for data: UpgradeData in _upgrades:
		if not owned.has(data.id):
			continue
		for effect: UpgradeEffect in data.effects:
			match effect.target:
				UpgradeEffect.Target.CLICK:
					click_mult *= effect.value
				UpgradeEffect.Target.PRODUCTION:
					team_mult *= effect.value
				UpgradeEffect.Target.EMPLOYEE:
					employee_mult[effect.employee_id] = employee_mult.get(effect.employee_id, 1.0) * effect.value
				UpgradeEffect.Target.RUSH_STEP:
					_rush_step += effect.value
				UpgradeEffect.Target.RUSH_TACOS:
					_rush_tacos += effect.value
				UpgradeEffect.Target.RUSH_BONUS_SECONDS:
					_rush_bonus_seconds += effect.value
	_click = Wallet.BASE_TACOS_PER_CLICK * click_mult
	_tps = 0.0
	for employee: EmployeeData in _employees:
		var level: int = levels.get(employee.id, 0)
		if level > 0:
			_tps += employee.tps_at_level(level) * employee_mult.get(employee.id, 1.0)
	_tps *= team_mult


# --- Compras ---

## Lo próximo que va a comprar: lo que antes se paga solo, contando la espera para juntarlo.
func _pick_goal() -> Dictionary:
	var income: float = maxf(_average_income(), 0.001)
	var best: Dictionary = {}
	var best_score: float = INF
	for option: Dictionary in _options():
		var cost: float = option["cost"]
		var score: float = maxf(cost - tacos, 0.0) / income
		if cost > income * CHEAP_SECONDS:
			var gain: float = _income_with(option) - income
			# Lo que no sube los ingresos queda al final, por precio.
			score += cost / gain if gain > income * 0.000001 else 1e9 + cost / income
		if score < best_score:
			best_score = score
			best = option
	return best


## Todo lo que se puede comprar ya (aunque no alcance): un nivel por empleado y las mejoras.
func _options() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var lowest: int = -1
	for employee: EmployeeData in _employees:
		var level: int = levels.get(employee.id, 0)
		lowest = level if lowest < 0 else mini(lowest, level)
		var unlocked: bool = employee.unlock_employee_id == &"" \
				or levels.get(employee.unlock_employee_id, 0) >= employee.unlock_level
		if unlocked and level < employee.max_level:
			result.append({"employee": employee, "cost": employee.cost_for_next_level(level)})
	for data: UpgradeData in _upgrades:
		if owned.has(data.id):
			continue
		if data.requires_upgrade_id != &"" and not owned.has(data.requires_upgrade_id):
			continue
		if data.requires_employee_id != &"" \
				and levels.get(data.requires_employee_id, 0) < data.requires_employee_level:
			continue
		if lowest < data.requires_all_employees_level or earned < data.requires_tacos_earned:
			continue
		# Única estadística que piden hoy: un Rush excelente.
		if data.requires_stat != &"" and (_profile["rush"] < Rush.EXCELLENT_RATIO or time < DayCycle.DAY_DURATION):
			continue
		if not data.always_visible and earned < data.cost * Upgrades.VISIBLE_AT_PRICE_RATIO:
			continue
		result.append({"upgrade": data, "cost": data.cost})
	return result


func _income_with(option: Dictionary) -> float:
	_set_owned(option, 1)
	_recalculate()
	var income: float = _average_income()
	_set_owned(option, -1)
	_recalculate()
	return income


func _set_owned(option: Dictionary, amount: int) -> void:
	if option.has("employee"):
		var id: StringName = option["employee"].id
		levels[id] = levels.get(id, 0) + amount
	elif amount > 0:
		owned[option["upgrade"].id] = true
	else:
		owned.erase(option["upgrade"].id)


func _buy(option: Dictionary) -> void:
	tacos -= option["cost"]
	_set_owned(option, 1)
	_recalculate()
	if option.has("upgrade"):
		_note(String(option["upgrade"].id))
		return
	var employee: EmployeeData = option["employee"]
	var level: int = levels[employee.id]
	if level == 1:
		_note("NUEVO: %s" % employee.id)
	elif employee.milestone_every > 0 and level % employee.milestone_every == 0:
		_note("%s nivel %d" % [employee.id, level])


func _note(text: String) -> void:
	events.append({"time": time, "text": text, "tps": _tps})


# --- Informe ---

## Esperas sin nada nuevo de más de `minutes`: {"from", "to", "text"} (lo que llega al final).
func get_gaps(minutes: float = MAX_GAP_MINUTES) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var last: float = 0.0
	for event: Dictionary in events:
		if event["time"] - last > minutes * 60.0:
			result.append({"from": last, "to": event["time"], "text": event["text"]})
		last = event["time"]
	return result


## Informe de texto. Con `full`, además la lista de todo lo que llegó.
func report(full: bool = true) -> String:
	var lines: PackedStringArray = []
	lines.append("=== %s: %.1f clics/s%s, Rush al %d%% ===" % [
		_profile["name"], _profile["clicks"],
		"" if _profile["click_minutes"] <= 0.0 else " (primeros %d min)" % int(_profile["click_minutes"]),
		roundi(_profile["rush"] * 100.0)])
	if full:
		for event: Dictionary in events:
			lines.append("  %s  %-22s %s tacos/s" % [
				_clock(event["time"]), event["text"], NumberFormat.rate(event["tps"])])
	lines.append("  %s en %s" % ["Todo comprado" if completed else "Sin terminar", _clock(time).strip_edges()])
	for i: int in hours_log.size():
		var entry: Dictionary = hours_log[i]
		var all: float = maxf(entry["all"], 1.0)
		lines.append("  Hora %d: clics %.1f%% y Rush %.1f%% de lo ganado" % [
			i + 1, entry["clicks"] / all * 100.0, entry["rush"] / all * 100.0])
	var gaps: Array[Dictionary] = get_gaps()
	lines.append("  Esperas de más de %d min sin nada nuevo: %d" % [int(MAX_GAP_MINUTES), gaps.size()])
	for gap: Dictionary in gaps:
		lines.append("    de %s a %s (%s)" % [_clock(gap["from"]), _clock(gap["to"]), gap["text"]])
	return "\n".join(lines)


func _clock(seconds: float) -> String:
	var minutes: int = floori(seconds / 60.0)
	return "%3d:%02d h" % [floori(minutes / 60.0), minutes % 60]
