extends PanelContainer
## Ventana de tienda con dos pestañas: mejoras (una fila por cadena) y empleados.
## Mientras no haya mejoras en el catálogo, la pestaña muestra "Próximamente...".

const EMPLOYEE_ROW: PackedScene = preload("res://scenes/ui/employee_row.tscn")
const UPGRADE_ROW: PackedScene = preload("res://scenes/ui/upgrade_row.tscn")

@onready var _title_label: Label = %TitleLabel
@onready var _tabs: TabContainer = %Tabs
@onready var _employees: VBoxContainer = %Employees
@onready var _upgrades: VBoxContainer = %Upgrades
@onready var _empty_label: Label = %EmptyLabel


func _ready() -> void:
	for data: EmployeeData in Employees.get_all():
		var row := EMPLOYEE_ROW.instantiate() as EmployeeRow
		_employees.add_child(row)
		row.setup(data)
	var heads: Array[UpgradeData] = Upgrades.get_chain_heads()
	for head: UpgradeData in heads:
		var row := UPGRADE_ROW.instantiate() as UpgradeRow
		_upgrades.add_child(row)
		row.setup(head)
	_empty_label.visible = heads.is_empty()
	_refresh_titles()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_refresh_titles()


func _refresh_titles() -> void:
	_title_label.text = tr("SHOP_BUTTON")
	_tabs.set_tab_title(0, tr("TAB_UPGRADES"))
	_tabs.set_tab_title(1, tr("TAB_PRODUCTION"))
