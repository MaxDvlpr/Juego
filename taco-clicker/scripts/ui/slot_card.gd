class_name SlotCard
extends PanelContainer
## Tarjeta de un hueco de partida: nombre, ficha (día, monedas, fecha) y sus botones.
## Solo avisa qué botón se pulsó; SlotsScreen y main.gd deciden qué hacer.

signal primary_pressed(slot: int)
signal delete_pressed(slot: int)

@onready var _name_label: Label = %NameLabel
@onready var _info_label: Label = %InfoLabel
@onready var _date_label: Label = %DateLabel
@onready var _primary_button: Button = %PrimaryButton
@onready var _delete_button: Button = %DeleteButton

var _slot: int = 0


func _ready() -> void:
	_primary_button.pressed.connect(_on_primary_pressed)
	_delete_button.pressed.connect(_on_delete_pressed)


## Se llama una vez, después de añadir la tarjeta al árbol.
func setup(slot: int) -> void:
	_slot = slot
	refresh()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready() and _slot > 0:
		refresh()


## Vuelve a leer la ficha del hueco y actualiza todo.
func refresh() -> void:
	_name_label.text = tr("SLOT_NAME").format({"slot": _slot})
	var info: Dictionary = SaveManager.get_slot_info(_slot)
	var exists: bool = not info.is_empty()
	var readable: bool = exists and info.get("valid", false) == true
	_delete_button.visible = exists
	_primary_button.visible = readable or not exists
	_primary_button.text = tr("SLOT_LOAD") if readable else tr("SLOT_CREATE")
	_date_label.visible = readable
	if not exists:
		_info_label.text = tr("SLOT_EMPTY")
	elif not readable:
		_info_label.text = tr("SLOT_UNREADABLE")
	else:
		_info_label.text = _build_info(info)
		_date_label.text = _build_footer(info)


func _on_primary_pressed() -> void:
	primary_pressed.emit(_slot)


func _on_delete_pressed() -> void:
	delete_pressed.emit(_slot)


## "Día 12 - 4.5K tacos". Cada moneda que traiga la ficha aparece sola (CURRENCY_<ID>).
func _build_info(info: Dictionary) -> String:
	var parts: PackedStringArray = [tr("SLOT_DAY").format({"day": info["day"]})]
	var currencies: Dictionary = info["currencies"]
	for currency: String in currencies:
		parts.append("%s %s" % [
			NumberFormat.short(float(currencies[currency])),
			tr("CURRENCY_" + currency.to_upper()),
		])
		if float(info["played_seconds"]) > 0.0:
			parts.append(NumberFormat.duration(float(info["played_seconds"])))
	return " - ".join(parts)


## Fecha y hora locales ("2026-12-03 14:20"). El archivo guarda hora UTC y se corrige
## con el huso horario actual del equipo.
func _format_date(unix_time: int) -> String:
	var bias_minutes: int = int(Time.get_time_zone_from_system()["bias"])
	var local_time: int = unix_time + bias_minutes * 60
	return Time.get_datetime_string_from_unix_time(local_time, true).substr(0, 16)


## "Total ganado: 1M tacos - 2026-12-03 14:20". Si la ficha no trae total (guardado antiguo),
## solo la fecha.
func _build_footer(info: Dictionary) -> String:
	var date_text: String = _format_date(info["saved_at"])
	var lifetime: Dictionary = info["lifetime"]
	if lifetime.is_empty():
		return date_text
	var parts: PackedStringArray = []
	for currency: String in lifetime:
		parts.append("%s %s" % [
			NumberFormat.short(float(lifetime[currency])),
			tr("CURRENCY_" + currency.to_upper()),
		])
	return "%s - %s" % [tr("SLOT_TOTAL").format({"amount": " - ".join(parts)}), date_text]
