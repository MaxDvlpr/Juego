extends Node
## Mejoras de compra única. Guarda qué mejoras tiene la partida (id -> nivel; hoy 0 o 1)
## y registra sus efectos en Modifiers, con una fuente propia por mejora. El valor sale
## siempre de los datos: un rebalanceo llega a todas las partidas.
## La tienda muestra las disponibles: sin comprar, con sus requisitos cumplidos y con al menos
## VISIBLE_AT_PRICE_RATIO de su precio ganado en la partida (o marcadas como always_visible).
## Siempre hay al menos una a la vista: si no hubiera ninguna, se muestra la más barata que falte.

## Se emite al comprar una mejora.
signal purchased(id: StringName)
## Se emite al comprar o al cargar una partida: la tienda se refresca.
signal changed

## Privado: el resto del juego pide las mejoras con get_all() y get_available().
const _CATALOG: UpgradeCatalog = preload("res://data/upgrade_catalog.tres")
## Cada mejora registra sus modificadores como "upgrade:" + su id.
const SOURCE_PREFIX: String = "upgrade:"
## Una mejora aparece en la tienda al haber ganado en la partida esta parte de su precio.
const VISIBLE_AT_PRICE_RATIO: float = 0.5

# id de la mejora -> nivel (0 = no comprada)
var _levels: Dictionary = {}


func _ready() -> void:
	SaveManager.register_section(&"upgrades", self)
	SaveManager.game_loaded.connect(_on_game_loaded)


# --- Consultas ---

func get_all() -> Array[UpgradeData]:
	return _CATALOG.upgrades


func get_data(id: StringName) -> UpgradeData:
	return _CATALOG.find(id)


## Errores en los datos del catálogo, incluidos empleados que no existen.
func validate_catalog() -> Array[String]:
	var errors: Array[String] = _CATALOG.validate()
	for data: UpgradeData in get_all():
		if data == null:
			continue
		if data.requires_stat != &"" and not Stats.has_stat(data.requires_stat):
			errors.append("%s: la estadística requerida '%s' no existe" % [data.id, data.requires_stat])
		if data.requires_employee_id != &"" and Employees.get_data(data.requires_employee_id) == null:
			errors.append("%s: el empleado requerido '%s' no existe" % [data.id, data.requires_employee_id])
		for effect: UpgradeEffect in data.effects:
			if effect != null and effect.target == UpgradeEffect.Target.EMPLOYEE \
					and Employees.get_data(effect.employee_id) == null:
				errors.append("%s: el efecto nombra al empleado '%s', que no existe" % [data.id, effect.employee_id])
	return errors


func is_owned(id: StringName) -> bool:
	return int(_levels.get(id, 0)) >= 1


## Cantidad de mejoras compradas (para estadísticas e interfaz).
func get_owned_count() -> int:
	var count: int = 0
	for id: StringName in _levels:
		if is_owned(id):
			count += 1
	return count


## ¿Se cumplen los requisitos de esta mejora? (no mira si ya está comprada ni el precio)
func requirements_met(data: UpgradeData) -> bool:
	if data.requires_upgrade_id != &"" and not is_owned(data.requires_upgrade_id):
		return false
	if data.requires_employee_id != &"" \
			and Employees.get_level(data.requires_employee_id) < data.requires_employee_level:
		return false
	if data.requires_all_employees_level > 0 \
			and lowest_employee_level() < data.requires_all_employees_level:
		return false
	if data.requires_stat != &"" and Stats.get_value(data.requires_stat) < data.requires_stat_amount:
		return false
	return Wallet.tacos_earned_total >= data.requires_tacos_earned


## Nivel del empleado más atrasado (para los requisitos de "todos los empleados").
func lowest_employee_level() -> int:
	var lowest: int = -1
	for employee: EmployeeData in Employees.get_all():
		var level: int = Employees.get_level(employee.id)
		if lowest < 0 or level < lowest:
			lowest = level
	return maxi(lowest, 0)


func can_buy(id: StringName) -> bool:
	var data: UpgradeData = get_data(id)
	return data != null and not is_owned(id) and requirements_met(data) and Wallet.can_afford(data.cost)


func buy(id: StringName) -> bool:
	var data: UpgradeData = get_data(id)
	if data == null or is_owned(id) or not requirements_met(data):
		return false
	if not Wallet.spend_tacos(data.cost):
		return false
	_levels[id] = 1
	apply_effects(data)
	purchased.emit(id)
	changed.emit()
	return true


# --- Disponibles ---

## Mejoras que se ven en la tienda, de la más barata a la más cara. Nunca queda vacía
## mientras falte alguna: si ninguna llega todavía a la regla del precio, se muestra la más
## barata de las que cumplen sus requisitos.
func get_available() -> Array[UpgradeData]:
	var result: Array[UpgradeData] = []
	var cheapest: UpgradeData = null
	for data: UpgradeData in get_all():
		if data == null or is_owned(data.id) or not requirements_met(data):
			continue
		if is_price_visible(data):
			result.append(data)
		if cheapest == null or data.cost < cheapest.cost:
			cheapest = data
	if result.is_empty() and cheapest != null:
		result.append(cheapest)
	result.sort_custom(func(a: UpgradeData, b: UpgradeData) -> bool: return a.cost < b.cost)
	return result


## ¿Ya se ganó en la partida la parte del precio que hace falta para verla?
func is_price_visible(data: UpgradeData) -> bool:
	return data.always_visible or Wallet.tacos_earned_total >= data.cost * VISIBLE_AT_PRICE_RATIO


# --- Efectos ---

func source_for(id: StringName) -> StringName:
	return StringName(SOURCE_PREFIX + String(id))


## Registra los efectos de la mejora en Modifiers (volver a llamarla no los duplica).
func apply_effects(data: UpgradeData) -> void:
	for effect: UpgradeEffect in data.effects:
		if effect == null:
			continue
		var op: Modifiers.Op = Modifiers.Op.MULT if effect.kind == UpgradeEffect.Kind.MULTIPLY \
				else Modifiers.Op.ADD
		Modifiers.set_modifier(_stat_for(effect), source_for(data.id), op, effect.value)


func remove_effects(data: UpgradeData) -> void:
	Modifiers.remove_source(source_for(data.id))


## Texto del efecto generado desde los datos, por ejemplo "Clic ×2" o "Popularidad +0.05".
func describe(data: UpgradeData) -> String:
	var parts: PackedStringArray = []
	for effect: UpgradeEffect in data.effects:
		if effect == null:
			continue
		var key: String = "UPGRADE_EFFECT_MULTIPLY" if effect.kind == UpgradeEffect.Kind.MULTIPLY \
				else "UPGRADE_EFFECT_ADD"
		parts.append(tr(key).format({
			"target": _target_name(effect),
			"value": NumberFormat.plain(effect.value, 3),
		}))
	return ", ".join(parts)


## Descripción larga para el tooltip, con {value} rellenado desde el primer efecto.
## Vacía si la mejora no tiene desc_key.
func describe_long(data: UpgradeData) -> String:
	if data.desc_key.is_empty():
		return ""
	var value: float = data.effects[0].value if not data.effects.is_empty() and data.effects[0] != null else 0.0
	return tr(data.desc_key).format({"value": NumberFormat.plain(value, 3)})


func _stat_for(effect: UpgradeEffect) -> StringName:
	match effect.target:
		UpgradeEffect.Target.PRODUCTION:
			return Modifiers.TPS
		UpgradeEffect.Target.EMPLOYEE:
			return Modifiers.employee_tps_stat(effect.employee_id)
		UpgradeEffect.Target.POPULARITY_STEP:
			return Modifiers.POPULARITY_STEP
		UpgradeEffect.Target.RUSH_TACOS:
			return Modifiers.RUSH_TACOS
		UpgradeEffect.Target.RUSH_LIFETIME:
			return Modifiers.RUSH_LIFETIME
		UpgradeEffect.Target.RUSH_BONUS_SECONDS:
			return Modifiers.RUSH_BONUS_SECONDS
	return Modifiers.CLICK


func _target_name(effect: UpgradeEffect) -> String:
	match effect.target:
		UpgradeEffect.Target.PRODUCTION:
			return tr("UPGRADE_TARGET_PRODUCTION")
		UpgradeEffect.Target.EMPLOYEE:
			var employee: EmployeeData = Employees.get_data(effect.employee_id)
			return tr(employee.name_key) if employee != null else "???"
		UpgradeEffect.Target.POPULARITY_STEP:
			return tr("UPGRADE_TARGET_POPULARITY")
		UpgradeEffect.Target.RUSH_TACOS:
			return tr("UPGRADE_TARGET_RUSH_TACOS")
		UpgradeEffect.Target.RUSH_LIFETIME:
			return tr("UPGRADE_TARGET_RUSH_LIFETIME")
		UpgradeEffect.Target.RUSH_BONUS_SECONDS:
			return tr("UPGRADE_TARGET_RUSH_BONUS")
	return tr("UPGRADE_TARGET_CLICK")


# --- Guardado ---

func save_data() -> Dictionary:
	var levels: Dictionary = {}
	for id: StringName in _levels:
		levels[str(id)] = _levels[id]
	return {"levels": levels}


func load_data(data: Dictionary) -> void:
	# Primero se quitan los efectos de la partida anterior; luego se aplican los de esta.
	for upgrade: UpgradeData in get_all():
		if upgrade != null:
			remove_effects(upgrade)
	_levels.clear()
	var raw_levels: Variant = data.get("levels", {})
	var saved_levels: Dictionary = raw_levels if raw_levels is Dictionary else {}
	# Solo se aceptan mejoras que existen en el catálogo (hoy, nivel 0 o 1).
	for upgrade: UpgradeData in get_all():
		if upgrade == null:
			continue
		var level: int = SaveManager.read_int(saved_levels, str(upgrade.id), 0, 0, 1)
		if level > 0:
			_levels[upgrade.id] = level
			apply_effects(upgrade)


func _on_game_loaded() -> void:
	changed.emit()
