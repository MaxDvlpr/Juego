extends PanelContainer
## Ventana de tienda con dos pestañas: mejoras y empleados.
## Mejoras: una fila por cada mejora disponible (requisitos cumplidos y sin comprar), de la
## más barata a la más cara. La lista se revisa al comprar, al subir un empleado, al cambiar
## una estadística y, por los tacos ganados, como mucho cada UPGRADE_CHECK_SECONDS. Solo
## mientras la pestaña está a la vista. Sin mejoras disponibles: "Sin mejoras por ahora".

const EMPLOYEE_ROW: PackedScene = preload("res://scenes/ui/employee_row.tscn")
const UPGRADE_ROW: PackedScene = preload("res://scenes/ui/upgrade_row.tscn")
const UPGRADE_CHECK_SECONDS: float = 0.25

@onready var _title_label: Label = %TitleLabel
@onready var _tabs: TabContainer = %Tabs
@onready var _employees: VBoxContainer = %Employees
@onready var _upgrades: VBoxContainer = %Upgrades
@onready var _empty_label: Label = %EmptyLabel

## Ids de las mejoras que muestra ahora (para no rehacer la lista si no cambió).
var _upgrade_ids: Array[StringName] = []
var _since_check: float = 0.0


func _ready() -> void:
	for data: EmployeeData in Employees.get_all():
		var row := EMPLOYEE_ROW.instantiate() as EmployeeRow
		_employees.add_child(row)
		row.setup(data)
	Upgrades.changed.connect(_refresh_upgrades)
	Employees.level_changed.connect(_on_employee_level_changed)
	Stats.changed.connect(_on_stat_changed)
	_upgrades.visibility_changed.connect(_on_upgrades_visibility_changed)
	_on_upgrades_visibility_changed()
	_refresh_titles()


func _process(delta: float) -> void:
	_since_check += delta
	if _since_check >= UPGRADE_CHECK_SECONDS:
		_since_check = 0.0
		_refresh_upgrades()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_refresh_titles()


func _refresh_titles() -> void:
	_title_label.text = tr("SHOP_BUTTON")
	_tabs.set_tab_title(0, tr("TAB_UPGRADES"))
	_tabs.set_tab_title(1, tr("TAB_PRODUCTION"))


# --- Mejoras disponibles ---

## Solo se revisa (y cuenta el tiempo) mientras la pestaña de mejoras está a la vista.
func _on_upgrades_visibility_changed() -> void:
	set_process(_upgrades.is_visible_in_tree())
	_refresh_upgrades()


func _on_employee_level_changed(_id: StringName, _level: int) -> void:
	_refresh_upgrades()


func _on_stat_changed(_key: StringName) -> void:
	_refresh_upgrades()


func _refresh_upgrades() -> void:
	if not _upgrades.is_visible_in_tree():
		return
	var available: Array[UpgradeData] = Upgrades.get_available()
	var ids: Array[StringName] = []
	for data: UpgradeData in available:
		ids.append(data.id)
	if ids == _upgrade_ids:
		return
	_upgrade_ids = ids
	for child: Node in _upgrades.get_children():
		if child != _empty_label:
			child.queue_free()
	for data: UpgradeData in available:
		var row := UPGRADE_ROW.instantiate() as UpgradeRow
		_upgrades.add_child(row)
		row.setup(data)
	_empty_label.visible = available.is_empty()
