class_name EmployeeData
extends Resource
## Definición de un empleado. Se edita desde el Inspector.
## No guarda estado de partida (eso vive en Employees).
## Los valores por defecto son neutros a propósito: Godot no guarda en el .tres lo que
## coincide con el valor por defecto, así que cada empleado debe fijar los suyos y
## validate() avisa de lo que falte.

## Etapas visuales del empleado: una por cada hito de nivel, más la inicial.
const STAGE_COUNT: int = 5

@export var id: StringName = &""
@export var name_key: String = ""
@export var icon: Texture2D

@export_group("Economía")
@export var base_cost: float = 0.0
@export_range(1.0, 3.0, 0.01) var cost_growth: float = 1.0
@export var base_tps: float = 0.0
@export var max_level: int = 0

@export_group("Hitos de nivel")
## Cada cuántos niveles se aplica un hito (0 = sin hitos).
@export var milestone_every: int = 0
@export_range(1.0, 5.0, 0.05) var milestone_multiplier: float = 1.0

@export_group("Desbloqueo")
## Empleado que hay que mejorar para desbloquear a este (vacío = disponible desde el inicio).
@export var unlock_employee_id: StringName = &""
## Nivel que debe alcanzar ese empleado.
@export var unlock_level: int = 0

@export_group("Etapas")
## Un icono por etapa: niveles 0, 25, 50, 75 y 100 (con hitos cada 25).
## Si una etapa no tiene textura, se usa `icon`.
@export var stage_icons: Array[Texture2D] = []


func cost_for_next_level(current_level: int) -> float:
	return ceilf(base_cost * pow(cost_growth, current_level))


func milestones_reached(level: int) -> int:
	if milestone_every <= 0:
		return 0
	return floori(level / float(milestone_every))


func tps_at_level(level: int) -> float:
	var bonus: float = pow(milestone_multiplier, milestones_reached(level))
	return base_tps * level * bonus


## Etapa del empleado en este nivel (0 a STAGE_COUNT - 1). Sube con cada hito de nivel.
func stage_for_level(level: int) -> int:
	return clampi(milestones_reached(level), 0, STAGE_COUNT - 1)


## Icono de la etapa de este nivel, o `icon` si esa etapa no tiene textura.
func icon_for_level(level: int) -> Texture2D:
	var stage: int = stage_for_level(level)
	if stage < stage_icons.size() and stage_icons[stage] != null:
		return stage_icons[stage]
	return icon


## Devuelve la lista de problemas de este empleado (vacía si está todo bien).
func validate() -> Array[String]:
	var errors: Array[String] = []
	var label: String = String(id) if id != &"" else "(sin id)"
	if id == &"":
		errors.append("%s: falta el id" % label)
	if name_key.is_empty():
		errors.append("%s: falta name_key" % label)
	if base_cost <= 0.0:
		errors.append("%s: base_cost debe ser mayor que 0" % label)
	if cost_growth < 1.0:
		errors.append("%s: cost_growth debe ser 1.0 o más" % label)
	if base_tps <= 0.0:
		errors.append("%s: base_tps debe ser mayor que 0" % label)
	if max_level <= 0:
		errors.append("%s: max_level debe ser mayor que 0" % label)
	if milestone_every < 0:
		errors.append("%s: milestone_every no puede ser negativo" % label)
	if milestone_multiplier < 1.0:
		errors.append("%s: milestone_multiplier debe ser 1.0 o más" % label)
	if unlock_employee_id != &"" and unlock_level <= 0:
		errors.append("%s: unlock_level debe ser mayor que 0 si hay requisito" % label)
	if stage_icons.size() > STAGE_COUNT:
		errors.append("%s: hay más iconos de etapa que etapas (%d)" % [label, STAGE_COUNT])
	return errors
