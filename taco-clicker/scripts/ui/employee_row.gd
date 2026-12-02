class_name EmployeeRow
extends PanelContainer
## Fila de la tienda para un empleado: muestra sus datos y permite comprarlo.
## Si el empleado está bloqueado, muestra "???" y su requisito.
## Solo trabaja mientras es visible (ventana abierta y pestaña activa): al volver a
## mostrarse se refresca entera, y mientras está oculta ignora todas las señales.

## Color con el que se oscurece el icono mientras el empleado está bloqueado.
const LOCKED_TINT: Color = Color(0.15, 0.15, 0.15)

var _employee_id: StringName = &""
## Costo del siguiente nivel; INF si no se puede comprar (bloqueado o al máximo).
var _cost: float = INF
var _affordable: bool = false

@onready var _icon: ColorRect = %Icon
@onready var _name_label: Label = %NameLabel
@onready var _detail_label: Label = %DetailLabel
@onready var _buy_button: Button = %BuyButton


func _ready() -> void:
	_buy_button.pressed.connect(_on_buy_pressed)
	GameState.tacos_changed.connect(_on_tacos_changed)
	GameState.employee_level_changed.connect(_on_employee_level_changed)


func setup(data: EmployeeData) -> void:
	_employee_id = data.id
	_refresh()


func _notification(what: int) -> void:
	if not is_node_ready():
		return
	# Al mostrarse (o al cambiar el idioma) la fila se actualiza entera.
	if what == NOTIFICATION_VISIBILITY_CHANGED or what == NOTIFICATION_TRANSLATION_CHANGED:
		_refresh()


func _on_buy_pressed() -> void:
	GameState.buy_employee(_employee_id)


func _on_tacos_changed(_amount: float) -> void:
	if not is_visible_in_tree():
		return
	# Solo se toca el botón cuando cambia si se puede pagar. INF nunca se cumple.
	var affordable: bool = _cost <= GameState.tacos
	if affordable != _affordable:
		_set_affordable(affordable)


func _on_employee_level_changed(id: StringName, _level: int) -> void:
	if not is_visible_in_tree():
		return
	var data: EmployeeData = GameState.get_employee_data(_employee_id)
	if data == null:
		return
	# Cambia el nivel de este empleado o del que hay que mejorar para desbloquearlo.
	if id == _employee_id or id == data.unlock_employee_id:
		_refresh()


func _refresh() -> void:
	if not is_visible_in_tree():
		return
	var data: EmployeeData = GameState.get_employee_data(_employee_id)
	if data == null:
		return
	if not GameState.is_employee_unlocked(_employee_id):
		_show_locked(data)
		return
	var level: int = GameState.get_employee_level(_employee_id)
	_icon.modulate = Color.WHITE
	_buy_button.show()
	_name_label.text = tr(data.name_key)
	_detail_label.text = tr("EMPLOYEE_DETAIL").format({
		"level": level,
		"tps": NumberFormat.rate(data.tps_at_level(level)),
	})
	if level >= data.max_level:
		_cost = INF
		_buy_button.text = tr("MAX_LEVEL")
		_set_affordable(false)
		return
	_cost = data.cost_for_next_level(level)
	_buy_button.text = tr("BUY_COST").format({"cost": NumberFormat.short(_cost)})
	_set_affordable(GameState.can_afford(_cost))


func _show_locked(data: EmployeeData) -> void:
	var required: EmployeeData = GameState.get_employee_data(data.unlock_employee_id)
	var required_name: String = tr(required.name_key) if required != null else "???"
	_icon.modulate = LOCKED_TINT
	_name_label.text = "???"
	_detail_label.text = tr("EMPLOYEE_REQUIRES").format({
		"name": required_name,
		"level": data.unlock_level,
	})
	_buy_button.hide()
	_cost = INF
	_set_affordable(false)


func _set_affordable(value: bool) -> void:
	_affordable = value
	_buy_button.disabled = not value
