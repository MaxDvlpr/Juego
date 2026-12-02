class_name EmployeeCatalog
extends Resource
## Lista de todos los empleados disponibles en el juego.
## El orden de la lista es el orden en que se muestran en la tienda.

@export var employees: Array[EmployeeData] = []


## Devuelve la lista de problemas del catálogo (vacía si está todo bien):
## datos de cada empleado, ids repetidos, requisitos inexistentes y ciclos de desbloqueo.
func validate() -> Array[String]:
	var errors: Array[String] = []
	var seen: Dictionary = {}
	for data: EmployeeData in employees:
		if data == null:
			errors.append("El catálogo tiene una entrada vacía")
			continue
		errors.append_array(data.validate())
		if seen.has(data.id):
			errors.append("Id repetido: %s" % data.id)
		seen[data.id] = true

	var has_starter: bool = false
	for data: EmployeeData in employees:
		if data == null:
			continue
		if data.unlock_employee_id == &"":
			has_starter = true
		elif data.unlock_employee_id == data.id:
			errors.append("%s: no puede requerirse a sí mismo" % data.id)
		elif not seen.has(data.unlock_employee_id):
			errors.append("%s: el empleado requerido '%s' no existe" % [data.id, data.unlock_employee_id])
	if not employees.is_empty() and not has_starter:
		errors.append("Ningún empleado está disponible desde el inicio")

	# Ciclos: se sigue la cadena de requisitos; si da más vueltas que empleados, hay ciclo.
	for data: EmployeeData in employees:
		if data == null:
			continue
		var current: EmployeeData = data
		var steps: int = 0
		while current != null and current.unlock_employee_id != &"" and steps <= employees.size():
			current = _find(current.unlock_employee_id)
			steps += 1
		if steps > employees.size():
			errors.append("%s: la cadena de desbloqueo da vueltas (ciclo)" % data.id)
	return errors


func _find(id: StringName) -> EmployeeData:
	for data: EmployeeData in employees:
		if data != null and data.id == id:
			return data
	return null
