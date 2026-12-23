class_name BonusPanel
extends VBoxContainer
## Popularidad: nivel y multiplicador. Durante el Rush muestra además cómo quedaría si
## terminara en ese momento. El nivel se dibuja con las texturas de abajo; mientras falte
## alguna, con símbolos de texto. Se actualiza por señales.

## Iconos de nivel (opcionales). Con los dos puestos, se usan en lugar del texto.
@export var popularity_on: Texture2D
@export var popularity_off: Texture2D

const COLOR_UP := Color(0.55, 0.9, 0.5)
const COLOR_SAME := Color(0.7, 0.7, 0.7)
const COLOR_DOWN := Color(1.0, 0.45, 0.4)

## Última previsión dibujada.
var _forecast_level: int = -1
var _icons: Array[TextureRect] = []

@onready var _title_label: Label = %TitleLabel
@onready var _level_label: Label = %LevelLabel
@onready var _level_icons: HBoxContainer = %LevelIcons
@onready var _mult_label: Label = %MultLabel
@onready var _forecast_label: Label = %ForecastLabel


func _ready() -> void:
	for _i: int in BonusManager.MAX_LEVEL:
		var icon := TextureRect.new()
		icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_level_icons.add_child(icon)
		_icons.append(icon)
	BonusManager.bonus_changed.connect(_refresh)
	Rush.started.connect(_on_rush_started)
	Rush.taco_caught.connect(_on_rush_caught)
	Rush.burnt_touched.connect(_on_burnt_touched)
	Rush.finished.connect(_on_rush_finished)
	_refresh()


func _notification(what: int) -> void:
	if not is_node_ready():
		return
	if what == NOTIFICATION_TRANSLATION_CHANGED or what == NOTIFICATION_VISIBILITY_CHANGED:
		_refresh()


func _on_rush_caught(_index: int, _caught: int, _multiplier: float) -> void:
	_refresh_forecast_if_changed()


func _on_burnt_touched(_index: int, _lost: int, _caught: int, _multiplier: float) -> void:
	_refresh_forecast_if_changed()


func _refresh_forecast_if_changed() -> void:
	if BonusManager.level_after_rush(Rush.get_ratio()) != _forecast_level:
		_refresh()


func _on_rush_started(_total: int) -> void:
	_refresh()


func _on_rush_finished(_caught: int, _total: int) -> void:
	_refresh()


func _refresh() -> void:
	var level: int = BonusManager.popularity
	_title_label.text = tr("BONUS_TITLE_POPULARITY")
	_mult_label.text = _format_multiplier(BonusManager.get_current_multiplier())
	_show_level(level)
	_show_forecast(level)


func _show_level(level: int) -> void:
	var use_icons: bool = popularity_on != null and popularity_off != null
	_level_icons.visible = use_icons
	_level_label.visible = not use_icons
	if use_icons:
		for i: int in _icons.size():
			_icons[i].texture = popularity_on if i < level else popularity_off
	else:
		_level_label.text = "●".repeat(level) + "○".repeat(BonusManager.MAX_LEVEL - level)


## Solo durante el Rush. Verde si sube, gris si se mantiene, rojo si baja.
func _show_forecast(level: int) -> void:
	_forecast_label.visible = Rush.is_running()
	if not Rush.is_running():
		return
	_forecast_level = BonusManager.level_after_rush(Rush.get_ratio())
	var arrow: String = "="
	var color: Color = COLOR_SAME
	if _forecast_level > level:
		arrow = "▲"
		color = COLOR_UP
	elif _forecast_level < level:
		arrow = "▼"
		color = COLOR_DOWN
	_forecast_label.text = tr("BONUS_FORECAST").format({
		"bonus": _format_multiplier(BonusManager.multiplier_for_level(_forecast_level)),
		"arrow": arrow,
	})
	_forecast_label.add_theme_color_override(&"font_color", color)


func _format_multiplier(value: float) -> String:
	return "×" + NumberFormat.plain(value, 2)
