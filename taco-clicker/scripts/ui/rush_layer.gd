class_name RushLayer
extends CanvasLayer
## Lo que se ve durante el Rush: un tinte cálido que late, el cartel "¡RUSH!" con el
## multiplicador, el contador (en verde si pasa del total) y el tiempo restante, y los mini
## tacos que hay que atrapar. Va en una capa por encima de las ventanas para que la tienda
## nunca los tape. Solo escucha a Rush; no cuenta nada.
## Los tacos quemados se ven oscuros: tocarlos sacude el cartel y muestra lo que quitaron.
##
## Con jornada excelente llega el premio: un recuento (una barra que se llena desde los dos
## lados hacia el centro mientras el contador sube) con "¡Jornada excelente!" saltando y
## balanceándose. Si al terminar el recuento se atraparon todos, salta "¡¡Jornada perfecta!!"
## con colores y el multiplicador doble. El cartel se desvanece justo cuando acaba el premio
## (cuando el multiplicador deja de aplicar).
## Con efectos visuales reducidos no hay tinte, saltos, balanceo ni colores (el recuento sí).

## Arte del mini taco (opcional). Sin textura se dibuja un cuadro dorado.
@export var mini_taco_texture: Texture2D
## Arte del taco quemado (opcional). Sin textura se dibuja un cuadro oscuro con borde rojo.
@export var burnt_taco_texture: Texture2D

const TACO_SIZE := Vector2(16.0, 16.0)
## Mini tacos que pueden estar en pantalla a la vez (se reutilizan).
const POOL_SIZE: int = 16
const TACO_COLOR := Color(1.0, 0.78, 0.2)
const BURNT_COLOR := Color(0.16, 0.1, 0.08)
const BURNT_BORDER_COLOR := Color(0.85, 0.2, 0.12)
const LOSS_COLOR := Color(1.0, 0.4, 0.35)
const TINT_COLOR := Color(1.0, 0.45, 0.1)
const TINT_LOW: float = 0.06
const TINT_HIGH: float = 0.16
const TITLE_COLOR := Color(1.0, 0.85, 0.3)
const OVER_COLOR := Color(0.55, 0.9, 0.5)
const BAR_BACK_COLOR := Color(0.0, 0.0, 0.0, 0.5)
const BANNER_POSITION := Vector2(200.0, 52.0)
const TIMER_WIDTH: float = 120.0
const RECOUNT_WIDTH: float = 160.0
const RECOUNT_HEIGHT: float = 5.0
## Segundos que se ve el resultado al terminar, y cuántos de ellos son el desvanecido.
const RESULT_SECONDS: float = 2.5
const FADE_SECONDS: float = 0.6
## Texto de cada resultado, en el orden de BonusManager.DayResult (los mismos del resumen).
const RESULT_KEYS: Array[String] = ["SUMMARY_RESULT_BAD", "SUMMARY_RESULT_REGULAR", "SUMMARY_RESULT_EXCELLENT"]

var _tacos: Array[Control] = []
## Índice del Rush que muestra cada mini taco (-1 = libre).
var _taco_index: Array[int] = []
var _taco_tweens: Array[Tween] = []
var _taco_pictures: Array[TextureRect] = []
var _taco_borders: Array[ReferenceRect] = []
var _tint_tween: Tween
var _punch_tween: Tween
var _bounce_tween: Tween
var _wobble_tween: Tween
var _rainbow_tween: Tween
var _recount_tween: Tween
var _result_tween: Tween
var _loss_tween: Tween
var _shake_tween: Tween

var _root: Control
var _tint: ColorRect
var _banner: VBoxContainer
var _title_label: Label
var _multiplier_label: Label
var _caught_label: Label
var _total_label: Label
var _timer_back: ColorRect
var _timer_fill: ColorRect
var _recount_back: ColorRect
var _recount_left: ColorRect
var _recount_right: ColorRect
var _loss_label: Label


func _ready() -> void:
	layer = 5
	_build_ui()
	_root.hide()
	set_process(false)
	Rush.started.connect(_on_started)
	Rush.taco_spawned.connect(_on_taco_spawned)
	Rush.taco_caught.connect(_on_taco_caught)
	Rush.burnt_touched.connect(_on_burnt_touched)
	Rush.bonus_time_started.connect(_on_bonus_time_started)
	Rush.perfect_started.connect(_on_perfect_started)
	Rush.finished.connect(_on_finished)
	GameFlow.state_changed.connect(_on_flow_state_changed)
	SaveManager.game_loaded.connect(_hide_all)


func _process(_delta: float) -> void:
	_timer_fill.size.x = roundf(TIMER_WIDTH * Rush.get_time_left_ratio())


func _notification(what: int) -> void:
	if what != NOTIFICATION_TRANSLATION_CHANGED or not is_node_ready() or not Rush.is_running():
		return
	if Rush.is_perfect():
		_title_label.text = tr("RUSH_PERFECT")
	elif Rush.is_bonus_time():
		_title_label.text = tr("RUSH_EXCELLENT")
	else:
		_title_label.text = tr("RUSH_TITLE")


# --- Señales del Rush ---

func _on_started(total: int) -> void:
	_kill(_result_tween)
	_stop_celebration()
	_banner.modulate.a = 1.0
	_title_label.text = tr("RUSH_TITLE")
	_multiplier_label.text = _format_multiplier(Rush.get_multiplier())
	_multiplier_label.show()
	_show_count(0, total)
	_timer_back.show()
	_recount_back.hide()
	_root.show()
	_sync_visibility()
	set_process(true)
	_start_tint()


func _on_taco_spawned(index: int, at: Vector2, lifetime: float, burnt: bool) -> void:
	var slot: int = _free_slot()
	var taco: Control = _tacos[slot]
	_kill(_taco_tweens[slot])
	_taco_index[slot] = index
	_dress_taco(slot, burnt)
	taco.position = (at - TACO_SIZE / 2.0).round()
	taco.scale = Vector2(0.2, 0.2)
	taco.modulate.a = 1.0
	taco.show()
	var tween: Tween = create_tween()
	tween.tween_property(taco, "scale", Vector2.ONE, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_interval(maxf(lifetime - 0.45, 0.0))
	tween.tween_property(taco, "modulate:a", 0.0, 0.3)
	tween.tween_callback(_free_taco.bind(slot))
	_taco_tweens[slot] = tween


func _on_taco_caught(_index: int, caught: int, multiplier: float) -> void:
	_multiplier_label.text = _format_multiplier(multiplier)
	_show_count(caught, Rush.total)
	_punch(_multiplier_label, 1.5)


## Taco quemado: muestra lo que quitó junto a él y sacude el cartel.
func _on_burnt_touched(index: int, lost: int, caught: int, multiplier: float) -> void:
	_multiplier_label.text = _format_multiplier(multiplier)
	_show_count(caught, Rush.total)
	var slot: int = _taco_index.find(index)
	if slot >= 0:
		_loss_label.position = (_tacos[slot].position + Vector2(-4.0, -14.0)).round()
	_loss_label.text = "-%d" % lost
	_loss_label.modulate.a = 1.0
	_loss_label.show()
	_kill(_loss_tween)
	_loss_tween = create_tween()
	_loss_tween.tween_interval(0.4)
	_loss_tween.tween_property(_loss_label, "modulate:a", 0.0, 0.4)
	_loss_tween.tween_callback(_loss_label.hide)
	if _effects_full():
		_kill(_shake_tween)
		_shake_tween = create_tween()
		for offset: float in [-4.0, 4.0, -3.0, 3.0, 0.0]:
			_shake_tween.tween_property(_banner, "position:x", BANNER_POSITION.x + offset, 0.04)


## Premio por jornada excelente: se van los mini tacos, el cartel salta y empieza el recuento.
func _on_bonus_time_started(seconds: float) -> void:
	for slot: int in _tacos.size():
		_free_taco(slot)
	set_process(false)
	_timer_back.hide()
	_title_label.text = tr("RUSH_EXCELLENT")
	_start_celebration(1.25, 0.18, 0.06)
	_start_recount(seconds / 2.0)
	# El cartel termina de desvanecerse justo cuando acaba el premio.
	_kill(_result_tween)
	_result_tween = create_tween()
	_result_tween.tween_interval(maxf(seconds - FADE_SECONDS, 0.0))
	_result_tween.tween_property(_banner, "modulate:a", 0.0, FADE_SECONDS)


## Jornada perfecta: la barra se completa, destella y el cartel se pone eufórico.
func _on_perfect_started(multiplier: float) -> void:
	_title_label.text = tr("RUSH_PERFECT")
	_multiplier_label.text = _format_multiplier(multiplier)
	_punch(_multiplier_label, 2.0)
	_start_celebration(1.45, 0.12, 0.12)
	if _effects_full():
		_start_rainbow()
		var flash: Tween = create_tween()
		_recount_back.modulate = Color(3.0, 3.0, 3.0)
		flash.tween_property(_recount_back, "modulate", Color.WHITE, 0.4)


func _on_finished(caught: int, total: int) -> void:
	set_process(false)
	_stop_tint()
	for slot: int in _tacos.size():
		_free_taco(slot)
	_multiplier_label.hide()
	_timer_back.hide()
	var result: int = BonusManager.result_for_ratio(Rush.get_ratio())
	if result == BonusManager.DayResult.EXCELLENT and total > 0:
		# Con premio, el cartel ya se desvaneció al acabarlo: no queda nada en pantalla.
		_hide_all()
		return
	_stop_celebration()
	_title_label.text = tr(RESULT_KEYS[result]) if total > 0 else tr("RUSH_TITLE")
	_show_count(caught, total)
	# Sin premio: el resultado se ve un momento y se desvanece.
	_kill(_result_tween)
	_result_tween = create_tween()
	_result_tween.tween_interval(RESULT_SECONDS - FADE_SECONDS)
	_result_tween.tween_property(_banner, "modulate:a", 0.0, FADE_SECONDS)
	_result_tween.tween_callback(_hide_all)


# --- Recuento ---

## La barra se llena desde los dos lados hacia el centro mientras el contador sube hasta
## los mini tacos atrapados. Si se atraparon todos, las dos mitades se juntan.
func _start_recount(seconds: float) -> void:
	_recount_back.show()
	_set_recount(0.0)
	_kill(_recount_tween)
	_recount_tween = create_tween()
	_recount_tween.tween_method(_set_recount, 0.0, float(Rush.caught), seconds) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _set_recount(counted: float) -> void:
	var shown: int = roundi(counted)
	_show_count(shown, Rush.total)
	var progress: float = clampf(counted / Rush.total, 0.0, 1.0) if Rush.total > 0 else 0.0
	var half: float = roundf(RECOUNT_WIDTH / 2.0 * progress)
	_recount_left.size.x = half
	_recount_right.size.x = half
	_recount_right.position.x = RECOUNT_WIDTH - half


# --- Mini tacos ---

func _on_taco_input(event: InputEvent, slot: int) -> void:
	if not event.is_action_pressed(&"click") or _taco_index[slot] < 0:
		return
	if not Rush.catch_taco(_taco_index[slot]):
		return
	_taco_index[slot] = -1
	var taco: Control = _tacos[slot]
	_kill(_taco_tweens[slot])
	var tween: Tween = create_tween().set_parallel()
	tween.tween_property(taco, "scale", Vector2(1.8, 1.8), 0.15)
	tween.tween_property(taco, "modulate:a", 0.0, 0.15)
	tween.chain().tween_callback(_free_taco.bind(slot))
	_taco_tweens[slot] = tween


## Aspecto del mini taco: normal o quemado, con textura si existe.
func _dress_taco(slot: int, burnt: bool) -> void:
	var texture: Texture2D = burnt_taco_texture if burnt else mini_taco_texture
	_taco_pictures[slot].texture = texture
	_taco_borders[slot].visible = burnt and texture == null
	var color: Color = BURNT_COLOR if burnt else TACO_COLOR
	(_tacos[slot] as ColorRect).color = Color.TRANSPARENT if texture != null else color


func _free_slot() -> int:
	for slot: int in _tacos.size():
		if not _tacos[slot].visible:
			return slot
	# Todos ocupados: se reutiliza el primero (no debería pasar con POOL_SIZE).
	return 0


func _free_taco(slot: int) -> void:
	_taco_index[slot] = -1
	_tacos[slot].hide()


# --- Efectos ---

func _start_tint() -> void:
	_stop_tint()
	if not _effects_full():
		return
	_tint.show()
	_tint.color.a = TINT_LOW
	_tint_tween = create_tween().set_loops()
	_tint_tween.tween_property(_tint, "color:a", TINT_HIGH, 0.4).set_trans(Tween.TRANS_SINE)
	_tint_tween.tween_property(_tint, "color:a", TINT_LOW, 0.4).set_trans(Tween.TRANS_SINE)


func _stop_tint() -> void:
	_kill(_tint_tween)
	_tint_tween = null
	_tint.hide()


## Salto y balanceo del cartel. Más grande, más rápido y más inclinado = más eufórico.
func _start_celebration(size: float, beat: float, tilt: float) -> void:
	if not _effects_full():
		return
	_kill(_bounce_tween)
	_kill(_wobble_tween)
	_bounce_tween = create_tween().set_loops()
	_bounce_tween.tween_property(_title_label, "scale", Vector2(size, size), beat) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_bounce_tween.tween_property(_title_label, "scale", Vector2.ONE, beat) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_wobble_tween = create_tween().set_loops()
	_wobble_tween.tween_property(_title_label, "rotation", tilt, beat * 2.0).set_trans(Tween.TRANS_SINE)
	_wobble_tween.tween_property(_title_label, "rotation", -tilt, beat * 2.0).set_trans(Tween.TRANS_SINE)


func _start_rainbow() -> void:
	_kill(_rainbow_tween)
	_rainbow_tween = create_tween().set_loops()
	_rainbow_tween.tween_method(_set_title_hue, 0.0, 1.0, 0.8)


func _set_title_hue(hue: float) -> void:
	_title_label.add_theme_color_override(&"font_color", Color.from_hsv(hue, 0.55, 1.0))


func _stop_celebration() -> void:
	_kill(_bounce_tween)
	_kill(_wobble_tween)
	_kill(_rainbow_tween)
	_kill(_recount_tween)
	_title_label.scale = Vector2.ONE
	_title_label.rotation = 0.0
	_title_label.add_theme_color_override(&"font_color", TITLE_COLOR)


func _punch(label: Label, size: float) -> void:
	if not _effects_full():
		return
	_kill(_punch_tween)
	label.scale = Vector2(size, size)
	_punch_tween = create_tween()
	_punch_tween.tween_property(label, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _effects_full() -> bool:
	return Settings.get_value(Settings.EFFECTS) == Settings.EffectsLevel.FULL


func _kill(tween: Tween) -> void:
	if tween:
		tween.kill()


func _hide_all() -> void:
	_kill(_result_tween)
	set_process(false)
	_stop_tint()
	_stop_celebration()
	for slot: int in _tacos.size():
		_free_taco(slot)
	_kill(_loss_tween)
	_loss_label.hide()
	_banner.modulate.a = 1.0
	_root.hide()


## Fuera de PLAYING (pausa, menús, consejos) la capa no se ve: va por encima de todo.
func _on_flow_state_changed(_new_state: GameFlow.State) -> void:
	_sync_visibility()


func _sync_visibility() -> void:
	visible = GameFlow.is_playing()


## "35/30": el número de la izquierda se pone verde si pasa del total (mini tacos de regalo).
func _show_count(caught: int, total: int) -> void:
	_caught_label.text = str(caught)
	_caught_label.add_theme_color_override(&"font_color", OVER_COLOR if caught > total else Color.WHITE)
	_total_label.text = "/%d" % total


func _format_multiplier(value: float) -> String:
	return "×" + NumberFormat.plain(value, 2)


# --- Construcción ---

func _build_ui() -> void:
	_root = Control.new()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_tint = ColorRect.new()
	_tint.color = Color(TINT_COLOR, TINT_LOW)
	_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_tint)
	_tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_banner = VBoxContainer.new()
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.alignment = BoxContainer.ALIGNMENT_CENTER
	_banner.add_theme_constant_override(&"separation", 1)
	_root.add_child(_banner)
	_banner.position = BANNER_POSITION
	_banner.custom_minimum_size = Vector2(240.0, 0.0)
	_title_label = _make_label(true, TITLE_COLOR, _banner)
	_multiplier_label = _make_label(true, Color.WHITE, _banner)
	var count_row := HBoxContainer.new()
	count_row.alignment = BoxContainer.ALIGNMENT_CENTER
	count_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	count_row.add_theme_constant_override(&"separation", 0)
	_banner.add_child(count_row)
	_caught_label = _make_label(false, Color.WHITE, count_row)
	_total_label = _make_label(false, Color.WHITE, count_row)

	_timer_back = _make_bar(TIMER_WIDTH, 3.0)
	_timer_fill = _make_fill(_timer_back, 3.0)
	_timer_fill.size.x = TIMER_WIDTH
	_recount_back = _make_bar(RECOUNT_WIDTH, RECOUNT_HEIGHT)
	_recount_left = _make_fill(_recount_back, RECOUNT_HEIGHT)
	_recount_right = _make_fill(_recount_back, RECOUNT_HEIGHT)
	_recount_back.hide()

	for slot: int in POOL_SIZE:
		_add_taco(slot)
	_loss_label = _make_label(true, LOSS_COLOR, _root)
	_loss_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_loss_label.hide()


func _make_label(large: bool, color: Color, parent: Control) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.theme_type_variation = &"LargeLabel" if large else &""
	label.add_theme_color_override(&"font_color", color)
	label.add_theme_color_override(&"font_shadow_color", Color(0.0, 0.0, 0.0, 0.8))
	label.add_theme_constant_override(&"shadow_offset_x", 1)
	label.add_theme_constant_override(&"shadow_offset_y", 1)
	parent.add_child(label)
	# Para que saltos y balanceos salgan desde el centro del texto.
	label.resized.connect(func() -> void: label.pivot_offset = label.size / 2.0)
	return label


func _make_bar(width: float, height: float) -> ColorRect:
	var back := ColorRect.new()
	back.color = BAR_BACK_COLOR
	back.custom_minimum_size = Vector2(width, height)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.add_child(back)
	return back


func _make_fill(back: ColorRect, height: float) -> ColorRect:
	var fill := ColorRect.new()
	fill.color = TITLE_COLOR
	fill.size = Vector2(0.0, height)
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.add_child(fill)
	return fill


func _add_taco(slot: int) -> void:
	var taco := ColorRect.new()
	taco.size = TACO_SIZE
	taco.pivot_offset = TACO_SIZE / 2.0
	taco.mouse_filter = Control.MOUSE_FILTER_STOP
	var picture := TextureRect.new()
	picture.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	taco.add_child(picture)
	picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var border := ReferenceRect.new()
	border.editor_only = false
	border.border_color = BURNT_BORDER_COLOR
	border.border_width = 1.0
	border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	taco.add_child(border)
	border.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	taco.gui_input.connect(_on_taco_input.bind(slot))
	taco.hide()
	_root.add_child(taco)
	_tacos.append(taco)
	_taco_pictures.append(picture)
	_taco_borders.append(border)
	_taco_index.append(-1)
	_taco_tweens.append(null)