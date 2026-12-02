extends PanelContainer
## Ventana de tienda con dos pestañas:
## mejoras del local (ingreso activo) y empleados (ingreso pasivo).

const EMPLOYEE_ROW: PackedScene = preload("res://scenes/ui/employee_row.tscn")

@onready var _title_label: Label = %TitleLabel
@onready var _tabs: TabContainer = %Tabs
@onready var _employees: VBoxContainer = %Employees


func _ready() -> void:
	for data: EmployeeData in GameState.get_all_employees():
		var row := EMPLOYEE_ROW.instantiate() as EmployeeRow
		_employees.add_child(row)
		row.setup(data)
	_refresh_titles()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_refresh_titles()


func _refresh_titles() -> void:
	_title_label.text = tr("SHOP_BUTTON")
	_tabs.set_tab_title(0, tr("TAB_UPGRADES"))
	_tabs.set_tab_title(1, tr("TAB_PRODUCTION"))
