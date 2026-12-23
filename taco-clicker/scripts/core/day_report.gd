class_name DayReport
extends RefCounted
## Datos de un día terminado. Los llena DayLog y los leen el aviso de fin de día y las
## estadísticas.

var day: int = 0
## Tacos ganados durante el día (sin lo generado mientras el jugador no estaba).
var tacos: float = 0.0
