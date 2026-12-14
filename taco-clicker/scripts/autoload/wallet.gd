extends Node
## Monedero: los tacos que tienes, todo lo ganado en la partida y el clic (ganar tacos a mano).
## Los demás sistemas escuchan sus señales; nadie cambia `tacos` directamente.

signal tacos_changed(new_amount: float)
## Se emite cada vez que se ganan tacos (clic, producción u otra fuente). Gastar no la emite.
signal tacos_earned(amount: float, source: StringName)
## Se emite en cada clic del jugador (la usan los bonos, las estadísticas y el tutorial).
signal clicked

const BASE_TACOS_PER_CLICK: float = 1.0
## De dónde vienen los tacos ganados (para las estadísticas).
const SOURCE_CLICK: StringName = &"click"
const SOURCE_PRODUCTION: StringName = &"production"
const SOURCE_OTHER: StringName = &"other"

var tacos: float = 0.0
## Todo lo que se ha ganado en la partida (no baja al comprar). Es la cifra oficial.
var tacos_earned_total: float = 0.0


func _ready() -> void:
	SaveManager.register_section(&"wallet", self)
	SaveManager.game_loaded.connect(_on_game_loaded)


func click() -> void:
	add_tacos(get_tacos_per_click(), SOURCE_CLICK)
	clicked.emit()


## Tacos que da un clic ahora mismo (valor base con los modificadores de CLICK).
func get_tacos_per_click() -> float:
	return Modifiers.get_value(Modifiers.CLICK, BASE_TACOS_PER_CLICK)


func add_tacos(amount: float, source: StringName = SOURCE_OTHER) -> void:
	if not is_finite(amount) or amount < 0.0:
		push_error("Wallet.add_tacos: cantidad inválida (%s)" % amount)
		return
	tacos += amount
	tacos_earned_total += amount
	tacos_changed.emit(tacos)
	tacos_earned.emit(amount, source)


func can_afford(amount: float) -> bool:
	return tacos >= amount


func spend_tacos(amount: float) -> bool:
	if not is_finite(amount) or amount < 0.0 or not can_afford(amount):
		return false
	tacos -= amount
	tacos_changed.emit(tacos)
	return true


# --- Guardado ---

func save_data() -> Dictionary:
	return {
		"tacos": tacos,
		"tacos_earned_total": tacos_earned_total,
	}


## Ficha del hueco: lo que tienes ahora (currencies) y lo ganado en total (lifetime).
## Cada moneda nueva (por ejemplo los Golden Tacos) aportará las suyas.
func save_summary() -> Dictionary:
	return {
		"currencies": {"tacos": tacos},
		"lifetime": {"tacos": tacos_earned_total},
	}


func load_data(data: Dictionary) -> void:
	tacos_earned_total = SaveManager.read_float(data, "tacos_earned_total", 0.0)
	tacos = SaveManager.read_float(data, "tacos", 0.0, 0.0, tacos_earned_total)


func _on_game_loaded() -> void:
	tacos_changed.emit(tacos)
