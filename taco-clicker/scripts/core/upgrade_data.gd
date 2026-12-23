class_name UpgradeData
extends Resource
## Definición de una mejora de compra única. Se edita desde el Inspector.
## No guarda estado de partida (eso vive en Upgrades).
## Una mejora puede pedir la anterior de su cadena (requires_upgrade_id). La tienda la
## muestra cuando cumple sus requisitos y se ha ganado parte de su precio (ver Upgrades).

## Familia, para las estadísticas. No cambia cómo funciona la mejora. TEAM = todos los
## empleados a la vez; EMPLOYEE = un empleado concreto.
## Las nuevas se añaden siempre al final (los .tres guardan el número).
enum Family { CLICK = 0, TEAM = 1, GLOBAL = 3, RUSH = 4, EMPLOYEE = 5 }

@export var id: StringName = &""
@export var name_key: String = ""
## Descripción para el tooltip (opcional). {value} se rellena con el valor del primer efecto.
@export var desc_key: String = ""
@export var icon: Texture2D
## Se ve en la tienda desde el inicio, sin esperar a ganar parte de su precio.
@export var always_visible: bool = false
@export var family: Family = Family.CLICK
@export var cost: float = 0.0
## Lo que hace la mejora. Puede tener varios efectos (por ejemplo, clic y producción).
@export var effects: Array[UpgradeEffect] = []

@export_group("Requisitos")
## Mejora que hay que tener antes: la anterior de su cadena (vacío = empieza una cadena).
@export var requires_upgrade_id: StringName = &""
## Empleado que debe llegar a cierto nivel (vacío = sin requisito de empleado).
@export var requires_employee_id: StringName = &""
@export var requires_employee_level: int = 0
## Nivel que deben alcanzar TODOS los empleados (0 = sin requisito).
@export var requires_all_employees_level: int = 0
## Tacos ganados en la partida que hacen falta (0 = sin requisito).
@export var requires_tacos_earned: float = 0.0
## Estadística de la partida que debe llegar a cierto valor (vacío = sin requisito).
## Por ejemplo days_excellent = 1: después del primer Rush excelente.
@export var requires_stat: StringName = &""
@export var requires_stat_amount: float = 0.0


## Devuelve la lista de problemas de esta mejora (vacía si está todo bien).
func validate() -> Array[String]:
	var errors: Array[String] = []
	var label: String = String(id) if id != &"" else "(sin id)"
	if id == &"":
		errors.append("%s: falta el id" % label)
	if name_key.is_empty():
		errors.append("%s: falta name_key" % label)
	if cost <= 0.0 or not is_finite(cost):
		errors.append("%s: cost debe ser mayor que 0" % label)
	if effects.is_empty():
		errors.append("%s: no tiene efectos" % label)
	var seen_targets: Dictionary = {}
	for effect: UpgradeEffect in effects:
		if effect == null:
			errors.append("%s: tiene un efecto vacío" % label)
			continue
		errors.append_array(effect.validate(label))
		# Una mejora registra un solo modificador por estadística: dos efectos sobre la
		# misma estadística se pisarían.
		var key: String = "%d:%s" % [effect.target, effect.employee_id]
		if seen_targets.has(key):
			errors.append("%s: dos efectos sobre la misma estadística" % label)
		seen_targets[key] = true
	if requires_employee_id != &"" and requires_employee_level <= 0:
		errors.append("%s: requires_employee_level debe ser mayor que 0 si hay empleado" % label)
	if requires_all_employees_level < 0:
		errors.append("%s: requires_all_employees_level no puede ser negativo" % label)
	if requires_stat != &"" and requires_stat_amount <= 0.0:
		errors.append("%s: requires_stat_amount debe ser mayor que 0 si hay estadística" % label)
	if requires_tacos_earned < 0.0:
		errors.append("%s: requires_tacos_earned no puede ser negativo" % label)
	return errors
