class_name UpgradeRow
extends PanelContainer
## Fila de la tienda para una mejora disponible: nombre, efecto, precio y su descripción
## como tooltip. La tienda solo crea filas de mejoras que ya cumplen sus requisitos y la
## quita al comprarla. Solo trabaja mientras es visible (ventana abierta y pestaña activa).

var _upgrade_id: StringName = &""
var _cost: float = INF
var _affordable: bool = false

@onready var _icon: ColorRect = %Icon
@onready var _name_label: Label = %NameLabel
@onready var _detail_label: Label = %DetailLabel
@onready var _buy_button: Button = %BuyButton


func _ready() -> void:
	_buy_button.pressed.connect(_on_buy_pressed)
	Wallet.tacos_changed.connect(_on_tacos_changed)


func setup(data: UpgradeData) -> void:
	_upgrade_id = data.id
	_refresh()


func _notification(what: int) -> void:
	if not is_node_ready():
		return
	if what == NOTIFICATION_VISIBILITY_CHANGED or what == NOTIFICATION_TRANSLATION_CHANGED:
		_refresh()


func _on_buy_pressed() -> void:
	Upgrades.buy(_upgrade_id)


func _on_tacos_changed(_amount: float) -> void:
	if not is_visible_in_tree():
		return
	var affordable: bool = _cost <= Wallet.tacos
	if affordable != _affordable:
		_set_affordable(affordable)


func _refresh() -> void:
	if not is_visible_in_tree():
		return
	var data: UpgradeData = Upgrades.get_data(_upgrade_id)
	if data == null:
		return
	_name_label.text = tr(data.name_key)
	_detail_label.text = Upgrades.describe(data)
	# La descripción aparece al pasar el ratón por la fila o por su botón.
	var description: String = Upgrades.describe_long(data)
	tooltip_text = description
	_buy_button.tooltip_text = description
	_cost = data.cost
	_buy_button.text = tr("BUY_COST").format({"cost": NumberFormat.short(_cost)})
	_set_affordable(Wallet.can_afford(_cost))


func _set_affordable(value: bool) -> void:
	_affordable = value
	_buy_button.disabled = not value
