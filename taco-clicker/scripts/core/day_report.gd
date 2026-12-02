class_name DayReport
extends RefCounted
## Datos de una jornada terminada. Los llena BonusManager y los leen el resumen del día
## y, más adelante, las estadísticas.

## Valor de `result` cuando la jornada no se evaluó (por ejemplo, si cambió el letrero).
const NO_RESULT: int = -1

var day: int = 0
## Letrero con el que terminó el día (valores de DayCycle.Mode).
var mode: int = 0
## Tacos ganados desde el cierre del día anterior hasta el cierre de este.
var tacos: float = 0.0
## Clics hechos durante la jornada.
var clicks: int = 0
## Resultado de la jornada (valores de BonusManager.DayResult) o NO_RESULT.
var result: int = NO_RESULT
## true si el bono se reinició por cambiar de letrero entre el inicio y el final.
var was_reset: bool = false
## Multiplicador del bono vigente para el día siguiente.
var bonus: float = 1.0
