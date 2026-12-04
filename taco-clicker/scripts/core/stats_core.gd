class_name StatsStore
extends RefCounted
## Un juego de contadores (el de una partida o el global). No sabe qué significa cada clave:
## solo guarda números, los protege (finitos, nunca negativos, con tope) y sanea al leer.
## Quien decide qué contar es Stats.

const MAX_VALUE: float = 1.0e18

## Clave (texto) -> valor. Lo que no está vale 0.
var values: Dictionary = {}
## Último día cuyo reporte ya se contó: evita contarlo dos veces si la partida se carga
## con el resumen del día abierto.
var last_report_day: int = 0


func get_value(key: StringName) -> float:
	return float(values.get(str(key), 0.0))


func add(key: StringName, amount: float) -> void:
	if not is_finite(amount) or amount < 0.0:
		push_error("StatsStore.add: cantidad inválida (%s) para '%s'" % [amount, key])
		return
	values[str(key)] = minf(get_value(key) + amount, MAX_VALUE)


## Guarda el valor solo si supera al actual. true si fue un récord nuevo.
func record_max(key: StringName, value: float) -> bool:
	if not is_finite(value) or value <= get_value(key):
		return false
	values[str(key)] = minf(value, MAX_VALUE)
	return true


func set_value(key: StringName, value: float) -> void:
	if not is_finite(value) or value < 0.0:
		push_error("StatsStore.set_value: valor inválido (%s) para '%s'" % [value, key])
		return
	values[str(key)] = minf(value, MAX_VALUE)


func to_dict() -> Dictionary:
	return {"values": values.duplicate(), "last_report_day": last_report_day}


## Solo se aceptan las claves conocidas, con valores finitos entre 0 y MAX_VALUE.
func load_from(data: Dictionary, known_keys: Array[StringName]) -> void:
	values = {}
	var raw: Variant = data.get("values", {})
	var saved_values: Dictionary = raw if raw is Dictionary else {}
	for key: StringName in known_keys:
		var value: float = SaveManager.read_float(saved_values, str(key), 0.0, 0.0, MAX_VALUE)
		if value > 0.0:
			values[str(key)] = value
	last_report_day = SaveManager.read_int(data, "last_report_day", 0, 0, 2147483647)
