class_name OfflineSummary
extends Control
## Pantalla "Mientras no estabas": cuánto tiempo estuvo fuera el jugador y los tacos que se
## generaron. Congela el juego hasta pulsar Continuar. Solo muestra el informe de Offline.

const DIM_COLOR := Color(0.0, 0.0, 0.0, 0.6)
const BOX_WIDTH: float = 220.0

var _report: Dictionary = {}

var _title_label: Label
var _time_label: Label
var _tacos_label: Label
var _continue_button: Button


func _ready() -> void:
	# Debe funcionar con el juego congelado.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	hide()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready() and visible:
		_apply_texts()


## Muestra el informe y congela el juego (estado TIP de GameFlow).
func open(report: Dictionary) -> void:
	_report = report
	_apply_texts()
	show()
	GameFlow.set_state(GameFlow.State.TIP)


func _on_continue_pressed() -> void:
	hide()
	_report = {}
	if GameFlow.state == GameFlow.State.TIP:
		GameFlow.set_state(GameFlow.State.PLAYING)


func _apply_texts() -> void:
	_title_label.text = tr("OFFLINE_TITLE")
	_time_label.text = tr("OFFLINE_TIME").format({"time": NumberFormat.duration(_report.get("seconds", 0))})
	_tacos_label.text = tr("OFFLINE_TACOS").format({"amount": NumberFormat.short(_report.get("tacos", 0.0))})
	_continue_button.text = tr("OFFLINE_CONTINUE")


func _build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = DIM_COLOR
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	center.add_child(panel)
	var layout := VBoxContainer.new()
	layout.custom_minimum_size = Vector2(BOX_WIDTH, 0.0)
	layout.add_theme_constant_override(&"separation", 4)
	panel.add_child(layout)
	_title_label = _add_label(layout, true)
	_time_label = _add_label(layout, false)
	_tacos_label = _add_label(layout, false)
	_continue_button = Button.new()
	_continue_button.focus_mode = Control.FOCUS_NONE
	_continue_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_continue_button.custom_minimum_size = Vector2(100.0, 20.0)
	_continue_button.pressed.connect(_on_continue_pressed)
	layout.add_child(_continue_button)


func _add_label(parent: Control, large: bool) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if large:
		label.theme_type_variation = &"LargeLabel"
	parent.add_child(label)
	return label
