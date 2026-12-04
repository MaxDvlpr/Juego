extends Node
## Ajustes del jugador: idioma, sonido, pantalla, rendimiento, partículas y efectos, y
## autoguardado. Son del equipo, no de la partida: viven en su propio archivo (settings.cfg)
## y no cambian al cargar otro hueco.
## Todo sale de la tabla SCHEMA: valores por defecto, validación y, más adelante, las filas
## de la ventana de Ajustes. Añadir un ajuste = una entrada en SCHEMA + su rama en _apply().

signal changed(key: StringName)

enum Kind { CHOICE, SLIDER, TOGGLE }
enum WindowMode { WINDOWED, BORDERLESS, FULLSCREEN }
enum ParticleLevel { NONE, REDUCED, ALL }
enum EffectsLevel { REDUCED, FULL }

const SETTINGS_PATH: String = "user://settings.cfg"
## Versión del archivo, por si algún día hay que migrar ajustes.
const FILE_VERSION: int = 1
const SECTION: String = "settings"

# Claves de los ajustes.
const LANGUAGE: StringName = &"language"
const AUTOSAVE_MINUTES: StringName = &"autosave_minutes"
const MASTER_VOLUME: StringName = &"master_volume"
const MUSIC_VOLUME: StringName = &"music_volume"
const SFX_VOLUME: StringName = &"sfx_volume"
const WINDOW_MODE: StringName = &"window_mode"
const WINDOW_SCALE: StringName = &"window_scale"
const VSYNC: StringName = &"vsync"
const FPS_LIMIT: StringName = &"fps_limit"
const LOW_FPS_IN_BACKGROUND: StringName = &"low_fps_in_background"
const KEEP_SCREEN_ON: StringName = &"keep_screen_on"
const SHOW_FPS: StringName = &"show_fps"
const PARTICLES: StringName = &"particles"
const EFFECTS: StringName = &"effects"

# Pestañas de la ventana de Ajustes.
const TAB_GENERAL: StringName = &"general"
const TAB_SOUND: StringName = &"sound"
const TAB_DISPLAY: StringName = &"display"

# Canales de audio (Audio > Bus Layout). Los futuros reproductores solo eligen uno.
const BUS_MASTER: StringName = &"Master"
const BUS_MUSIC: StringName = &"Music"
const BUS_SFX: StringName = &"SFX"

## Curva del volumen: el deslizador (0 a 1) se eleva a este exponente. Con 2.0 se multiplica
## por sí mismo (80 % = 0.8 x 0.8 = 0.64), así los valores bajos apenas cambian y los altos
## se notan más, como percibe el oído.
const VOLUME_CURVE_EXPONENT: float = 2.0
## Tamaños de ventana ofrecidos: múltiplos enteros de la resolución base, hasta este.
const MAX_WINDOW_SCALE: int = 6
## FPS con la ventana sin foco, si el ajuste LOW_FPS_IN_BACKGROUND está activo.
const BACKGROUND_FPS: int = 15

## Cada opción es {value, text} (texto literal) o {value, key} (clave de traducción).
## CHOICE usa "options" (o "dynamic" si salen de la pantalla), SLIDER usa min, max y step.
## Todos llevan "default", salvo el idioma (por defecto, el del sistema).
const SCHEMA: Array[Dictionary] = [
	{"key": LANGUAGE, "tab": TAB_GENERAL, "kind": Kind.CHOICE, "label": "SETTING_LANGUAGE",
		"options": [{"value": "es", "text": "Español"}, {"value": "en", "text": "English"}]},
	{"key": AUTOSAVE_MINUTES, "tab": TAB_GENERAL, "kind": Kind.CHOICE, "label": "SETTING_AUTOSAVE",
		"default": 1, "options": [
			{"value": 1, "text": "1 min"}, {"value": 2, "text": "2 min"}, {"value": 5, "text": "5 min"},
			{"value": 0, "key": "SETTING_AUTOSAVE_MANUAL"}]},
	{"key": MASTER_VOLUME, "tab": TAB_SOUND, "kind": Kind.SLIDER, "label": "SETTING_MASTER_VOLUME",
		"default": 80, "min": 0, "max": 100, "step": 5},
	{"key": MUSIC_VOLUME, "tab": TAB_SOUND, "kind": Kind.SLIDER, "label": "SETTING_MUSIC_VOLUME",
		"default": 80, "min": 0, "max": 100, "step": 5},
	{"key": SFX_VOLUME, "tab": TAB_SOUND, "kind": Kind.SLIDER, "label": "SETTING_SFX_VOLUME",
		"default": 80, "min": 0, "max": 100, "step": 5},
	{"key": WINDOW_MODE, "tab": TAB_DISPLAY, "kind": Kind.CHOICE, "label": "SETTING_WINDOW_MODE",
		"default": WindowMode.WINDOWED, "options": [
			{"value": WindowMode.WINDOWED, "key": "WINDOW_MODE_WINDOWED"},
			{"value": WindowMode.BORDERLESS, "key": "WINDOW_MODE_BORDERLESS"},
			{"value": WindowMode.FULLSCREEN, "key": "WINDOW_MODE_FULLSCREEN"}]},
	{"key": WINDOW_SCALE, "tab": TAB_DISPLAY, "kind": Kind.CHOICE, "label": "SETTING_WINDOW_SCALE",
		"default": 2, "dynamic": true},
	{"key": VSYNC, "tab": TAB_DISPLAY, "kind": Kind.TOGGLE, "label": "SETTING_VSYNC", "default": true},
	{"key": FPS_LIMIT, "tab": TAB_DISPLAY, "kind": Kind.CHOICE, "label": "SETTING_FPS_LIMIT",
		"default": 60, "options": [
			{"value": 30, "text": "30"}, {"value": 60, "text": "60"}, {"value": 120, "text": "120"},
			{"value": 144, "text": "144"}, {"value": 240, "text": "240"}]},
	{"key": LOW_FPS_IN_BACKGROUND, "tab": TAB_DISPLAY, "kind": Kind.TOGGLE,
		"label": "SETTING_LOW_FPS_BACKGROUND", "default": true},
	{"key": SHOW_FPS, "tab": TAB_DISPLAY, "kind": Kind.TOGGLE, "label": "SETTING_SHOW_FPS", "default": false},
	{"key": KEEP_SCREEN_ON, "tab": TAB_DISPLAY, "kind": Kind.TOGGLE,
		"label": "SETTING_KEEP_SCREEN_ON", "default": true},
	{"key": PARTICLES, "tab": TAB_DISPLAY, "kind": Kind.CHOICE, "label": "SETTING_PARTICLES",
		"default": ParticleLevel.ALL, "options": [
			{"value": ParticleLevel.NONE, "key": "PARTICLES_NONE"},
			{"value": ParticleLevel.REDUCED, "key": "PARTICLES_REDUCED"},
			{"value": ParticleLevel.ALL, "key": "PARTICLES_ALL"}]},
	{"key": EFFECTS, "tab": TAB_DISPLAY, "kind": Kind.CHOICE, "label": "SETTING_EFFECTS",
		"default": EffectsLevel.FULL, "options": [
			{"value": EffectsLevel.REDUCED, "key": "EFFECTS_REDUCED"},
			{"value": EffectsLevel.FULL, "key": "EFFECTS_FULL"}]},
]

var _entries: Dictionary = {}
var _values: Dictionary = {}
var _last_windowed_mode: int = WindowMode.WINDOWED
var _has_focus: bool = true


func _init() -> void:
	for entry: Dictionary in SCHEMA:
		_entries[entry["key"]] = entry


func _ready() -> void:
	# Debe seguir recibiendo F11 y los cambios de foco con el árbol pausado.
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_from(SETTINGS_PATH)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_has_focus = false
		_apply_fps()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_has_focus = true
		_apply_fps()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_fullscreen"):
		# F11: de ventana (con o sin bordes) a pantalla completa, y de vuelta al último modo de ventana.
		if get_value(WINDOW_MODE) == WindowMode.FULLSCREEN:
			set_value(WINDOW_MODE, _last_windowed_mode)
		else:
			set_value(WINDOW_MODE, WindowMode.FULLSCREEN)
		get_viewport().set_input_as_handled()


# --- Uso desde el juego y desde la ventana de Ajustes ---

func get_value(key: StringName) -> Variant:
	return _values.get(key, get_default(key))


## Valida el valor, lo aplica al instante, lo guarda y avisa con `changed`.
func set_value(key: StringName, value: Variant) -> void:
	if not _entries.has(key):
		push_error("Settings: ajuste desconocido '%s'" % key)
		return
	var clean: Variant = sanitize(key, value)
	var is_new: bool = clean != _values.get(key)
	_values[key] = clean
	_apply(key)
	if is_new:
		save_to(SETTINGS_PATH)
		changed.emit(key)


## Pasa al valor siguiente (o al anterior con direction = -1) y da la vuelta al llegar al final.
func cycle_value(key: StringName, direction: int = 1) -> void:
	if not _entries.has(key):
		return
	var entry: Dictionary = _entries[key]
	var current: Variant = get_value(key)
	match entry["kind"]:
		Kind.TOGGLE:
			set_value(key, not current)
		Kind.SLIDER:
			var next: int = int(current) + int(entry["step"]) * direction
			if next > entry["max"]:
				next = entry["min"]
			elif next < entry["min"]:
				next = entry["max"]
			set_value(key, next)
		Kind.CHOICE:
			var options: Array[Dictionary] = get_options(key)
			var index: int = 0
			for i: int in options.size():
				if options[i]["value"] == current:
					index = i
			set_value(key, options[posmod(index + direction, options.size())]["value"])


func get_default(key: StringName) -> Variant:
	if key == LANGUAGE:
		return _system_language()
	return _entries[key]["default"]


## Opciones de un ajuste de tipo CHOICE. El tamaño de ventana solo ofrece lo que cabe en la pantalla.
func get_options(key: StringName) -> Array[Dictionary]:
	var entry: Dictionary = _entries[key]
	if entry.get("dynamic", false):
		return _window_scale_options()
	var options: Array[Dictionary] = []
	for option: Dictionary in entry.get("options", []):
		options.append(option)
	return options


## Devuelve un valor válido para el ajuste: el mismo, uno recortado o el valor por defecto.
func sanitize(key: StringName, value: Variant) -> Variant:
	var entry: Dictionary = _entries[key]
	var fallback: Variant = get_default(key)
	match entry["kind"]:
		Kind.TOGGLE:
			return value if value is bool else fallback
		Kind.SLIDER:
			if not (value is int or value is float) or not is_finite(float(value)):
				return fallback
			return int(clampf(float(value), float(entry["min"]), float(entry["max"])))
		Kind.CHOICE:
			var options: Array[Dictionary] = get_options(key)
			for option: Dictionary in options:
				if option["value"] == value:
					return option["value"]
			# Tamaño de ventana: si no cabe, el mayor que sí cabe.
			if entry.get("dynamic", false) and (value is int or value is float):
				var best: Variant = options[0]["value"]
				for option: Dictionary in options:
					if option["value"] <= value:
						best = option["value"]
				return best
	return fallback


## Volumen (0-100) a amplitud (0-1) con la curva del juego.
func volume_to_amplitude(percent: int) -> float:
	return pow(clampf(percent / 100.0, 0.0, 1.0), VOLUME_CURVE_EXPONENT)


## Lee un archivo de ajustes (o usa los valores por defecto si no existe o está dañado),
## sanea cada valor y lo aplica. true si el archivo existía y se pudo leer.
func load_from(path: String) -> bool:
	var config := ConfigFile.new()
	var loaded: bool = config.load(path) == OK
	for entry: Dictionary in SCHEMA:
		var key: StringName = entry["key"]
		_values[key] = sanitize(key, config.get_value(SECTION, str(key), get_default(key)))
	apply_all()
	for entry: Dictionary in SCHEMA:
		changed.emit(entry["key"])
	return loaded


func save_to(path: String) -> bool:
	var config := ConfigFile.new()
	config.set_value("meta", "version", FILE_VERSION)
	for entry: Dictionary in SCHEMA:
		var key: StringName = entry["key"]
		config.set_value(SECTION, str(key), get_value(key))
	var error: Error = config.save(path)
	if error != OK:
		push_error("Settings: no se pudo guardar %s (error %d)" % [path, error])
		return false
	return true


func reset_to_defaults() -> void:
	for entry: Dictionary in SCHEMA:
		var key: StringName = entry["key"]
		_values[key] = sanitize(key, get_default(key))
	apply_all()
	save_to(SETTINGS_PATH)
	for entry: Dictionary in SCHEMA:
		changed.emit(entry["key"])


func apply_all() -> void:
	for entry: Dictionary in SCHEMA:
		_apply(entry["key"])


# --- Aplicar cada ajuste ---

func _apply(key: StringName) -> void:
	var value: Variant = get_value(key)
	match key:
		LANGUAGE:
			TranslationServer.set_locale(str(value))
		AUTOSAVE_MINUTES:
			SaveManager.autosave_seconds = float(value) * 60.0
		MASTER_VOLUME:
			_apply_volume(BUS_MASTER, int(value))
		MUSIC_VOLUME:
			_apply_volume(BUS_MUSIC, int(value))
		SFX_VOLUME:
			_apply_volume(BUS_SFX, int(value))
		WINDOW_MODE, WINDOW_SCALE:
			_apply_window()
		VSYNC:
			DisplayServer.window_set_vsync_mode(
					DisplayServer.VSYNC_ENABLED if value else DisplayServer.VSYNC_DISABLED)
		FPS_LIMIT, LOW_FPS_IN_BACKGROUND:
			_apply_fps()
		KEEP_SCREEN_ON:
			DisplayServer.screen_set_keep_on(value)
		PARTICLES, EFFECTS, SHOW_FPS:
			pass  # Solo se guardan: las partículas y los efectos los leerán a partir del Hito 6.


func _apply_volume(bus_name: StringName, percent: int) -> void:
	var bus: int = AudioServer.get_bus_index(bus_name)
	if bus == -1:
		push_warning("Settings: no existe el canal de audio '%s' (revisa default_bus_layout.tres)" % bus_name)
		return
	var amplitude: float = volume_to_amplitude(percent)
	AudioServer.set_bus_mute(bus, amplitude <= 0.0)
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(amplitude, 0.0001)))


func _apply_window() -> void:
	var window: Window = get_window()
	var mode: int = get_value(WINDOW_MODE)
	if mode == WindowMode.FULLSCREEN:
		if window.mode != Window.MODE_EXCLUSIVE_FULLSCREEN:
			window.mode = Window.MODE_EXCLUSIVE_FULLSCREEN
		return
	# Ventana, con o sin bordes: las dos conservan el tamaño elegido.
	_last_windowed_mode = mode
	if window.mode != Window.MODE_WINDOWED:
		window.mode = Window.MODE_WINDOWED
		# Al salir de pantalla completa el sistema necesita un fotograma para devolver la ventana.
		await get_tree().process_frame
		if get_value(WINDOW_MODE) == WindowMode.FULLSCREEN:
			return  # mientras tanto se volvió a pedir pantalla completa
	window.borderless = get_value(WINDOW_MODE) == WindowMode.BORDERLESS
	var size: Vector2i = _base_resolution() * int(get_value(WINDOW_SCALE))
	if window.size != size:
		window.size = size
		window.move_to_center()


func _apply_fps() -> void:
	# Nunca 0 (sin límite): este juego dibujaría miles de fotogramas por segundo para nada.
	var limit: int = int(get_value(FPS_LIMIT))
	if not _has_focus and get_value(LOW_FPS_IN_BACKGROUND):
		limit = mini(limit, BACKGROUND_FPS)
	Engine.max_fps = limit


# --- Utilidades ---

func _system_language() -> String:
	return "es" if OS.get_locale_language() == "es" else "en"


func _base_resolution() -> Vector2i:
	return Vector2i(
		int(ProjectSettings.get_setting("display/window/size/viewport_width", 640)),
		int(ProjectSettings.get_setting("display/window/size/viewport_height", 360)))


func _window_scale_options() -> Array[Dictionary]:
	var usable: Vector2i = DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen()).size
	var base: Vector2i = _base_resolution()
	var options: Array[Dictionary] = []
	for scale: int in range(1, MAX_WINDOW_SCALE + 1):
		var size: Vector2i = base * scale
		var fits: bool = size.x <= usable.x and size.y <= usable.y
		# El tamaño más pequeño se ofrece siempre, aunque la pantalla sea diminuta.
		if fits or options.is_empty():
			options.append({"value": scale, "text": "%dx%d" % [size.x, size.y]})
	return options
