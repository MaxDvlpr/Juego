extends Node
## Estadísticas. Dos juegos de contadores con la misma tabla (STATS):
##  - game_stats: de la partida en curso. Es una sección de la partida (va en su archivo).
##  - global_stats: de todas las partidas, también las borradas. Archivo propio.
## Los demás sistemas no cuentan nada: Stats escucha sus señales y suma en los dos a la vez.
## Añadir una estadística = una entrada en STATS + (si hace falta) quién la alimenta.
## Los logros futuros leen get_value() y reaccionan a la señal `changed`. Las estadísticas
## continuas (tiempo y tacos) no la emiten, porque cambian cada fotograma: se leen con get_value().

signal changed(key: StringName)

## COUNT suma; MAX guarda el mayor; VALUE lo escribe el código (datos de un récord);
## DERIVED se calcula al pedirla y no se guarda.
enum Kind { COUNT, MAX, VALUE, DERIVED }
enum Format { WHOLE, COMPACT, RATE, MULTIPLIER, DURATION, DATE }
enum Scope { GAME, GLOBAL }

const GLOBAL_PATH: String = "user://stats_global.json"
const GLOBAL_FILE_VERSION: int = 1
## Cada cuántos segundos de juego se guardan las globales si cambiaron.
const GLOBAL_SAVE_SECONDS: float = 30.0

# Claves
const CREATED_AT: StringName = &"created_at"
const PLAYED_SECONDS: StringName = &"played_seconds"
const TOTAL_SECONDS: StringName = &"total_seconds"
const TACOS_EARNED: StringName = &"tacos_earned"
const TACOS_FROM_CLICKS: StringName = &"tacos_from_clicks"
const TACOS_FROM_PRODUCTION: StringName = &"tacos_from_production"
const CLICKS: StringName = &"clicks"
const DAYS_PLAYED: StringName = &"days_played"
const DAYS_ACTIVE: StringName = &"days_active"
const DAYS_IDLE: StringName = &"days_idle"
const DAYS_EXCELLENT: StringName = &"days_excellent"
const DAYS_PERFECT: StringName = &"days_perfect"
const DAYS_REGULAR: StringName = &"days_regular"
const DAYS_BAD: StringName = &"days_bad"
const BEST_DAY_TACOS: StringName = &"best_day_tacos"
const BEST_DAY_NUMBER: StringName = &"best_day_number"
const BEST_DAY_CLICK: StringName = &"best_day_click"
const BEST_DAY_TPS: StringName = &"best_day_tps"
const MAX_STAR_BONUS: StringName = &"max_star_bonus"
const MAX_POPULARITY_BONUS: StringName = &"max_popularity_bonus"
const GAMES_CREATED: StringName = &"games_created"
const GAMES_DELETED: StringName = &"games_deleted"
const APP_LAUNCHES: StringName = &"app_launches"
const UPGRADES_BOUGHT: StringName = &"upgrades_bought"
const UPGRADES_CLICK: StringName = &"upgrades_click"
const UPGRADES_TEAM: StringName = &"upgrades_team"
const UPGRADES_EMPLOYEE: StringName = &"upgrades_employee"
const UPGRADES_BONUS: StringName = &"upgrades_bonus"
const UPGRADES_GLOBAL: StringName = &"upgrades_global"
const UPGRADES_RUSH: StringName = &"upgrades_rush"
const EMPLOYEE_LEVELS_BOUGHT: StringName = &"employee_levels_bought"

# Grupos (los usará la ventana de estadísticas)
const GROUP_TIME: StringName = &"time"
const GROUP_TACOS: StringName = &"tacos"
const GROUP_DAYS: StringName = &"days"
const GROUP_RECORDS: StringName = &"records"
const GROUP_GAMES: StringName = &"games"
const GROUP_PROGRESS: StringName = &"progress"

## Familia de mejora -> estadística que la cuenta.
const UPGRADE_FAMILY_STATS: Dictionary = {
	UpgradeData.Family.CLICK: UPGRADES_CLICK,
	UpgradeData.Family.TEAM: UPGRADES_TEAM,
	UpgradeData.Family.EMPLOYEE: UPGRADES_EMPLOYEE,
	UpgradeData.Family.BONUS: UPGRADES_BONUS,
	UpgradeData.Family.GLOBAL: UPGRADES_GLOBAL,
	UpgradeData.Family.RUSH: UPGRADES_RUSH,
}

## "continuous": cambia cada fotograma (no emite `changed`).
## "global_only": solo existe en las globales. "label_global": etiqueta distinta en las globales.
const STATS: Array[Dictionary] = [
	{"key": CREATED_AT, "group": GROUP_TIME, "kind": Kind.VALUE, "format": Format.DATE,
		"label": "STAT_CREATED", "label_global": "STAT_FIRST_LAUNCH"},
	{"key": PLAYED_SECONDS, "group": GROUP_TIME, "kind": Kind.COUNT, "format": Format.DURATION,
		"label": "STAT_PLAYED_TIME", "continuous": true},
	{"key": TOTAL_SECONDS, "group": GROUP_TIME, "kind": Kind.DERIVED, "format": Format.DURATION,
		"label": "STAT_TOTAL_TIME"},
	{"key": TACOS_EARNED, "group": GROUP_TACOS, "kind": Kind.COUNT, "format": Format.COMPACT,
		"label": "STAT_TACOS_EARNED", "continuous": true},
	{"key": TACOS_FROM_CLICKS, "group": GROUP_TACOS, "kind": Kind.COUNT, "format": Format.COMPACT,
		"label": "STAT_TACOS_FROM_CLICKS", "continuous": true},
	{"key": TACOS_FROM_PRODUCTION, "group": GROUP_TACOS, "kind": Kind.COUNT, "format": Format.COMPACT,
		"label": "STAT_TACOS_FROM_PRODUCTION", "continuous": true},
	{"key": CLICKS, "group": GROUP_TACOS, "kind": Kind.COUNT, "format": Format.WHOLE,
		"label": "STAT_CLICKS"},
	{"key": DAYS_PLAYED, "group": GROUP_DAYS, "kind": Kind.COUNT, "format": Format.WHOLE,
		"label": "STAT_DAYS_PLAYED"},
	{"key": DAYS_ACTIVE, "group": GROUP_DAYS, "kind": Kind.COUNT, "format": Format.WHOLE,
		"label": "STAT_DAYS_ACTIVE"},
	{"key": DAYS_IDLE, "group": GROUP_DAYS, "kind": Kind.COUNT, "format": Format.WHOLE,
		"label": "STAT_DAYS_IDLE"},
	{"key": DAYS_EXCELLENT, "group": GROUP_DAYS, "kind": Kind.COUNT, "format": Format.WHOLE,
		"label": "STAT_DAYS_EXCELLENT"},
	{"key": DAYS_PERFECT, "group": GROUP_DAYS, "kind": Kind.COUNT, "format": Format.WHOLE,
		"label": "STAT_DAYS_PERFECT"},
	{"key": DAYS_REGULAR, "group": GROUP_DAYS, "kind": Kind.COUNT, "format": Format.WHOLE,
		"label": "STAT_DAYS_REGULAR"},
	{"key": DAYS_BAD, "group": GROUP_DAYS, "kind": Kind.COUNT, "format": Format.WHOLE,
		"label": "STAT_DAYS_BAD"},
	{"key": BEST_DAY_TACOS, "group": GROUP_RECORDS, "kind": Kind.MAX, "format": Format.COMPACT,
		"label": "STAT_BEST_DAY_TACOS"},
	{"key": BEST_DAY_NUMBER, "group": GROUP_RECORDS, "kind": Kind.VALUE, "format": Format.WHOLE,
		"label": "STAT_BEST_DAY_NUMBER"},
	{"key": BEST_DAY_CLICK, "group": GROUP_RECORDS, "kind": Kind.VALUE, "format": Format.COMPACT,
		"label": "STAT_BEST_DAY_CLICK"},
	{"key": BEST_DAY_TPS, "group": GROUP_RECORDS, "kind": Kind.VALUE, "format": Format.RATE,
		"label": "STAT_BEST_DAY_TPS"},
	{"key": MAX_STAR_BONUS, "group": GROUP_RECORDS, "kind": Kind.MAX, "format": Format.MULTIPLIER,
		"label": "STAT_MAX_STAR_BONUS"},
	{"key": MAX_POPULARITY_BONUS, "group": GROUP_RECORDS, "kind": Kind.MAX, "format": Format.MULTIPLIER,
		"label": "STAT_MAX_POPULARITY_BONUS"},
	{"key": EMPLOYEE_LEVELS_BOUGHT, "group": GROUP_PROGRESS, "kind": Kind.COUNT, "format": Format.WHOLE,
		"label": "STAT_EMPLOYEE_LEVELS_BOUGHT"},
	{"key": UPGRADES_BOUGHT, "group": GROUP_PROGRESS, "kind": Kind.COUNT, "format": Format.WHOLE,
		"label": "STAT_UPGRADES_BOUGHT"},
	{"key": UPGRADES_CLICK, "group": GROUP_PROGRESS, "kind": Kind.COUNT, "format": Format.WHOLE,
		"label": "STAT_UPGRADES_CLICK"},
	{"key": UPGRADES_TEAM, "group": GROUP_PROGRESS, "kind": Kind.COUNT, "format": Format.WHOLE,
		"label": "STAT_UPGRADES_TEAM"},
	{"key": UPGRADES_EMPLOYEE, "group": GROUP_PROGRESS, "kind": Kind.COUNT, "format": Format.WHOLE,
		"label": "STAT_UPGRADES_EMPLOYEE"},
	{"key": UPGRADES_BONUS, "group": GROUP_PROGRESS, "kind": Kind.COUNT, "format": Format.WHOLE,
		"label": "STAT_UPGRADES_BONUS"},
	{"key": UPGRADES_GLOBAL, "group": GROUP_PROGRESS, "kind": Kind.COUNT, "format": Format.WHOLE,
		"label": "STAT_UPGRADES_GLOBAL"},
	{"key": UPGRADES_RUSH, "group": GROUP_PROGRESS, "kind": Kind.COUNT, "format": Format.WHOLE,
		"label": "STAT_UPGRADES_RUSH"},
	{"key": GAMES_CREATED, "group": GROUP_GAMES, "kind": Kind.COUNT, "format": Format.WHOLE,
		"label": "STAT_GAMES_CREATED", "global_only": true},
	{"key": GAMES_DELETED, "group": GROUP_GAMES, "kind": Kind.COUNT, "format": Format.WHOLE,
		"label": "STAT_GAMES_DELETED", "global_only": true},
	{"key": APP_LAUNCHES, "group": GROUP_GAMES, "kind": Kind.COUNT, "format": Format.WHOLE,
		"label": "STAT_APP_LAUNCHES", "global_only": true},
]

var game_stats := StatsStore.new()
var global_stats := StatsStore.new()

var _entries: Dictionary = {}
var _known_keys: Array[StringName] = []
var _global_dirty: bool = false
## false si el archivo global es de una versión más nueva: no se sobrescribe.
var _global_writable: bool = true
var _since_global_save: float = 0.0
## Hubo alguna partida marcada (reloj o archivos alterados), o este archivo lo está.
var global_tampered: bool = false


func _init() -> void:
	for entry: Dictionary in STATS:
		_entries[entry["key"]] = entry
		if entry["kind"] != Kind.DERIVED:
			_known_keys.append(entry["key"])


func _ready() -> void:
	SaveManager.register_section(&"stats", self)
	SaveManager.game_loaded.connect(_on_game_loaded)
	SaveManager.saved.connect(_on_slot_saved)
	SaveManager.game_created.connect(_on_game_created)
	SaveManager.game_deleted.connect(_on_game_deleted)
	Wallet.tacos_earned.connect(_on_tacos_earned)
	Wallet.clicked.connect(_on_clicked)
	Employees.hired.connect(_on_employee_hired)
	Upgrades.purchased.connect(_on_upgrade_purchased)
	BonusManager.day_report_ready.connect(_on_day_report)
	BonusManager.stars_changed.connect(_on_bonus_level_changed)
	BonusManager.popularity_changed.connect(_on_bonus_level_changed)
	Modifiers.stat_changed.connect(_on_modifier_changed)
	GameFlow.state_changed.connect(_on_flow_state_changed)
	_load_global()
	_ensure_created(game_stats)
	_update_bonus_records()


func _process(delta: float) -> void:
	# Con el árbol pausado este _process no corre: solo cuenta tiempo de juego real
	# (ni la pausa, ni la pantalla de inicio, ni el juego cerrado). No usa GameClock a
	# propósito: las teclas de depuración que adelantan el día no deben inflar el tiempo.
	var seconds: float = minf(delta, GameClock.MAX_FRAME_DELTA)
	game_stats.add(PLAYED_SECONDS, seconds)
	global_stats.add(PLAYED_SECONDS, seconds)
	_global_dirty = true
	_since_global_save += seconds
	if _since_global_save >= GLOBAL_SAVE_SECONDS:
		_save_global()


func _exit_tree() -> void:
	_save_global()


# --- Uso desde el juego, la ventana y los logros ---

## ¿Existe esta estadística en la tabla STATS?
func has_stat(key: StringName) -> bool:
	return _entries.has(key)


## Clave de traducción del nombre de una estadística ("" si no existe).
func get_label(key: StringName) -> String:
	return String(_entries.get(key, {}).get("label", ""))


func get_value(key: StringName, scope: Scope = Scope.GAME) -> float:
	var store: StatsStore = game_stats if scope == Scope.GAME else global_stats
	if _entries[key]["kind"] == Kind.DERIVED:
		return maxf(0.0, Time.get_unix_time_from_system() - store.get_value(CREATED_AT))
	return store.get_value(key)


## Las estadísticas que existen en ese ámbito, en el orden de la tabla.
func get_entries(scope: Scope = Scope.GAME) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	for entry: Dictionary in STATS:
		if scope == Scope.GAME and entry.get("global_only", false):
			continue
		entries.append(entry)
	return entries


## Suma a una estadística de tipo COUNT (en las dos, o solo en la global si lo es).
## Es lo que usarán los sistemas futuros (mejoras, eventos...).
func add_amount(key: StringName, amount: float) -> void:
	var entry: Dictionary = _entry(key, Kind.COUNT)
	if entry.is_empty():
		return
	if not entry.get("global_only", false):
		game_stats.add(key, amount)
	global_stats.add(key, amount)
	_global_dirty = true
	if not entry.get("continuous", false):
		changed.emit(key)


## Guarda un récord en una estadística de tipo MAX (en las dos).
func record_max(key: StringName, value: float) -> void:
	if _entry(key, Kind.MAX).is_empty():
		return
	var in_game: bool = game_stats.record_max(key, value)
	var in_global: bool = global_stats.record_max(key, value)
	if in_global:
		_global_dirty = true
	if in_game or in_global:
		changed.emit(key)


## El valor ya con su formato ("1.5x", "3 h 20 min", "12.5K"...). Lo no logrado se ve como "-".
func format_value(key: StringName, value: float) -> String:
	var entry: Dictionary = _entries[key]
	if value <= 0.0 and (entry["kind"] == Kind.MAX or entry["kind"] == Kind.VALUE):
		return "-"
	match entry["format"]:
		Format.COMPACT:
			return NumberFormat.short(value)
		Format.RATE:
			return NumberFormat.rate(value)
		Format.MULTIPLIER:
			return "%sx" % snappedf(value, 0.01)
		Format.DURATION:
			return NumberFormat.duration(value)
		Format.DATE:
			return NumberFormat.date(int(value))
	return NumberFormat.compact(value)


## SOLO PARA PRUEBAS (DebugTools): borra las estadísticas globales y empieza de cero.
func reset_global() -> void:
	global_stats = StatsStore.new()
	_ensure_created(global_stats)
	_global_dirty = true
	_save_global()


# --- Sección de la partida (la guarda y carga SaveManager) ---

func save_data() -> Dictionary:
	return game_stats.to_dict()


## En la ficha del hueco va el tiempo jugado.
func save_summary() -> Dictionary:
	return {"played_seconds": game_stats.get_value(PLAYED_SECONDS)}


func load_data(data: Dictionary) -> void:
	game_stats.load_from(data, _known_keys)
	_ensure_created(game_stats)


func _on_game_loaded() -> void:
	_update_bonus_records()


# --- Quién alimenta los contadores ---

func _on_tacos_earned(amount: float, source: StringName) -> void:
	add_amount(TACOS_EARNED, amount)
	if source == Wallet.SOURCE_CLICK:
		add_amount(TACOS_FROM_CLICKS, amount)
	elif source == Wallet.SOURCE_PRODUCTION:
		add_amount(TACOS_FROM_PRODUCTION, amount)


## 1 clic = 1, siempre (los bonos no cuentan aquí).
func _on_clicked() -> void:
	add_amount(CLICKS, 1.0)


func _on_employee_hired(_id: StringName, _level: int) -> void:
	add_amount(EMPLOYEE_LEVELS_BOUGHT, 1.0)


func _on_upgrade_purchased(id: StringName) -> void:
	add_amount(UPGRADES_BOUGHT, 1.0)
	var data: UpgradeData = Upgrades.get_data(id)
	if data != null and UPGRADE_FAMILY_STATS.has(data.family):
		add_amount(UPGRADE_FAMILY_STATS[data.family], 1.0)


func _on_day_report(report: DayReport) -> void:
	# Al cargar una partida con el resumen abierto, BonusManager lo vuelve a emitir: no se cuenta dos veces.
	if report.day <= game_stats.last_report_day:
		return
	game_stats.last_report_day = report.day
	# Los tacos por clic y por segundo son los de ese momento (al cierre del día).
	var tps: float = Employees.tacos_per_second
	var click_value: float = Wallet.get_tacos_per_click()
	var touched: Dictionary = {}
	for store: StatsStore in [game_stats, global_stats]:
		for key: StringName in _count_report(store, report, tps, click_value):
			touched[key] = true
	_global_dirty = true
	for key: StringName in touched:
		changed.emit(key)


## Cuenta un día terminado en un juego de contadores. Devuelve las claves que tocó.
func _count_report(store: StatsStore, report: DayReport, tps: float, click_value: float) -> Array[StringName]:
	var touched: Array[StringName] = [DAYS_PLAYED]
	store.add(DAYS_PLAYED, 1.0)
	var mode_key: StringName = DAYS_ACTIVE if report.mode == DayCycle.Mode.ACTIVE else DAYS_IDLE
	store.add(mode_key, 1.0)
	touched.append(mode_key)
	var result_key: StringName = &""
	if report.result == BonusManager.DayResult.EXCELLENT:
		result_key = DAYS_EXCELLENT
	elif report.result == BonusManager.DayResult.REGULAR:
		result_key = DAYS_REGULAR
	elif report.result == BonusManager.DayResult.BAD:
		result_key = DAYS_BAD
	if result_key != &"":
		store.add(result_key, 1.0)
		touched.append(result_key)
	# Una jornada perfecta también es excelente: se cuenta en las dos.
	if report.rush_perfect:
		store.add(DAYS_PERFECT, 1.0)
		touched.append(DAYS_PERFECT)
	if store.record_max(BEST_DAY_TACOS, report.tacos):
		store.set_value(BEST_DAY_NUMBER, float(report.day))
		store.set_value(BEST_DAY_CLICK, click_value)
		store.set_value(BEST_DAY_TPS, tps)
		touched.append_array([BEST_DAY_TACOS, BEST_DAY_NUMBER, BEST_DAY_CLICK, BEST_DAY_TPS])
	return touched


func _on_bonus_level_changed(_level: int) -> void:
	_update_bonus_records()


func _on_modifier_changed(stat: StringName) -> void:
	if stat == Modifiers.STAR_STEP or stat == Modifiers.POPULARITY_STEP:
		_update_bonus_records()


## Cada bono por separado: 1 + nivel x escalón (el escalón puede mejorarse).
func _update_bonus_records() -> void:
	var star_step: float = Modifiers.get_value(Modifiers.STAR_STEP, BonusManager.BASE_STAR_STEP)
	var popularity_step: float = Modifiers.get_value(Modifiers.POPULARITY_STEP, BonusManager.BASE_POPULARITY_STEP)
	record_max(MAX_STAR_BONUS, 1.0 + BonusManager.stars * star_step)
	record_max(MAX_POPULARITY_BONUS, 1.0 + BonusManager.popularity * popularity_step)


# --- Globales: archivo propio ---

func _on_game_created(_slot: int) -> void:
	add_amount(GAMES_CREATED, 1.0)
	_save_global()


func _on_game_deleted(_slot: int) -> void:
	add_amount(GAMES_DELETED, 1.0)
	_save_global()


func _on_slot_saved(_slot: int) -> void:
	_save_global()


func _on_flow_state_changed(new_state: GameFlow.State) -> void:
	if new_state != GameFlow.State.PLAYING:
		_save_global()


func _load_global() -> void:
	var data: Dictionary = SaveManager.read_json_with_backup(GLOBAL_PATH, "global")
	if not data.is_empty():
		if int(data["format_version"]) > GLOBAL_FILE_VERSION:
			push_error("Stats: stats_global.json es de una versión más nueva del juego; no se modificará")
			_global_writable = false
		var raw: Variant = data["global"]
		global_stats.load_from(raw if raw is Dictionary else {}, _known_keys)
		global_tampered = data.get("tampered", false) == true \
				or FileSignature.check(data) == FileSignature.Result.INVALID
		TrustedTime.note(SaveManager.read_int(data, "highest_seen", 0, 0, 9999999999))
	_ensure_created(global_stats)
	add_amount(APP_LAUNCHES, 1.0)
	_save_global()


## Solo escribe si hubo cambios desde el último guardado.
func _save_global() -> void:
	_since_global_save = 0.0
	if not _global_writable or not _global_dirty:
		return
	var error: String = SaveManager.write_json_safely(GLOBAL_PATH, {
		"format_version": GLOBAL_FILE_VERSION,
		"saved_at": TrustedTime.now(),
		"highest_seen": TrustedTime.get_highest_seen(),
		"tampered": global_tampered,
		"global": global_stats.to_dict(),
	})
	if error == "":
		_global_dirty = false
	else:
		push_error("Stats: %s" % error)


## Solo para pruebas: reescribe las globales con la hora más alta actual (ver TrustedTime).
func debug_rewrite_global() -> void:
	_global_dirty = true
	_save_global()


## Las globales recuerdan para siempre que hubo una partida marcada.
func mark_global_tampered() -> void:
	if global_tampered:
		return
	global_tampered = true
	_global_dirty = true
	_save_global()


# --- Utilidades ---

func _ensure_created(store: StatsStore) -> void:
	if store.get_value(CREATED_AT) <= 0.0:
		store.set_value(CREATED_AT, Time.get_unix_time_from_system())


func _entry(key: StringName, kind: Kind) -> Dictionary:
	var entry: Dictionary = _entries.get(key, {})
	if entry.is_empty() or entry["kind"] != kind:
		push_error("Stats: '%s' no existe o no es de ese tipo" % key)
		return {}
	return entry
