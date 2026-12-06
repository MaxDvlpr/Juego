extends ColorRect

## El taco que se toca: cada clic suma tacos y hace un pequeño rebote.

const POP_START_SCALE := Vector2(0.9, 0.9)
const POP_DURATION := 0.12

var _tween: Tween


func _ready() -> void:
	pivot_offset = size / 2.0


func _gui_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"click"):
		GameState.click()
		_play_pop()


func _play_pop() -> void:
	if _tween:
		_tween.kill()
	scale = POP_START_SCALE
	_tween = create_tween()
	_tween.tween_property(self, "scale", Vector2.ONE, POP_DURATION) \
			.set_trans(Tween.TRANS_BACK) \
			.set_ease(Tween.EASE_OUT)
