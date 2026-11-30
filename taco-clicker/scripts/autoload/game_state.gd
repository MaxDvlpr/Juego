extends Node

signal tacos_changed(new_amount: float)
signal production_changed(tacos_per_second: float)
signal employee_level_changed(id: StringName, new_level: int)

const CATALOG: EmployeeCatalog = preload("res://data/employee_catalog.tres")
const BASE_TACOS_PER_CLICK: float = 1.0

var tacos: float = 0.0
var tacos_per_click: float = BASE_TACOS_PER_CLICK
var tacos_per_second: float = 0.0

# id del empleado -> nivel actual
var _employee_levels: Dictionary = {}


func _ready() -> void:
	GameClock.game_tick.connect(_on_game_tick)
	_recalculate_production()
	set_employee_level(&"tortillera", 25) # PRUEBA TEMPORAL: borrar


func _on_game_tick(delta: float) -> void:
	if tacos_per_second > 0.0:
		add_tacos(tacos_per_second * delta)


func click() -> void:
	add_tacos(tacos_per_click)


func add_tacos(amount: float) -> void:
	tacos += amount
	tacos_changed.emit(tacos)


func can_afford(amount: float) -> bool:
	return tacos >= amount


func spend_tacos(amount: float) -> bool:
	if not can_afford(amount):
		return false
	tacos -= amount
	tacos_changed.emit(tacos)
	return true


func get_employee_data(id: StringName) -> EmployeeData:
	for employee: EmployeeData in CATALOG.employees:
		if employee.id == id:
			return employee
	return null


func get_employee_level(id: StringName) -> int:
	return int(_employee_levels.get(id, 0))


func get_next_employee_cost(id: StringName) -> float:
	var data: EmployeeData = get_employee_data(id)
	if data == null:
		return INF
	return data.cost_for_next_level(get_employee_level(id))


func buy_employee(id: StringName) -> bool:
	var data: EmployeeData = get_employee_data(id)
	if data == null:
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


func _recalculate_production() -> void:
	var total: float = 0.0
	for employee: EmployeeData in CATALOG.employees:
		total += employee.tps_at_level(get_employee_level(employee.id))
	tacos_per_second = total
	production_changed.emit(tacos_per_second)
