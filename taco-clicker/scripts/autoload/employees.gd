extends Node
## Empleados: catálogo, niveles, desbloqueo, compra y producción. Cobra con Wallet y
## le paga la producción en cada game_tick. La interfaz no lee el catálogo directamente:
## usa get_all() y get_data().

signal level_changed(id: StringName, new_level: int)
signal production_changed(tacos_per_second: float)
## Se emite solo al comprar un nivel (no al cargar ni al fijarlo desde depuración).
signal hired(id: StringName, new_level: int)

## Privado: el resto del juego pide los empleados con get_all(). Cuando haya varios
## restaurantes, get_all() los reunirá sin que cambie nadie más.
const _CATALOG: EmployeeCatalog = preload("res://data/employee_catalog.tres")

var tacos_per_second: float = 0.0

# id del empleado -> nivel actual
var _levels: Dictionary = {}


func _ready() -> void:
	GameClock.game_tick.connect(_on_game_tick)
	Modifiers.stat_changed.connect(_on_stat_changed)
	_recalculate_production()
	SaveManager.register_section(&"employees", self)
	SaveManager.game_loaded.connect(_on_game_loaded)


func _on_game_tick(delta: float) -> void:
	if not DayCycle.is_production_active():
		return
	if tacos_per_second > 0.0:
		Wallet.add_tacos(tacos_per_second * delta, Wallet.SOURCE_PRODUCTION)


func _on_stat_changed(_stat: StringName) -> void:
	# Barato (pocos empleados) y ocurre muy de vez en cuando: se recalcula todo.
	_recalculate_production()


## Todos los empleados del juego, en el orden de la tienda.
func get_all() -> Array[EmployeeData]:
	return _CATALOG.employees


## Errores en los datos del catálogo (los revisan las autopruebas).
func validate_catalog() -> Array[String]:
	return _CATALOG.validate()


func get_data(id: StringName) -> EmployeeData:
	for employee: EmployeeData in get_all():
		if employee.id == id:
			return employee
	return null


func get_level(id: StringName) -> int:
	return int(_levels.get(id, 0))


## ¿Se cumple el requisito de desbloqueo de este empleado?
## Los niveles solo suben, así que un empleado desbloqueado no vuelve a bloquearse.
func is_unlocked(id: StringName) -> bool:
	var data: EmployeeData = get_data(id)
	if data == null:
		return false
	if data.unlock_employee_id == &"":
		return true
	return get_level(data.unlock_employee_id) >= data.unlock_level


func get_next_cost(id: StringName) -> float:
	var data: EmployeeData = get_data(id)
	if data == null:
		return INF
	return data.cost_for_next_level(get_level(id))


func buy(id: StringName) -> bool:
	var data: EmployeeData = get_data(id)
	if data == null or not is_unlocked(id):
		return false
	var level: int = get_level(id)
	if level >= data.max_level:
		return false
	if not Wallet.spend_tacos(data.cost_for_next_level(level)):
		return false
	set_level(id, level + 1)
	hired.emit(id, level + 1)
	return true


func set_level(id: StringName, level: int) -> void:
	_levels[id] = level
	_recalculate_production()
	level_changed.emit(id, level)


## Multiplicador de producción global (solo para mostrar o depurar).
func get_global_multiplier() -> float:
	return Modifiers.get_mult(Modifiers.TPS)


func _recalculate_production() -> void:
	var total: float = 0.0
	for employee: EmployeeData in get_all():
		var level: int = get_level(employee.id)
		if level <= 0:
			continue
		var base: float = employee.tps_at_level(level)
		total += Modifiers.get_value(Modifiers.employee_tps_stat(employee.id), base)
	tacos_per_second = Modifiers.get_value(Modifiers.TPS, total)
	production_changed.emit(tacos_per_second)


# --- Guardado ---

func save_data() -> Dictionary:
	var levels: Dictionary = {}
	for id: StringName in _levels:
		levels[str(id)] = _levels[id]
	return {"levels": levels}


func load_data(data: Dictionary) -> void:
	_levels.clear()
	var raw_levels: Variant = data.get("levels", {})
	var saved_levels: Dictionary = raw_levels if raw_levels is Dictionary else {}
	# Solo se aceptan empleados que existen en el catálogo, con un nivel dentro de su máximo.
	for employee: EmployeeData in get_all():
		var level: int = SaveManager.read_int(saved_levels, str(employee.id), 0, 0, employee.max_level)
		if level > 0:
			_levels[employee.id] = level


func _on_game_loaded() -> void:
	_recalculate_production()
	for employee: EmployeeData in get_all():
		level_changed.emit(employee.id, get_level(employee.id))
