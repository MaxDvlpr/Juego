class_name StatsPanel
extends PanelContainer
## Ventana de estadísticas: flotante y arrastrable como la tienda (usa window_title_bar.gd).
## Muestra las de la partida o las globales. Las filas salen de Stats.STATS, una caja por grupo.
## Solo trabaja mientras está visible: se refresca al abrirse y cada REFRESH_SECONDS.

const REFRESH_SECONDS: float = 0.5
const HEADER_COLOR: Color = Color(1.0, 0.8, 0.35)
const VALUE_COLOR: Color = Color(0.85, 0.85, 0.85)

@onready var _title_label: Label = %TitleLabel
@onready var _game_button: Button = %GameScopeButton
@onready var _global_button: Button = %GlobalScopeButton
@onready var _list: VBoxContainer = %List

var _scope: Stats.Scope = Stats.Scope.GAME
## clave -> {entry, row, label, value}
var _rows: Dictionary = {}
## grupo -> {box, header}
var _groups: Dictionary = {}
var _since_refresh: float = 0.0


func _ready() -> void:
	var scope_group := ButtonGroup.new()
	for button: Button in [_game_button, _global_button]:
		button.toggle_mode = true
		button.focus_mode = Control.FOCUS_NONE
		button.button_group = scope_group
	_game_button.button_pressed = true
	_game_button.pressed.connect(set_scope.bind(Stats.Scope.GAME))
	_global_button.pressed.connect(set_scope.bind(Stats.Scope.GLOBAL))
	_build_rows()
	hide()
	set_process(false)
	_refresh_texts()


func _notification(what: int) -> void:
	if not is_node_ready():
		return
	if what == NOTIFICATION_VISIBILITY_CHANGED:
		# Cerrada no trabaja; al abrirse se pone al día en el acto.
		set_process(is_visible_in_tree())
		_since_refresh = 0.0
		_refresh_values()
	elif what == NOTIFICATION_TRANSLATION_CHANGED:
		_refresh_texts()


func _process(delta: float) -> void:
	_since_refresh += delta
	if _since_refresh >= REFRESH_SECONDS:
		_since_refresh = 0.0
		_refresh_values()


func set_scope(scope: Stats.Scope) -> void:
	_scope = scope
	(_game_button if scope == Stats.Scope.GAME else _global_button).button_pressed = true
	_refresh_texts()


## Fuera de una partida (pantalla de inicio) solo tienen sentido las globales.
func set_game_scope_available(available: bool) -> void:
	_game_button.disabled = not available
	if not available:
		set_scope(Stats.Scope.GLOBAL)


# --- Para las autopruebas ---

func get_row_count() -> int:
	return _rows.size()


func is_row_shown(key: StringName) -> bool:
	return (_rows[key]["row"] as Control).visible


func get_value_text(key: StringName) -> String:
	return (_rows[key]["value"] as Label).text


# --- Interno ---

func _build_rows() -> void:
	for entry: Dictionary in Stats.STATS:
		var group: StringName = entry["group"]
		if not _groups.has(group):
			var box := VBoxContainer.new()
			box.add_theme_constant_override("separation", 1)
			var header := Label.new()
			header.modulate = HEADER_COLOR
			box.add_child(header)
			_list.add_child(box)
			_groups[group] = {"box": box, "header": header}
		var row := HBoxContainer.new()
		if entry.has("hint"):
			row.mouse_filter = Control.MOUSE_FILTER_STOP
		var label := Label.new()
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var value := Label.new()
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		value.modulate = VALUE_COLOR
		row.add_child(label)
		row.add_child(value)
		(_groups[group]["box"] as VBoxContainer).add_child(row)
		_rows[entry["key"]] = {"entry": entry, "row": row, "label": label, "value": value}


## Textos y qué filas se ven según el ámbito (las globales tienen filas y etiquetas propias).
func _refresh_texts() -> void:
	_title_label.text = tr("STATS_TITLE")
	_game_button.text = tr("STATS_SCOPE_GAME")
	_global_button.text = tr("STATS_SCOPE_GLOBAL")
	var global: bool = _scope == Stats.Scope.GLOBAL
	var groups_with_rows: Dictionary = {}
	for key: StringName in _rows:
		var row: Dictionary = _rows[key]
		var entry: Dictionary = row["entry"]
		var shown: bool = global or not entry.get("global_only", false)
		(row["row"] as Control).visible = shown
		var label_key: String = entry.get("label_global", entry["label"]) if global else entry["label"]
		(row["label"] as Label).text = tr(label_key)
		if entry.has("hint"):
			(row["row"] as Control).tooltip_text = tr(entry["hint"])
		if shown:
			groups_with_rows[entry["group"]] = true
	for group: StringName in _groups:
		(_groups[group]["header"] as Label).text = tr("STATS_GROUP_" + str(group).to_upper())
		(_groups[group]["box"] as Control).visible = groups_with_rows.has(group)
	_refresh_values()


func _refresh_values() -> void:
	if not is_visible_in_tree():
		return
	for key: StringName in _rows:
		var row: Dictionary = _rows[key]
		if (row["row"] as Control).visible:
			(row["value"] as Label).text = Stats.format_value(key, Stats.get_value(key, _scope))
