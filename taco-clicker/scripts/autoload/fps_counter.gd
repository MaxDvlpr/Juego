extends CanvasLayer
## Contador de FPS en una esquina, sobre todas las pantallas. Se muestra solo si el ajuste
## "Mostrar FPS" está activo, y mientras está oculto no trabaja. Godot no trae un contador para
## el juego exportado: esto usa Engine.get_frames_per_second().
## Para cambiarlo de esquina, cambia CORNER_PRESET.

const CORNER_PRESET: Control.LayoutPreset = Control.PRESET_BOTTOM_LEFT
const MARGIN: int = 4
const REFRESH_SECONDS: float = 0.5

var _label: Label
var _since_refresh: float = 0.0


func _ready() -> void:
	layer = 100
	# Se actualiza también con el juego en pausa o en los menús.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_label = Label.new()
	_label.text = "000 FPS"
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.modulate = Color(1.0, 1.0, 1.0, 0.75)
	add_child(_label)
	_label.set_anchors_and_offsets_preset(CORNER_PRESET, Control.PRESET_MODE_MINSIZE, MARGIN)
	Settings.changed.connect(_on_setting_changed)
	_sync_visibility()


func _process(delta: float) -> void:
	_since_refresh += delta
	if _since_refresh >= REFRESH_SECONDS:
		_since_refresh = 0.0
		_refresh_text()


func _on_setting_changed(key: StringName) -> void:
	if key == Settings.SHOW_FPS:
		_sync_visibility()


func _sync_visibility() -> void:
	var enabled: bool = Settings.get_value(Settings.SHOW_FPS)
	_label.visible = enabled
	set_process(enabled)
	if enabled:
		_refresh_text()


func _refresh_text() -> void:
	_label.text = "%d FPS" % Engine.get_frames_per_second()
