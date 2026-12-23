extends CanvasLayer
## Consejos contextuales: avisos breves que aparecen cuando pasa algo (por ejemplo, poder pagar
## la primera mejora). Congelan el juego (GameFlow.State.TIP) hasta que el jugador
## pulsa Entendido. Cada uno trae "No volver a mostrar"; esa elección es del equipo, no de la
## partida, y vive en su propio archivo (tips.cfg).
## Añadir un consejo = una entrada en TIPS + su clave de traducción + quien lo dispare.
## Los de lección ("lesson": true) son pasos de una explicación: siempre se muestran y no
## tienen "No volver a mostrar". Quien la dirige encadena los pasos con la señal `closed`.

## Se emite al cerrar un consejo (después de devolver el juego a PLAYING).
signal closed(id: StringName)

const TIPS_PATH: String = "user://tips.cfg"
const FILE_VERSION: int = 1
const TIPS: Array[Dictionary] = [
	{"id": &"upgrade_ready", "text": "TIP_UPGRADE_READY"},
	{"id": &"rush_intro", "text": "TIP_RUSH_INTRO", "lesson": true},
	{"id": &"rush_result", "text": "TIP_RUSH_RESULT", "lesson": true},
	{"id": &"rush_burnt", "text": "TIP_RUSH_BURNT", "lesson": true},
	{"id": &"rush_popularity", "text": "TIP_RUSH_POPULARITY", "lesson": true},
	{"id": &"integrity_warning", "text": "TIP_INTEGRITY_WARNING", "lesson": true},
]
const DIM_COLOR: Color = Color(0.0, 0.0, 0.0, 0.5)
const FRAME_COLOR: Color = Color(1.0, 0.8, 0.35)
const FRAME_MARGIN: float = 2.0
const BOX_WIDTH: float = 260.0

## id -> clave de texto
var _texts: Dictionary = {}
## id -> true (consejos de lección)
var _lessons: Dictionary = {}
## id -> true (consejos que el jugador pidió no volver a ver)
var _hidden: Dictionary = {}
var _current: StringName = &""
var _target: Control = null
var _values: Dictionary = {}

var _root: Control
var _frame: ReferenceRect
var _box: PanelContainer
var _label: Label
var _dont_show: CheckBox
var _ok_button: Button


func _ready() -> void:
	layer = 60
	# Debe funcionar con el juego congelado.
	process_mode = Node.PROCESS_MODE_ALWAYS
	for tip: Dictionary in TIPS:
		_texts[StringName(tip["id"])] = tip["text"]
		if tip.get("lesson", false):
			_lessons[StringName(tip["id"])] = true
	_build_ui()
	_root.hide()
	_load()


func _unhandled_input(event: InputEvent) -> void:
	if is_showing() and event.is_action_pressed(&"cancel"):
		_close()
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_showing():
		_apply_texts()


# --- Uso desde el juego ---

func is_showing() -> bool:
	return _current != &""


## Muestra un consejo si no está oculto, no hay tutorial y se está jugando. `target` es el
## elemento al que se refiere (se enmarca); `values` rellena las {marcas} del texto.
## `force` lo muestra aunque esté oculto (para probarlo). true si se mostró.
func show_tip(id: StringName, target: Control = null, values: Dictionary = {}, force: bool = false) -> bool:
	if not _texts.has(id):
		push_error("Tips: consejo desconocido '%s'" % id)
		return false
	if is_showing() or Tutorial.is_active() or not GameFlow.is_playing():
		return false
	if _hidden.has(id) and not force and not _lessons.has(id):
		return false
	_current = id
	_target = target
	_values = values
	_dont_show.set_pressed_no_signal(false)
	_apply_texts()
	GameFlow.set_state(GameFlow.State.TIP)
	_root.show()
	# Con el texto ya puesto, el cuadro conoce su tamaño en el siguiente fotograma.
	_layout.call_deferred()
	return true


func is_hidden(id: StringName) -> bool:
	return _hidden.has(id)


func set_hidden(id: StringName, hidden: bool) -> void:
	if hidden:
		_hidden[id] = true
	else:
		_hidden.erase(id)
	_save()


## Vuelve a mostrar todos los consejos (botón de Ajustes).
func reset_hidden() -> void:
	_hidden.clear()
	_save()


func get_hidden_count() -> int:
	return _hidden.size()


## Errores de la tabla (para las autopruebas).
func validate_tips() -> Array[String]:
	var errors: Array[String] = []
	for tip: Dictionary in TIPS:
		if tr(tip["text"]) == tip["text"]:
			errors.append("falta la traducción %s" % tip["text"])
	return errors


# --- Interno ---

func _close() -> void:
	var id: StringName = _current
	if _dont_show.button_pressed and not _lessons.has(id):
		set_hidden(id, true)
	_current = &""
	_target = null
	_root.hide()
	if GameFlow.state == GameFlow.State.TIP:
		GameFlow.set_state(GameFlow.State.PLAYING)
	closed.emit(id)


func _apply_texts() -> void:
	_label.text = tr(_texts[_current]).format(_values)
	_dont_show.text = tr("TIP_DONT_SHOW")
	_dont_show.visible = not _lessons.has(_current)
	_ok_button.text = tr("TIP_OK")
	_box.reset_size()


func _layout() -> void:
	if not is_showing():
		return
	var view: Vector2 = _root.get_viewport_rect().size
	_box.position = ((view - _box.size) / 2.0).round()
	_frame.visible = _target != null and _target.is_visible_in_tree()
	if _frame.visible:
		var rect: Rect2 = _target.get_global_rect().grow(FRAME_MARGIN)
		_frame.position = rect.position.round()
		_frame.size = rect.size.round()


func _build_ui() -> void:
	_root = Control.new()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = DIM_COLOR
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_frame = ReferenceRect.new()
	_frame.editor_only = false
	_frame.border_color = FRAME_COLOR
	_frame.border_width = 1.0
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_frame)
	_box = PanelContainer.new()
	_root.add_child(_box)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 6)
	_box.add_child(layout)
	_label = Label.new()
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.custom_minimum_size = Vector2(BOX_WIDTH, 0.0)
	layout.add_child(_label)
	var buttons := HBoxContainer.new()
	layout.add_child(buttons)
	_dont_show = CheckBox.new()
	_dont_show.focus_mode = Control.FOCUS_NONE
	_dont_show.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buttons.add_child(_dont_show)
	_ok_button = Button.new()
	_ok_button.focus_mode = Control.FOCUS_NONE
	_ok_button.custom_minimum_size = Vector2(80.0, 20.0)
	_ok_button.pressed.connect(_close)
	buttons.add_child(_ok_button)


func _load() -> void:
	var config := ConfigFile.new()
	if config.load(TIPS_PATH) != OK:
		return
	var saved: Variant = config.get_value("tips", "hidden", [])
	if not (saved is Array):
		return
	for raw_id: Variant in saved:
		if raw_id is String or raw_id is StringName:
			var id := StringName(raw_id)
			if _texts.has(id):
				_hidden[id] = true


func _save() -> void:
	var ids: Array[String] = []
	for id: StringName in _hidden:
		ids.append(str(id))
	var config := ConfigFile.new()
	config.set_value("meta", "version", FILE_VERSION)
	config.set_value("tips", "hidden", ids)
	var error: Error = config.save(TIPS_PATH)
	if error != OK:
		push_error("Tips: no se pudo guardar %s (error %d)" % [TIPS_PATH, error])
