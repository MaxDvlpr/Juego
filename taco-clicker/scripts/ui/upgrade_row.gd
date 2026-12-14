class_name UpgradeRow
extends PanelContainer
## Fila de la tienda para una cadena de mejoras: muestra su siguiente mejora sin comprar.
## Si no se cumplen sus requisitos, la muestra apagada con el requisito que falta.
## Con la cadena completa, muestra la última mejora como comprada.
## Solo trabaja mientras es visible (ventana abierta y pestaña activa): al volver a
## mostrarse se refresca entera, y mientras está oculta ignora las señales.

## Color con el que se oscurece el icono mientras la mejora está bloqueada o comprada.
const LOCKED_TINT: Color = Color(0.15, 0.15, 0.15)

## Primera mejora de la cadena: identifica a la fila.
var _head_id: StringName = &""
## Mejora que muestra ahora (null si la cadena no existe).
var _current: UpgradeData = null
var _locked: bool = false
## Precio de la mejora mostrada; INF si no se puede comprar (bloqueada o completa).
var _cost: float = INF
var _affordable: bool = false

@onready var _icon: ColorRect = %Icon
@onready var _name_label: Label = %NameLabel
@onready var _detail_label: Label = %DetailLabel
@onready var _buy_button: Button = %BuyButton


func _ready() -> void:
	_buy_button.pressed.connect(_on_buy_pressed)
	Wallet.tacos_changed.connect(_on_tacos_changed)
	Employees.level_changed.connect(_on_employee_level_changed)
	Upgrades.changed.connect(_refresh)


func setup(head: UpgradeData) -> void:
	_head_id = head.id
	_refresh()


func _notification(what: int) -> void:
	if not is_node_ready():
		return
	# Al mostrarse (o al cambiar el idioma) la fila se actualiza entera.
	if what == NOTIFICATION_VISIBILITY_CHANGED or what == NOTIFICATION_TRANSLATION_CHANGED:
		_refresh()


func _on_buy_pressed() -> void:
	if _current != null:
		Upgrades.buy(_current.id)


func _on_tacos_changed(_amount: float) -> void:
	if not is_visible_in_tree() or _current == null:
		return
	# Ganar tacos puede cumplir un requisito de "tacos ganados".
	if _locked:
		if Upgrades.requirements_met(_current):
			_refresh()
		return
	var affordable: bool = _cost <= Wallet.tacos
	if affordable != _affordable:
		_set_affordable(affordable)


func _on_employee_level_changed(id: StringName, _level: int) -> void:
	if not is_visible_in_tree() or _current == null:
		return
	if _locked and id == _current.requires_employee_id:
		_refresh()


func _refresh() -> void:
	if not is_visible_in_tree():
		return
	_current = Upgrades.get_next_in_chain(_head_id)
	if _current == null:
		_show_completed(Upgrades.get_last_in_chain(_head_id))
		return
	_name_label.text = tr(_current.name_key)
	_locked = not Upgrades.requirements_met(_current)
	if _locked:
		_show_locked()
		return
	_icon.modulate = Color.WHITE
	_detail_label.text = Upgrades.describe(_current)
	_cost = _current.cost
	_buy_button.show()
	_buy_button.text = tr("BUY_COST").format({"cost": NumberFormat.short(_cost)})
	_set_affordable(Wallet.can_afford(_cost))


func _show_locked() -> void:
	_icon.modulate = LOCKED_TINT
	_detail_label.text = _requirement_text(_current)
	_buy_button.hide()
	_cost = INF
	_set_affordable(false)


func _show_completed(last: UpgradeData) -> void:
	_locked = false
	_icon.modulate = LOCKED_TINT
	_name_label.text = tr(last.name_key) if last != null else "???"
	_detail_label.text = Upgrades.describe(last) if last != null else ""
	_buy_button.show()
	_buy_button.text = tr("UPGRADE_OWNED")
	_cost = INF
	_set_affordable(false)


## El primer requisito que falta, escrito para el jugador.
func _requirement_text(data: UpgradeData) -> String:
	if data.requires_employee_id != &"" \
			and Employees.get_level(data.requires_employee_id) < data.requires_employee_level:
		var employee: EmployeeData = Employees.get_data(data.requires_employee_id)
		return tr("EMPLOYEE_REQUIRES").format({
			"name": tr(employee.name_key) if employee != null else "???",
			"level": data.requires_employee_level,
		})
	return tr("UPGRADE_REQUIRES_TACOS").format({"amount": NumberFormat.short(data.requires_tacos_earned)})


func _set_affordable(value: bool) -> void:
	_affordable = value
	_buy_button.disabled = not value
