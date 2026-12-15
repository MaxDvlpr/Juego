class_name DayReport
extends RefCounted
## Datos de una jornada terminada. Los llena BonusManager y los leen el resumen del día
## y las estadísticas. También se guarda en la partida (el resumen debe
## reaparecer si se guardó con él abierto).

## Valor de `result` cuando la jornada no se evaluó (por ejemplo, si cambió el letrero).
const NO_RESULT: int = -1

var day: int = 0
## Letrero con el que terminó el día (valores de DayCycle.Mode).
var mode: int = 0
## Tacos ganados desde el cierre del día anterior hasta el cierre de este.
var tacos: float = 0.0
## Clics hechos durante la jornada.
var clicks: int = 0
## Mini tacos del Rush atrapados y totales (0 y 0 si no hubo Rush). Con mini tacos de
## regalo, los atrapados pueden pasar del total.
var rush_caught: int = 0
var rush_total: int = 0
## Jornada perfecta: se atraparon todos los mini tacos del Rush (cuenta como excelente).
var rush_perfect: bool = false
## Resultado de la jornada (valores de BonusManager.DayResult) o NO_RESULT.
var result: int = NO_RESULT
## true si el bono se reinició por cambiar de letrero entre el inicio y el final.
var was_reset: bool = false
## Multiplicador del bono vigente para el día siguiente.
var bonus: float = 1.0


func to_dict() -> Dictionary:
	return {
		"day": day,
		"mode": mode,
		"tacos": tacos,
		"clicks": clicks,
		"rush_caught": rush_caught,
		"rush_total": rush_total,
		"rush_perfect": rush_perfect,
		"result": result,
		"was_reset": was_reset,
		"bonus": bonus,
	}


func load_from(data: Dictionary) -> void:
	day = SaveManager.read_int(data, "day", 0)
	mode = SaveManager.read_int(data, "mode", 0, 0, DayCycle.Mode.size() - 1)
	tacos = SaveManager.read_float(data, "tacos", 0.0)
	clicks = SaveManager.read_int(data, "clicks", 0)
	rush_total = SaveManager.read_int(data, "rush_total", 0, 0, 1000)
	rush_caught = SaveManager.read_int(data, "rush_caught", 0, 0, 2000)
	rush_perfect = data.get("rush_perfect", false) == true
	result = SaveManager.read_int(data, "result", NO_RESULT, NO_RESULT, BonusManager.DayResult.size() - 1)
	was_reset = data.get("was_reset", false) == true
	bonus = SaveManager.read_float(data, "bonus", 1.0, 1.0, 100.0)
