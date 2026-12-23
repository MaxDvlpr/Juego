class_name UpgradeEffect
extends Resource
## Un efecto de una mejora: multiplica o suma a una estadística del juego.
## Upgrades lo traduce a un modificador de Modifiers.

## A qué afecta. EMPLOYEE usa además employee_id. Los nuevos se añaden siempre al final:
## los .tres guardan el número de cada opción.
enum Target { CLICK, PRODUCTION, EMPLOYEE, POPULARITY_STEP, RUSH_TACOS, RUSH_BONUS_SECONDS, RUSH_LIFETIME }
enum Kind { MULTIPLY, ADD }

@export var target: Target = Target.CLICK
## Solo con EMPLOYEE: el empleado cuya producción cambia.
@export var employee_id: StringName = &""
@export var kind: Kind = Kind.MULTIPLY
## Con MULTIPLY, el factor (2.0 = el doble). Con ADD, la cantidad que se suma.
## Por defecto 0, que no es válido: cada efecto debe fijar el suyo.
@export var value: float = 0.0


## Devuelve la lista de problemas de este efecto (vacía si está todo bien).
func validate(label: String) -> Array[String]:
	var errors: Array[String] = []
	if not is_finite(value):
		errors.append("%s: el valor del efecto no es un número válido" % label)
	elif kind == Kind.MULTIPLY and value <= 0.0:
		errors.append("%s: un efecto que multiplica necesita un valor mayor que 0" % label)
	elif kind == Kind.ADD and is_zero_approx(value):
		errors.append("%s: un efecto que suma necesita un valor distinto de 0" % label)
	if target == Target.EMPLOYEE and employee_id == &"":
		errors.append("%s: un efecto de empleado necesita employee_id" % label)
	return errors
