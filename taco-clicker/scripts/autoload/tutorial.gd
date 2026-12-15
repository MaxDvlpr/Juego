extends CanvasLayer
## Tutorial: una tabla de pasos (STEPS) que guía al jugador resaltando una zona a la vez.
## No conoce la escena: main.gd le entrega las zonas (targets), lo que aparece de a poco
## (reveals) y la tienda. Mientras corre, oscurece todo salvo la zona del paso y bloquea los
## clics fuera de ella. No guarda nada: al terminar (o al omitirlo) avisa con `finished` y
## main.gd crea la partida. Se oculta solo si el juego sale de PLAYING (pausa, menús).

signal finished(skipped: bool)

## Cuándo se pasa al paso siguiente.
enum Until { NEXT, CLICKS, CAN_AFFORD_FIRST, SHOP_OPEN, PRODUCTION_TAB, HIRED, UPGRADES_TAB, WINDOW_MOVED, SHOP_CLOSED }

## Zonas que main.gd debe entregar.
const TARGET_IDS: Array[StringName] = [&"taco", &"counter", &"shop_button", &"shop_tabs",
		&"first_employee", &"tps", &"shop_title_bar", &"shop_close", &"day_bar", &"sign"]
## Lo que se oculta al empezar y aparece con los pasos (y todo al terminar).
const REVEAL_IDS: Array[StringName] = [&"shop_button", &"tps", &"day_bar", &"sign", &"bonus_panel",
		&"stats_button"]
## Pestañas de la tienda: mejoras y empleados.
const UPGRADES_TAB_INDEX: int = 0
const PRODUCTION_TAB_INDEX: int = 1
const MIN_DRAG_PIXELS: float = 8.0
const SHADE_COLOR: Color = Color(0.0, 0.0, 0.0, 0.6)
const FRAME_COLOR: Color = Color(1.0, 0.8, 0.35)
const HOLE_MARGIN: float = 2.0
const BOX_WIDTH: float = 300.0
const BOX_MARGIN: float = 8.0

## "target" vacío = sin zona (todo oscuro). "fallback": zonas de respaldo, en orden, si la
## principal no se ve (por ejemplo, si el jugador cerró la tienda). "reveal": lo que aparece
## en ese paso. "button": texto del botón (por defecto, Siguiente).
const STEPS: Array[Dictionary] = [
	{"text": "TUT_CLICK", "target": &"taco", "until": Until.CLICKS, "amount": 5},
	{"text": "TUT_COUNTER", "target": &"counter", "until": Until.NEXT},
	{"text": "TUT_SAVE_UP", "target": &"taco", "until": Until.CAN_AFFORD_FIRST},
	{"text": "TUT_OPEN_SHOP", "target": &"shop_button", "reveal": [&"shop_button"], "until": Until.SHOP_OPEN},
	{"text": "TUT_PRODUCTION_TAB", "target": &"shop_tabs", "fallback": [&"shop_button"],
		"until": Until.PRODUCTION_TAB},
	{"text": "TUT_HIRE", "target": &"first_employee", "fallback": [&"shop_tabs", &"shop_button"],
		"until": Until.HIRED},
	{"text": "TUT_TPS", "target": &"tps", "reveal": [&"tps"], "until": Until.NEXT},
	{"text": "TUT_UPGRADES_TAB", "target": &"shop_tabs", "fallback": [&"shop_button"],
		"until": Until.UPGRADES_TAB},
	{"text": "TUT_DRAG", "target": &"shop_title_bar", "fallback": [&"shop_button"], "until": Until.WINDOW_MOVED},
	{"text": "TUT_CLOSE", "target": &"shop_close", "until": Until.SHOP_CLOSED},
	{"text": "TUT_DAY_BAR", "target": &"day_bar", "reveal": [&"day_bar"], "until": Until.NEXT},
	{"text": "TUT_SIGN", "target": &"sign", "reveal": [&"sign", &"bonus_panel"], "until": Until.NEXT},
	{"text": "TUT_READY", "target": &"", "until": Until.NEXT, "button": "TUTORIAL_START"},
]

var _active: bool = false
var _step: int = -1
var _step_clicks: int = 0
var _step_start_position: Vector2 = Vector2.ZERO
## El cuadro de texto se coloca arriba o abajo una vez por zona (no cada fotograma), para
## que no salte cuando la zona se mueve un poco (por ejemplo, el "pop" del taco).
var _box_on_top: bool = false
var _side_target: Control = null
var _side_dirty: bool = true
var _targets: Dictionary = {}
var _reveals: Dictionary = {}
var _shop: Control
var _shop_tabs: TabContainer

var _root: Control
var _shades: Array[ColorRect] = []
var _frame: ReferenceRect
var _box: PanelContainer
var _text: Label
var _skip_button: Button
var _next_button: Button


func _ready() -> void:
	layer = 50
	_build_ui()
	_root.hide()
	set_process(false)
	Wallet.clicked.connect(_on_clicked)
	GameFlow.state_changed.connect(_on_flow_state_changed)


func _process(_delta: float) -> void:
	if _is_step_done():
		_advance()
	else:
		_layout()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and _active:
		_apply_texts()


# --- Uso desde main.gd ---

func is_active() -> bool:
	return _active


## Empieza el tutorial desde el primer paso. Oculta todo lo que irá apareciendo.
func start(targets: Dictionary, reveals: Dictionary, shop: Control, shop_tabs: TabContainer) -> void:
	_targets = targets
	_reveals = reveals
	_shop = shop
	_shop_tabs = shop_tabs
	for id: StringName in TARGET_IDS:
		if not (_targets.get(id) is Control):
			push_error("Tutorial: main.gd no entregó la zona '%s'" % id)
	for id: StringName in REVEAL_IDS:
		var control: Control = _reveals.get(id)
		if control != null:
			control.hide()
	_active = true
	_go_to(0)
	_sync_visibility()


## El jugador pulsó Omitir: se muestra todo y se avisa como terminado.
func skip() -> void:
	_finish(true)


## Se interrumpe sin avisar (por ejemplo, al salir al inicio a mitad del tutorial).
func cancel() -> void:
	if _active:
		_stop()


## Errores de la tabla (para las autopruebas).
func validate_steps() -> Array[String]:
	var errors: Array[String] = []
	for i: int in STEPS.size():
		var step: Dictionary = STEPS[i]
		var zones: Array = [step.get("target", &"")]
		zones.append_array(step.get("fallback", []))
		for zone: StringName in zones:
			if zone != &"" and zone not in TARGET_IDS:
				errors.append("paso %d: zona desconocida '%s'" % [i + 1, zone])
		for id: StringName in step.get("reveal", []):
			if id not in REVEAL_IDS:
				errors.append("paso %d: '%s' no está en REVEAL_IDS" % [i + 1, id])
		if tr(step["text"]) == step["text"]:
			errors.append("paso %d: falta la traducción %s" % [i + 1, step["text"]])
		if step["until"] == Until.CLICKS and int(step.get("amount", 0)) <= 0:
			errors.append("paso %d: CLICKS necesita 'amount'" % (i + 1))
	return errors


# --- Pasos ---

func _go_to(index: int) -> void:
	_step = index
	_step_clicks = 0
	_side_dirty = true
	_step_start_position = _shop.position
	for id: StringName in STEPS[_step].get("reveal", []):
		_reveal(id)
	_apply_texts()
	_layout()


func _advance() -> void:
	if _step + 1 >= STEPS.size():
		_finish(false)
	else:
		_go_to(_step + 1)


func _is_step_done() -> bool:
	var step: Dictionary = STEPS[_step]
	match step["until"]:
		Until.CLICKS:
			return _step_clicks >= int(step["amount"])
		Until.CAN_AFFORD_FIRST:
			return Wallet.can_afford(_first_employee().cost_for_next_level(0))
		Until.SHOP_OPEN:
			return _shop.visible
		Until.PRODUCTION_TAB:
			return _shop.visible and _shop_tabs.current_tab == PRODUCTION_TAB_INDEX
		Until.HIRED:
			return Employees.get_level(_first_employee().id) >= 1
		Until.UPGRADES_TAB:
			return _shop.visible and _shop_tabs.current_tab == UPGRADES_TAB_INDEX
		Until.WINDOW_MOVED:
			return _shop.visible and _shop.position.distance_to(_step_start_position) >= MIN_DRAG_PIXELS
		Until.SHOP_CLOSED:
			return not _shop.visible
	return false  # NEXT: avanza con el botón


func _finish(skipped: bool) -> void:
	_stop()
	finished.emit(skipped)


func _stop() -> void:
	_active = false
	_step = -1
	for id: StringName in REVEAL_IDS:
		_reveal(id)
	_targets = {}
	_reveals = {}
	_sync_visibility()


func _reveal(id: StringName) -> void:
	var control: Control = _reveals.get(id)
	if control != null:
		control.show()


func _first_employee() -> EmployeeData:
	return Employees.get_all()[0]


func _on_clicked() -> void:
	if _active:
		_step_clicks += 1


func _on_flow_state_changed(_new_state: GameFlow.State) -> void:
	_sync_visibility()


## Solo se ve y trabaja mientras corre y el juego está en PLAYING.
func _sync_visibility() -> void:
	var shown: bool = _active and GameFlow.is_playing()
	_root.visible = shown
	set_process(shown)


# --- Dibujo ---

func _build_ui() -> void:
	_root = Control.new()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for i: int in 4:
		var shade := ColorRect.new()
		shade.color = SHADE_COLOR
		shade.mouse_filter = Control.MOUSE_FILTER_STOP
		_root.add_child(shade)
		_shades.append(shade)
	_frame = ReferenceRect.new()
	_frame.editor_only = false
	_frame.border_color = FRAME_COLOR
	_frame.border_width = 1.0
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_frame)
	_box = PanelContainer.new()
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.custom_minimum_size = Vector2(BOX_WIDTH, 0.0)
	_root.add_child(_box)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 6)
	_box.add_child(layout)
	_text = Label.new()
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size = Vector2(BOX_WIDTH - 16.0, 0.0)
	layout.add_child(_text)
	var buttons := HBoxContainer.new()
	layout.add_child(buttons)
	_skip_button = _make_button(buttons)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	buttons.add_child(spacer)
	_next_button = _make_button(buttons)
	_skip_button.pressed.connect(skip)
	_next_button.pressed.connect(_advance)


func _make_button(parent: Node) -> Button:
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(80.0, 20.0)
	parent.add_child(button)
	return button


func _apply_texts() -> void:
	var step: Dictionary = STEPS[_step]
	var first: EmployeeData = _first_employee()
	_text.text = tr(step["text"]).format({
		"cost": NumberFormat.short(first.cost_for_next_level(0)),
		"name": tr(first.name_key),
	})
	_skip_button.text = tr("TUTORIAL_SKIP")
	_next_button.text = tr(step.get("button", "TUTORIAL_NEXT"))
	_skip_button.visible = _step < STEPS.size() - 1
	_next_button.visible = step["until"] == Until.NEXT
	_box.reset_size()


## La zona del paso, o la primera de respaldo que se vea. null = sin zona.
func _current_target() -> Control:
	var step: Dictionary = STEPS[_step]
	var zones: Array = [step.get("target", &"")]
	zones.append_array(step.get("fallback", []))
	for zone: StringName in zones:
		var control: Control = _targets.get(zone)
		if control != null and control.is_visible_in_tree():
			return control
	return null


## Coloca la sombra alrededor del hueco, el marco y el cuadro de texto (en la mitad
## contraria a la zona, para no taparla).
func _layout() -> void:
	var view: Vector2 = _root.get_viewport_rect().size
	var target: Control = _current_target()
	var hole := Rect2()
	if target != null:
		var rect: Rect2 = target.get_global_rect().grow(HOLE_MARGIN)
		hole = Rect2(rect.position.round(), rect.size.round()).intersection(Rect2(Vector2.ZERO, view))
	_shades[0].position = Vector2.ZERO
	_shades[0].size = Vector2(view.x, hole.position.y)
	_shades[1].position = Vector2(0.0, hole.end.y)
	_shades[1].size = Vector2(view.x, view.y - hole.end.y)
	_shades[2].position = Vector2(0.0, hole.position.y)
	_shades[2].size = Vector2(hole.position.x, hole.size.y)
	_shades[3].position = Vector2(hole.end.x, hole.position.y)
	_shades[3].size = Vector2(view.x - hole.end.x, hole.size.y)
	_frame.visible = target != null
	_frame.position = hole.position
	_frame.size = hole.size
	if _side_dirty or target != _side_target:
		_side_dirty = false
		_side_target = target
		_box_on_top = target != null and hole.get_center().y >= view.y / 2.0
	var box_y: float = roundf((view.y - _box.size.y) / 2.0)
	if target != null:
		box_y = BOX_MARGIN if _box_on_top else view.y - _box.size.y - BOX_MARGIN
	_box.position = Vector2(roundf((view.x - _box.size.x) / 2.0), box_y)
