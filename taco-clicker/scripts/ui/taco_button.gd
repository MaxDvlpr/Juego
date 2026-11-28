extends ColorRect

const POP_START_SCALE := Vector2(0.9, 0.9)
const POP_DURATION := 0.12

var _tween: Tween


func _ready() -> void:
	pivot_offset = size / 2.0


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton \
			and event.button_index == MOUSE_BUTTON_LEFT \
			and event.pressed:
		GameState.add_tacos(1.0)
		_play_pop()


func _play_pop() -> void:
	if _tween:
		_tween.kill()
	scale = POP_START_SCALE
	_tween = create_tween()
	_tween.tween_property(self, "scale", Vector2.ONE, POP_DURATION) \
			.set_trans(Tween.TRANS_BACK) \
			.set_ease(Tween.EASE_OUT)
