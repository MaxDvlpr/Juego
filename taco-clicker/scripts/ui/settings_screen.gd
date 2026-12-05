class_name SettingsScreen
extends Control
## Ventana de Ajustes. Las filas se generan desde Settings.SCHEMA: una etiqueta y un control
## (lista, deslizador o interruptor) por ajuste, en la pestaña que indique la tabla.
## Cambiar un control llama a Settings.set_value(); y si el ajuste cambia por otro camino
## (F11, depuración, Restablecer), la fila se actualiza sola porque escucha Settings.changed.
## Solo informa de que se quiere restablecer: main.gd pregunta y ejecuta.

signal reset_requested

const CONTROL_WIDTH: float = 150.0
const SLIDER_WIDTH: float = 106.0
const VALUE_WIDTH: float = 40.0

@onready var _tabs: TabContainer = %Tabs
@onready var _back_button: Button = %BackButton
@onready var _reset_button: Button = %ResetButton
@onready var _reset_tips_button: Button = %ResetTipsButton
@onready var _lists: Dictionary = {
	Settings.TAB_GENERAL: %GeneralList,
	Settings.TAB_SOUND: %SoundList,
	Settings.TAB_DISPLAY: %DisplayList,
}

## key -> {entry, label, control, value_label}
var _rows: Dictionary = {}


func _ready() -> void:
	hide()
	_back_button.pressed.connect(close)
	_reset_button.pressed.connect(reset_requested.emit)
	_reset_tips_button.pressed.connect(_on_reset_tips_pressed)
	for entry: Dictionary in Settings.SCHEMA:
		_build_row(entry)
	Settings.changed.connect(_on_setting_changed)
	_refresh_all()


func _notification(what: int) -> void:
	# Al cambiar el idioma se reescriben las etiquetas y las opciones (ya terminada la selección).
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_refresh_all.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"cancel"):
		close()
		get_viewport().set_input_as_handled()


func open() -> void:
	# Se reconstruye al abrir: los tamaños de ventana ofrecidos dependen de la pantalla actual.
	_refresh_all()
	_tabs.current_tab = 0
	# Solo tiene sentido si hay algún consejo oculto.
	_reset_tips_button.disabled = Tips.get_hidden_count() == 0
	show()


func close() -> void:
	hide()


## El control de un ajuste (para pruebas y, más adelante, la navegación con mando).
func get_control(key: StringName) -> Control:
	return _rows[key]["control"]


func _build_row(entry: Dictionary) -> void:
	var key: StringName = entry["key"]
	var row := HBoxContainer.new()
	_lists[entry["tab"]].add_child(row)

	var label := Label.new()
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(label)

	var control: Control
	var value_label: Label = null
	match entry["kind"]:
		Settings.Kind.CHOICE:
			var option_button := OptionButton.new()
			option_button.item_selected.connect(_on_choice_selected.bind(option_button, key))
			option_button.custom_minimum_size = Vector2(CONTROL_WIDTH, 0.0)
			control = option_button
		Settings.Kind.SLIDER:
			var slider := HSlider.new()
			slider.min_value = entry["min"]
			slider.max_value = entry["max"]
			slider.step = entry["step"]
			slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			slider.custom_minimum_size = Vector2(SLIDER_WIDTH, 0.0)
			slider.value_changed.connect(_on_slider_changed.bind(key))
			control = slider
			value_label = Label.new()
			value_label.custom_minimum_size = Vector2(VALUE_WIDTH, 0.0)
			value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			value_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		Settings.Kind.TOGGLE:
			var check := CheckButton.new()
			check.custom_minimum_size = Vector2(CONTROL_WIDTH, 0.0)
			check.toggled.connect(_on_toggled.bind(key))
			control = check
	control.focus_mode = Control.FOCUS_NONE
	row.add_child(control)
	if value_label != null:
		row.add_child(value_label)
	_rows[key] = {"entry": entry, "label": label, "control": control, "value_label": value_label}


## Reescribe textos y opciones de todas las filas y las pone al día con los valores actuales.
func _refresh_all() -> void:
	for key: StringName in _rows:
		_refresh_row(key, true)
	_update_dependencies()


## Con `rebuild` se reescriben etiqueta y opciones; sin él, solo se pone el valor actual
## (así no se tocan las listas mientras el jugador está eligiendo en una).
func _refresh_row(key: StringName, rebuild: bool) -> void:
	var row: Dictionary = _rows[key]
	var entry: Dictionary = row["entry"]
	var control: Control = row["control"]
	var value: Variant = Settings.get_value(key)
	if rebuild:
		(row["label"] as Label).text = tr(entry["label"])
	match entry["kind"]:
		Settings.Kind.CHOICE:
			var option_button := control as OptionButton
			if rebuild:
				option_button.clear()
				for option: Dictionary in Settings.get_options(key):
					option_button.add_item(tr(option["key"]) if option.has("key") else option["text"])
					option_button.set_item_metadata(option_button.item_count - 1, option["value"])
			for index: int in option_button.item_count:
				if option_button.get_item_metadata(index) == value:
					option_button.select(index)
		Settings.Kind.SLIDER:
			(control as HSlider).set_value_no_signal(float(value))
			(row["value_label"] as Label).text = "%d %%" % int(value)
		Settings.Kind.TOGGLE:
			(control as CheckButton).set_pressed_no_signal(value as bool)


## El tamaño de ventana solo aplica a los modos de ventana: con pantalla completa se apaga.
func _update_dependencies() -> void:
	var scale_list := _rows[Settings.WINDOW_SCALE]["control"] as OptionButton
	scale_list.disabled = Settings.get_value(Settings.WINDOW_MODE) == Settings.WindowMode.FULLSCREEN


func _on_setting_changed(key: StringName) -> void:
	if _rows.has(key):
		_refresh_row(key, false)
	_update_dependencies()


func _on_choice_selected(index: int, option_button: OptionButton, key: StringName) -> void:
	Settings.set_value(key, option_button.get_item_metadata(index))


func _on_slider_changed(value: float, key: StringName) -> void:
	Settings.set_value(key, int(value))


func _on_toggled(pressed: bool, key: StringName) -> void:
	Settings.set_value(key, pressed)
	


func _on_reset_tips_pressed() -> void:
	Tips.reset_hidden()
	_reset_tips_button.disabled = true
