extends ColorRect
## El taco que se toca: cada clic suma tacos, hace un pequeño rebote y muestra un
## número flotante (+N) junto al cursor que sube y se desvanece.
## Los números se reutilizan (no se crea un nodo por clic, así un autoclicker no llena
## el árbol) y no aparecen con los efectos visuales reducidos.

const POP_START_SCALE := Vector2(0.9, 0.9)
const POP_DURATION := 0.12

## Cuántos números puede haber a la vez: con más clics se reutiliza el más antiguo.
const MAX_NUMBERS: int = 12
## Cuántos píxeles sube un número y cuánto tarda en desaparecer.
const NUMBER_RISE: float = 20.0
const NUMBER_DURATION: float = 0.7
## Separación respecto al cursor y variación horizontal para que no se apilen.
const NUMBER_OFFSET := Vector2(6.0, -12.0)
const NUMBER_JITTER: float = 6.0
const NUMBER_COLOR := Color(1.0, 0.9, 0.4)
const NUMBER_SHADOW := Color(0.0, 0.0, 0.0, 0.8)

var _tween: Tween
var _numbers: Array[Label] = []
var _number_tweens: Array[Tween] = []
var _next_number: int = 0


func _ready() -> void:
	pivot_offset = size / 2.0
	for _i: int in MAX_NUMBERS:
		var label := Label.new()
		# top_level: el número no hereda el rebote ni la posición del taco.
		label.top_level = true
		label.hide()
		label.add_theme_color_override(&"font_color", NUMBER_COLOR)
		label.add_theme_color_override(&"font_shadow_color", NUMBER_SHADOW)
		label.add_theme_constant_override(&"shadow_offset_x", 1)
		label.add_theme_constant_override(&"shadow_offset_y", 1)
		add_child(label)
		_numbers.append(label)
		_number_tweens.append(null)


func _gui_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"click"):
		var amount: float = Wallet.get_tacos_per_click()
		Wallet.click()
		_play_pop()
		# Con ratón, junto al cursor; con otra entrada (mando), en el centro del taco.
		var at: Vector2 = get_global_mouse_position() if event is InputEventMouse \
				else global_position + size / 2.0
		_show_number(amount, at)


func _play_pop() -> void:
	if _tween:
		_tween.kill()
	scale = POP_START_SCALE
	_tween = create_tween()
	_tween.tween_property(self, "scale", Vector2.ONE, POP_DURATION) \
			.set_trans(Tween.TRANS_BACK) \
			.set_ease(Tween.EASE_OUT)


func _show_number(amount: float, at: Vector2) -> void:
	if Settings.get_value(Settings.EFFECTS) == Settings.EffectsLevel.REDUCED:
		return
	var index: int = _next_number
	_next_number = (_next_number + 1) % MAX_NUMBERS
	var label: Label = _numbers[index]
	if _number_tweens[index]:
		_number_tweens[index].kill()
	label.text = "+" + NumberFormat.short(amount)
	label.reset_size()
	label.modulate.a = 1.0
	var start: Vector2 = at + NUMBER_OFFSET + Vector2(randf_range(-NUMBER_JITTER, NUMBER_JITTER), 0.0)
	_move_number(0.0, label, start)
	label.show()
	var tween: Tween = create_tween().set_parallel()
	tween.tween_method(_move_number.bind(label, start), 0.0, NUMBER_RISE, NUMBER_DURATION) \
			.set_trans(Tween.TRANS_QUAD) \
			.set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "modulate:a", 0.0, NUMBER_DURATION) \
			.set_trans(Tween.TRANS_QUAD) \
			.set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(label.hide)
	_number_tweens[index] = tween


## Coloca el número subiendo desde su inicio, siempre en píxeles enteros (pixel art).
func _move_number(rise: float, label: Label, start: Vector2) -> void:
	label.position = (start - Vector2(0.0, rise)).round()
