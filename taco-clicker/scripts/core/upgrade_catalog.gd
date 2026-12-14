class_name UpgradeCatalog
extends Resource
## Lista de todas las mejoras del juego. El orden decide el orden de las filas de la
## tienda (una por cadena, en el orden en que aparece la primera mejora de cada cadena).

@export var upgrades: Array[UpgradeData] = []


## Devuelve la lista de problemas del catálogo (vacía si está todo bien): datos de cada
## mejora, ids repetidos, requisitos inexistentes, cadenas que se bifurcan y ciclos.
## Que los empleados nombrados existan lo comprueba Upgrades (conoce a Employees).
func validate() -> Array[String]:
	var errors: Array[String] = []
	var seen: Dictionary = {}
	for data: UpgradeData in upgrades:
		if data == null:
			errors.append("El catálogo de mejoras tiene una entrada vacía")
			continue
		errors.append_array(data.validate())
		if seen.has(data.id):
			errors.append("Id de mejora repetido: %s" % data.id)
		seen[data.id] = true

	# Cada mejora puede tener como mucho una siguiente: las cadenas no se bifurcan.
	var successor_of: Dictionary = {}
	for data: UpgradeData in upgrades:
		if data == null or data.requires_upgrade_id == &"":
			continue
		if data.requires_upgrade_id == data.id:
			errors.append("%s: no puede requerirse a sí misma" % data.id)
		elif not seen.has(data.requires_upgrade_id):
			errors.append("%s: la mejora requerida '%s' no existe" % [data.id, data.requires_upgrade_id])
		elif successor_of.has(data.requires_upgrade_id):
			errors.append("%s: la cadena de '%s' se bifurca (ya la sigue %s)"
					% [data.id, data.requires_upgrade_id, successor_of[data.requires_upgrade_id]])
		else:
			successor_of[data.requires_upgrade_id] = data.id

	# Ciclos: se sigue la cadena hacia atrás; si da más vueltas que mejoras, hay ciclo.
	for data: UpgradeData in upgrades:
		if data == null:
			continue
		var current: UpgradeData = data
		var steps: int = 0
		while current != null and current.requires_upgrade_id != &"" and steps <= upgrades.size():
			current = find(current.requires_upgrade_id)
			steps += 1
		if steps > upgrades.size():
			errors.append("%s: la cadena de mejoras da vueltas (ciclo)" % data.id)
	return errors


func find(id: StringName) -> UpgradeData:
	for data: UpgradeData in upgrades:
		if data != null and data.id == id:
			return data
	return null
