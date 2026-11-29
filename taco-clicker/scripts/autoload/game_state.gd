extends Node

signal tacos_changed(new_amount: float)
signal production_changed(tacos_per_second: float)

const CATALOG: EmployeeCatalog = preload("res://data/employee_catalog.tres")
const BASE_TACOS_PER_CLICK: float = 1.0

var tacos: float = 0.0
var tacos_per_click: float = BASE_TACOS_PER_CLICK
var tacos_per_second: float = 0.0

# id del empleado -> nivel actual
var _employee_levels: Dictionary = {}

#######

func _ready() -> void:
	_recalculate_production()
	set_employee_level(&"tortillera", 155)
	print("Tacos por segundo: ", tacos_per_second)

func _process(delta: float) -> void:
	if tacos_per_second > 0.0:
		add_tacos(tacos_per_second * delta)

func click() -> void:
	add_tacos(tacos_per_click)

func add_tacos(amount: float) -> void:
	tacos += amount
	tacos_changed.emit(tacos)

func get_employee_level(id: StringName) -> int:
	return int(_employee_levels.get(id, 0))

func set_employee_level(id: StringName, level: int) -> void:
	_employee_levels[id] = level
	_recalculate_production()

func _recalculate_production() -> void:
	var total: float = 0.0
	for employee: EmployeeData in CATALOG.employees:
		total += employee.tps_at_level(get_employee_level(employee.id))
	tacos_per_second = total
	production_changed.emit(tacos_per_second)
