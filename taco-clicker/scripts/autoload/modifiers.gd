extends Node
## Registro de modificadores. Cualquier sistema (mejoras, bonos, prestigio...) puede sumar o
## multiplicar una estadística diciendo quién es (source). Quien necesita el valor final
## pregunta con get_value().
## Valor final = (base + suma de los ADD) * producto de los MULT.
## Un mismo source solo tiene un modificador por estadística: volver a ponerlo lo reemplaza.

enum Op { ADD, MULT }

## Se emite cada vez que cambia algo de una estadística.
signal stat_changed(stat: StringName)

## Estadísticas conocidas.
const CLICK: StringName = &"click"                      # tacos por clic
const TPS: StringName = &"tps"                          # producción global
const STAR_STEP: StringName = &"star_step"              # cuánto aporta cada estrella (idle)
const POPULARITY_STEP: StringName = &"popularity_step"  # cuánto aporta cada nivel (activo)
const RUSH_STEP: StringName = &"rush_step"              # cuánto suma cada mini taco del Rush
const RUSH_MIN_TACOS: StringName = &"rush_min_tacos"    # mínimo de mini tacos por Rush
const RUSH_MAX_TACOS: StringName = &"rush_max_tacos"    # máximo de mini tacos por Rush
const RUSH_BONUS_TACOS: StringName = &"rush_bonus_tacos"  # mini tacos de regalo (no cuentan en el total)
const RUSH_BONUS_SECONDS: StringName = &"rush_bonus_seconds"  # segundos de premio por jornada excelente
## La producción de un empleado concreto es "tps:" + su id (ver employee_tps_stat).
const EMPLOYEE_TPS_PREFIX: String = "tps:"

# estadística -> { source -> { "op": Op, "value": float } }
var _entries: Dictionary = {}


func employee_tps_stat(employee_id: StringName) -> StringName:
	return StringName(EMPLOYEE_TPS_PREFIX + String(employee_id))


func set_modifier(stat: StringName, source: StringName, op: Op, value: float) -> void:
	if not is_finite(value):
		push_error("Modifiers: valor inválido (%s) para %s de %s" % [value, stat, source])
		return
	if not _entries.has(stat):
		_entries[stat] = {}
	var by_source: Dictionary = _entries[stat]
	if by_source.has(source):
		var current: Dictionary = by_source[source]
		if current["op"] == op and is_equal_approx(current["value"], value):
			return
	by_source[source] = {"op": op, "value": value}
	stat_changed.emit(stat)


func remove_modifier(stat: StringName, source: StringName) -> void:
	var by_source: Dictionary = _entries.get(stat, {})
	if by_source.erase(source):
		stat_changed.emit(stat)


## Quita todos los modificadores de un source, en todas las estadísticas.
func remove_source(source: StringName) -> void:
	for stat: StringName in _entries.keys():
		remove_modifier(stat, source)


func has_modifier(stat: StringName, source: StringName) -> bool:
	var by_source: Dictionary = _entries.get(stat, {})
	return by_source.has(source)


## Suma de todos los ADD de la estadística.
func get_add(stat: StringName) -> float:
	var total: float = 0.0
	var by_source: Dictionary = _entries.get(stat, {})
	for entry: Dictionary in by_source.values():
		if entry["op"] == Op.ADD:
			total += entry["value"]
	return total


## Producto de todos los MULT de la estadística (1.0 si no hay ninguno).
func get_mult(stat: StringName) -> float:
	var total: float = 1.0
	var by_source: Dictionary = _entries.get(stat, {})
	for entry: Dictionary in by_source.values():
		if entry["op"] == Op.MULT:
			total *= entry["value"]
	return total


## Valor final de una estadística a partir de su valor base.
func get_value(stat: StringName, base: float = 0.0) -> float:
	return (base + get_add(stat)) * get_mult(stat)
