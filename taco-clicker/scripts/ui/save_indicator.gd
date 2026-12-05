class_name SaveIndicator
extends Control
## Aviso discreto en la esquina inferior derecha: "Guardando..." en cada guardado y un
## aviso en rojo, más largo, si un guardado falla. Solo escucha a SaveManager.

const SAVED_SECONDS: float = 1.2
const FAILED_SECONDS: float = 4.0
const FADE_SECONDS: float = 0.3
const NORMAL_COLOR: Color = Color.WHITE
const FAILED_COLOR: Color = Color(1.0, 0.4, 0.4)

@onready var _box: Control = %Box
@onready var _label: Label = %Label

var _tween: Tween


func _ready() -> void:
	# La raíz siempre visible: lo que aparece y desaparece es el cuadro (Box). Así el ojito
	# del editor no puede dejar el aviso escondido para siempre.
	show()
	_box.hide()
	SaveManager.saved.connect(_on_saved)
	SaveManager.save_failed.connect(_on_save_failed)


func _on_saved(_slot: int) -> void:
	_show("SAVE_SAVING", NORMAL_COLOR, SAVED_SECONDS)


func _on_save_failed(_slot: int) -> void:
	_show("SAVE_FAILED", FAILED_COLOR, FAILED_SECONDS)


func _show(text_key: String, color: Color, seconds: float) -> void:
	_label.text = tr(text_key)
	_box.modulate = color
	_box.show()
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_interval(seconds)
	_tween.tween_property(_box, "modulate:a", 0.0, FADE_SECONDS)
	_tween.tween_callback(_box.hide)
