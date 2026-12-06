extends Node

## Tacos, total ganado, empleados y producción. Los demás sistemas escuchan sus señales.

signal tacos_changed(new_amount: float)
signal production_changed(tacos_per_second: float)
signal employee_level_changed(id: StringName, new_level: int)
## Se emite en cada clic del jugador (la usan los bonos y las estadísticas).
signal clicked
## Se emite cada vez que se ganan tacos (clic, producción u otra fuente). Gastar no la emite.
signal tacos_earned(amount: float, source: StringName)

const CATALOG: EmployeeCatalog = preload("res://data/employee_catalog.tres")
const BASE_TACOS_PER_CLICK: float = 1.0
## De dónde vienen los tacos ganados (para las estadísticas).
const SOURCE_CLICK: StringName = &"click"
const SOURCE_PRODUCTION: StringName = &"production"
const SOURCE_OTHER: StringName = &"other"

var tacos: float = 0.0
## Todo lo que se ha ganado en la partida (no baja al comprar).
var tacos_earned_total: float = 0.0
var tacos_per_second: float = 0.0

# id del empleado -> nivel actual
var _employee_levels: Dictionary = {}


func _ready() -> void:
	GameClock.game_tick.connect(_on_game_tick)
	Modifiers.stat_changed.connect(_on_stat_changed)
	_recalculate_production()
	SaveManager.register_section(&"game_state", self)
	SaveManager.game_loaded.connect(_on_game_loaded)


func _on_game_tick(delta: float) -> void:
	if not DayCycle.is_production_active():
		return
	if tacos_per_second > 0.0:
		add_tacos(tacos_per_second * delta, SOURCE_PRODUCTION)


func _on_stat_changed(_stat: StringName) -> void:
	# Barato (pocos empleados) y ocurre muy de vez en cuando: se recalcula todo.
	_recalculate_production()


func click() -> void:
	add_tacos(get_tacos_per_click(), SOURCE_CLICK)
	clicked.emit()


## Tacos que da un clic ahora mismo (valor base con los modificadores de CLICK).
func get_tacos_per_click() -> float:
	return Modifiers.get_value(Modifiers.CLICK, BASE_TACOS_PER_CLICK)


func add_tacos(amount: float, source: StringName = SOURCE_OTHER) -> void:
	if not is_finite(amount) or amount < 0.0:
		push_error("add_tacos: cantidad inválida (%s)" % amount)
		return
	tacos += amount
	tacos_earned_total += amount
	tacos_changed.emit(tacos)
	tacos_earned.emit(amount, source)


func can_afford(amount: float) -> bool:
	return tacos >= amount


func spend_tacos(amount: float) -> bool:
	if not is_finite(amount) or amount < 0.0 or not can_afford(amount):
		return false
	tacos -= amount
	tacos_changed.emit(tacos)
	return true


## Todos los empleados del juego, en el orden de la tienda. Cuando haya varios
## restaurantes, esta función reunirá los de todos.
func get_all_employees() -> Array[EmployeeData]:
	return CATALOG.employees


func get_employee_data(id: StringName) -> EmployeeData:
	for employee: EmployeeData in get_all_employees():
		if employee.id == id:
			return employee
	return null


func get_employee_level(id: StringName) -> int:
	return int(_employee_levels.get(id, 0))


## ¿Se cumple el requisito de desbloqueo de este empleado?
## Los niveles solo suben, así que un empleado desbloqueado no vuelve a bloquearse.
func is_employee_unlocked(id: StringName) -> bool:
	var data: EmployeeData = get_employee_data(id)
	if data == null:
		return false
	if data.unlock_employee_id == &"":
		return true
	return get_employee_level(data.unlock_employee_id) >= data.unlock_level


func get_next_employee_cost(id: StringName) -> float:
	var data: EmployeeData = get_employee_data(id)
	if data == null:
		return INF
	return data.cost_for_next_level(get_employee_level(id))


func buy_employee(id: StringName) -> bool:
	var data: EmployeeData = get_employee_data(id)
	if data == null or not is_employee_unlocked(id):
		return false
	var level: int = get_employee_level(id)
	if level >= data.max_level:
		return false
	if not spend_tacos(data.cost_for_next_level(level)):
		return false
	set_employee_level(id, level + 1)
	return true


func set_employee_level(id: StringName, level: int) -> void:
	_employee_levels[id] = level
	_recalculate_production()
	employee_level_changed.emit(id, level)


## Multiplicador de producción global (solo para mostrar o depurar).
func get_global_multiplier() -> float:
	return Modifiers.get_mult(Modifiers.TPS)


func _recalculate_production() -> void:
	var total: float = 0.0
	for employee: EmployeeData in get_all_employees():
		var level: int = get_employee_level(employee.id)
		if level <= 0:
			continue
		var base: float = employee.tps_at_level(level)
		total += Modifiers.get_value(Modifiers.employee_tps_stat(employee.id), base)
	tacos_per_second = Modifiers.get_value(Modifiers.TPS, total)
	production_changed.emit(tacos_per_second)



# --- Guardado ---

func save_data() -> Dictionary:
	var levels: Dictionary = {}
	for id: StringName in _employee_levels:
		levels[str(id)] = _employee_levels[id]
	return {
		"tacos": tacos,
		"tacos_earned_total": tacos_earned_total,
		"employee_levels": levels,
	}


## Ficha del hueco: lo que tienes ahora (currencies) y lo ganado en total (lifetime).
## Cada moneda nueva (por ejemplo los Golden Tacos) aporta las suyas.
func save_summary() -> Dictionary:
	return {
		"currencies": {"tacos": tacos},
		"lifetime": {"tacos": tacos_earned_total},
	}


func load_data(data: Dictionary) -> void:
	tacos_earned_total = SaveManager.read_float(data, "tacos_earned_total", 0.0)
	tacos = SaveManager.read_float(data, "tacos", 0.0, 0.0, tacos_earned_total)
	_employee_levels.clear()
	var raw_levels: Variant = data.get("employee_levels", {})
	var saved_levels: Dictionary = raw_levels if raw_levels is Dictionary else {}
	# Solo se aceptan empleados que existen en el catálogo, con un nivel dentro de su máximo.
	for employee: EmployeeData in get_all_employees():
		var level: int = SaveManager.read_int(saved_levels, str(employee.id), 0, 0, employee.max_level)
		if level > 0:
			_employee_levels[employee.id] = level


func _on_game_loaded() -> void:
	_recalculate_production()
	tacos_changed.emit(tacos)
	for employee: EmployeeData in get_all_employees():
		employee_level_changed.emit(employee.id, get_employee_level(employee.id))
