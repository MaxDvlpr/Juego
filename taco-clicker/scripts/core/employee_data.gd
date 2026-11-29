class_name EmployeeData
extends Resource
## Definición de un empleado. Se edita desde el Inspector.
## No guarda estado de partida (eso vive en GameState).

@export var id: StringName = &""
@export var name_key: String = ""
@export var icon: Texture2D

@export_group("Economía")
@export var base_cost: float = 15.0
@export_range(1.01, 3.0, 0.01) var cost_growth: float = 1.15
@export var base_tps: float = 0.1
@export var max_level: int = 100

@export_group("Hitos de nivel")
@export var milestone_every: int = 25
@export_range(1.0, 5.0, 0.05) var milestone_multiplier: float = 1.5


func cost_for_next_level(current_level: int) -> float:
	return ceilf(base_cost * pow(cost_growth, current_level))


func milestones_reached(level: int) -> int:
	if milestone_every <= 0:
		return 0
	return floori(level / float(milestone_every))


func tps_at_level(level: int) -> float:
	var bonus: float = pow(milestone_multiplier, milestones_reached(level))
	return base_tps * level * bonus
