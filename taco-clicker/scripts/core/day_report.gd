class_name DayReport
extends RefCounted
## Datos de una jornada terminada. Los llena BonusManager y los leen el aviso de fin de día
## y las estadísticas.

## Valor de `result` cuando la jornada no se evaluó (no hubo Rush).
const NO_RESULT: int = -1

var day: int = 0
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
