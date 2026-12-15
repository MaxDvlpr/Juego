class_name BonusPanel
extends VBoxContainer
## Bono vigente bajo el letrero: popularidad o estrellas (el del letrero con el que empezó
## el día), su multiplicador y cómo quedaría mañana si la jornada terminara ahora.
## Los niveles se dibujan con las texturas de abajo; mientras falte alguna, con símbolos
## de texto. Se actualiza por señales (bono, letrero, día y mini tacos del Rush).

## Iconos de nivel (opcionales). Con las dos de un bono puestas, se usan en lugar del texto.
@export var star_on: Texture2D
@export var star_off: Texture2D
@export var popularity_on: Texture2D
@export var popularity_off: Texture2D

const COLOR_UP := Color(0.55, 0.9, 0.5)
const COLOR_SAME := Color(0.7, 0.7, 0.7)
const COLOR_DOWN := Color(1.0, 0.45, 0.4)

## Última predicción dibujada.
var _projected_level: int = -1
var _icons: Array[TextureRect] = []

@onready var _title_label: Label = %TitleLabel
@onready var _level_label: Label = %LevelLabel
@onready var _level_icons: HBoxContainer = %LevelIcons
@onready var _mult_label: Label = %MultLabel
@onready var _tomorrow_label: Label = %TomorrowLabel


func _ready() -> void:
	for _i: int in BonusManager.MAX_LEVEL:
		var icon := TextureRect.new()
		icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_level_icons.add_child(icon)
		_icons.append(icon)
	BonusManager.bonus_changed.connect(_refresh)
	DayCycle.mode_changed.connect(_on_mode_changed)
	DayCycle.state_changed.connect(_on_state_changed)
	Rush.started.connect(_on_rush_started)
	Rush.taco_caught.connect(_on_rush_caught)
	Rush.finished.connect(_on_rush_finished)
	_refresh()


func _notification(what: int) -> void:
	if not is_node_ready():
		return
	if what == NOTIFICATION_TRANSLATION_CHANGED or what == NOTIFICATION_VISIBILITY_CHANGED:
		_refresh()


func _on_mode_changed(_new_mode: DayCycle.Mode) -> void:
	_refresh()


func _on_state_changed(_new_state: DayCycle.State) -> void:
	_refresh()


## Durante el Rush, cada mini taco atrapado puede cambiar la predicción de mañana.
func _on_rush_caught(_index: int, _caught: int, _multiplier: float) -> void:
	if BonusManager.get_projected_level() != _projected_level:
		_refresh()


func _on_rush_started(_total: int) -> void:
	_refresh()


func _on_rush_finished(_caught: int, _total: int) -> void:
	_refresh()


func _refresh() -> void:
	var idle: bool = BonusManager.get_bonus_mode() == DayCycle.Mode.IDLE
	var level: int = BonusManager.get_level()
	_title_label.text = tr("BONUS_TITLE_STARS" if idle else "BONUS_TITLE_POPULARITY")
	_mult_label.text = _format_multiplier(BonusManager.get_current_multiplier())
	_show_level(level, idle)
	_projected_level = BonusManager.get_projected_level()
	_show_tomorrow(level)


func _show_level(level: int, idle: bool) -> void:
	var on_texture: Texture2D = star_on if idle else popularity_on
	var off_texture: Texture2D = star_off if idle else popularity_off
	var use_icons: bool = on_texture != null and off_texture != null
	_level_icons.visible = use_icons
	_level_label.visible = not use_icons
	if use_icons:
		for i: int in _icons.size():
			_icons[i].texture = on_texture if i < level else off_texture
		return
	var on_text: String = "★" if idle else "●"
	var off_text: String = "☆" if idle else "○"
	_level_label.text = on_text.repeat(level) + off_text.repeat(BonusManager.MAX_LEVEL - level)


## "Mañana": solo durante la jornada. Verde si sube, gris si se mantiene, rojo si baja.
func _show_tomorrow(level: int) -> void:
	if DayCycle.state != DayCycle.State.RUNNING:
		_tomorrow_label.hide()
		return
	_tomorrow_label.show()
	if BonusManager.is_bonus_at_risk():
		_set_tomorrow(tr("BONUS_AT_RISK"), COLOR_DOWN)
		return
	var arrow: String = "="
	var color: Color = COLOR_SAME
	if _projected_level > level:
		arrow = "▲"
		color = COLOR_UP
	elif _projected_level < level:
		arrow = "▼"
		color = COLOR_DOWN
	_set_tomorrow(tr("BONUS_TOMORROW").format({
		"bonus": _format_multiplier(BonusManager.multiplier_for_level(_projected_level)),
		"arrow": arrow,
	}), color)


func _set_tomorrow(text: String, color: Color) -> void:
	_tomorrow_label.text = text
	_tomorrow_label.add_theme_color_override(&"font_color", color)


func _format_multiplier(value: float) -> String:
	return "×" + String.num(value, 2)
