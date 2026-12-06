extends VBoxContainer
## Barra vertical del día: el sol baja de arriba (apertura) hacia abajo (cierre).

@onready var _day_label: Label = %DayLabel
@onready var _bar: Control = %Bar
@onready var _track: ColorRect = %Track
@onready var _sun: ColorRect = %Sun
@onready var _hour_label: Label = %HourLabel


func _ready() -> void:
	DayCycle.day_time_changed.connect(_on_day_time_changed)
	DayCycle.day_started.connect(_on_day_started)
	SaveManager.game_loaded.connect(_refresh_day_label)
	_bar.resized.connect(_refresh_sun)
	_refresh_day_label()
	_refresh_sun()


## Al cambiar el idioma en caliente, "Día N" se vuelve a traducir.
func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_refresh_day_label()


func _on_day_time_changed(_progress: float) -> void:
	_refresh_sun()


func _on_day_started(_day_number: int) -> void:
	_refresh_day_label()


func _refresh_day_label() -> void:
	_day_label.text = tr("DAY_LABEL").format({"day": DayCycle.day_number})


func _refresh_sun() -> void:
	# Centrado horizontal de la pista y del sol dentro de Bar.
	# roundf evita medios píxeles, que se verían borrosos en pixel art.
	_track.position.x = roundf((_bar.size.x - _track.size.x) / 2.0)
	var travel: float = _bar.size.y - _sun.size.y
	_sun.position = Vector2(
		roundf((_bar.size.x - _sun.size.x) / 2.0),
		roundf(travel * DayCycle.get_progress())
	)
	_hour_label.text = DayCycle.get_clock_text()
