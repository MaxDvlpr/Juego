extends Node
## Herramientas de prueba. Solo existen en ejecuciones de depuración: en una versión
## exportada este nodo se elimina solo. Usa únicamente funciones públicas del juego.
## Sigue activo con el árbol pausado (para poder inspeccionar), pero fuera de PLAYING
## solo acepta las teclas de KEYS_WHILE_FROZEN.

const HELP: String = """DebugTools activo:
  Esc        pausa (la maneja GameFlow, no DebugTools)
  1 / 2 / 3  velocidad del juego x1 / x5 / x20 (el día NO se acelera)
  4          adelantar el día 60 s
  5          primer empleado a nivel 25
  6 / 7      +1,000 / +1,000,000 tacos
  8          simular 150 clics
  9          terminar el día ahora
  C          activar/desactivar clic x2
  T          activar/desactivar producción x2
  E          activar/desactivar escalón de estrellas +0.1
  R          activar/desactivar escalón de popularidad +0.1
  H          simular un tirón de 3 s (prueba de la protección de fotograma)
  0          correr autopruebas
  I          imprimir estado
  (en pausa, inicio o cinemática solo funcionan 0, I, 1, 2 y 3)"""

## Nombre con el que las pruebas registran sus modificadores.
const DEBUG_SOURCE: StringName = &"debug"

## Teclas que funcionan aunque el juego no esté en PLAYING. El resto cambia la partida
## y solo tiene sentido jugando.
const KEYS_WHILE_FROZEN: Array[int] = [KEY_0, KEY_1, KEY_2, KEY_3, KEY_I]

var _failures: int = 0


func _ready() -> void:
	if not OS.is_debug_build():
		queue_free()
		return
	# Sigue recibiendo teclas con el árbol pausado.
	process_mode = Node.PROCESS_MODE_ALWAYS
	print(HELP)
	for error: String in GameState.CATALOG.validate():
		push_error("Catálogo de empleados: %s" % error)


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	var key_event := event as InputEventKey
	# Shift + tecla: combinaciones de ajustes que no cambian la partida (funcionan también
	# en pausa e inicio). Una función _shift_X() por combinación, al final del archivo.
	if key_event.shift_pressed:
		var combo: String = "_shift_" + OS.get_keycode_string(key_event.physical_keycode)
		if has_method(combo):
			call(combo)
		return
	var keycode: Key = key_event.keycode
	if not GameFlow.is_playing() and keycode not in KEYS_WHILE_FROZEN:
		return
	match keycode:
		KEY_1:
			_set_time_scale(1.0)
		KEY_2:
			_set_time_scale(5.0)
		KEY_3:
			_set_time_scale(20.0)
		KEY_4:
			GameClock.day_tick.emit(60.0)
		KEY_5:
			_give_levels(25)
		KEY_6:
			GameState.add_tacos(1000.0)
		KEY_7:
			GameState.add_tacos(1000000.0)
		KEY_8:
			for i: int in 150:
				GameState.click()
		KEY_9:
			GameClock.day_tick.emit(DayCycle.DAY_DURATION)
		KEY_C:
			_toggle_modifier("clic x2", Modifiers.CLICK, true, 2.0)
		KEY_T:
			_toggle_modifier("producción x2", Modifiers.TPS, true, 2.0)
		KEY_E:
			_toggle_modifier("escalón de estrellas +0.1", Modifiers.STAR_STEP, false, 0.1)
		KEY_R:
			_toggle_modifier("escalón de popularidad +0.1", Modifiers.POPULARITY_STEP, false, 0.1)
		KEY_H:
			print("Simulando un tirón de 3 s...")
			OS.delay_msec(3000)
		KEY_0:
			_run_self_tests()
		KEY_I:
			_print_state()
		_:
			# Teclas añadidas al final del archivo: una función _key_X() por tecla.
			var method: String = "_key_" + OS.get_keycode_string(keycode)
			if has_method(method):
				call(method)


func _set_time_scale(value: float) -> void:
	GameClock.time_scale = value
	print("time_scale=%s" % value)


func _give_levels(level: int) -> void:
	var employees: Array[EmployeeData] = GameState.get_all_employees()
	if employees.is_empty():
		return
	GameState.set_employee_level(employees[0].id, level)
	print("%s a nivel %d" % [employees[0].id, level])


func _toggle_modifier(label: String, stat: StringName, is_mult: bool, value: float) -> void:
	if Modifiers.has_modifier(stat, DEBUG_SOURCE):
		Modifiers.remove_modifier(stat, DEBUG_SOURCE)
		print("%s: desactivado" % label)
	else:
		Modifiers.set_modifier(stat, DEBUG_SOURCE, Modifiers.Op.MULT if is_mult else Modifiers.Op.ADD, value)
		print("%s: activado" % label)
	_print_state()


func _print_state() -> void:
	print("Flujo %s | Día %d %s | modo %s (empezó %s) | estado %s | estrellas %d | popularidad %d | bono x%s | total x%s | clic %s | tps %s | tacos %s" % [
		GameFlow.State.keys()[GameFlow.state],
		DayCycle.day_number, DayCycle.get_clock_text(),
		DayCycle.Mode.keys()[DayCycle.mode], DayCycle.Mode.keys()[DayCycle.day_start_mode],
		DayCycle.State.keys()[DayCycle.state], BonusManager.stars, BonusManager.popularity,
		snappedf(BonusManager.get_current_multiplier(), 0.01),
		snappedf(GameState.get_global_multiplier(), 0.01),
		GameState.get_tacos_per_click(), NumberFormat.rate(GameState.tacos_per_second),
		NumberFormat.short(GameState.tacos)])


# --- Autopruebas ---

func _run_self_tests() -> void:
	_failures = 0

	# NumberFormat
	_expect("compact(0)", NumberFormat.compact(0.0), "0")
	_expect("compact(890010)", NumberFormat.compact(890010.0), "890,010")
	_expect("compact(999999.99)", NumberFormat.compact(999999.99), "999,999")
	_expect("compact(1000000)", NumberFormat.compact(1000000.0), "1M")
	_expect("compact(1010000)", NumberFormat.compact(1010000.0), "1.01M")
	_expect("short(999)", NumberFormat.short(999.0), "999")
	_expect("short(1000)", NumberFormat.short(1000.0), "1K")
	_expect("short(1500)", NumberFormat.short(1500.0), "1.5K")
	_expect("short(2350000)", NumberFormat.short(2350000.0), "2.35M")
	_expect("rate(0.1)", NumberFormat.rate(0.1), "0.1")
	_expect("rate(3.75)", NumberFormat.rate(3.75), "3.75")
	_expect("rate(1000)", NumberFormat.rate(1000.0), "1K")

	# EmployeeData: validación y fórmulas
	_expect("datos vacíos son inválidos", EmployeeData.new().validate().size() > 0, true)
	var data: EmployeeData = _make_employee(&"test")
	_expect("datos completos son válidos", data.validate().size(), 0)
	_expect("costo nivel 0", data.cost_for_next_level(0), 15.0)
	_expect("costo nivel 1", data.cost_for_next_level(1), 18.0)
	_expect("hitos en 24", data.milestones_reached(24), 0)
	_expect("hitos en 25", data.milestones_reached(25), 1)
	_expect("hitos en 100", data.milestones_reached(100), 4)
	_expect("tps nivel 0", data.tps_at_level(0), 0.0)
	_expect("tps nivel 10", data.tps_at_level(10), 1.0)
	_expect("tps nivel 25", data.tps_at_level(25), 3.75)
	_expect("tps nivel 50", data.tps_at_level(50), 11.25)

	# EmployeeCatalog: validación
	var good := EmployeeCatalog.new()
	good.employees.append(_make_employee(&"a"))
	good.employees.append(_make_employee(&"b", &"a"))
	_expect("catálogo válido", good.validate().size(), 0)
	var duplicated := EmployeeCatalog.new()
	duplicated.employees.append(_make_employee(&"a"))
	duplicated.employees.append(_make_employee(&"a"))
	_expect("id repetido detectado", duplicated.validate().size() > 0, true)
	var missing := EmployeeCatalog.new()
	missing.employees.append(_make_employee(&"a"))
	missing.employees.append(_make_employee(&"b", &"zzz"))
	_expect("requisito inexistente detectado", missing.validate().size() > 0, true)
	var cycle := EmployeeCatalog.new()
	cycle.employees.append(_make_employee(&"a", &"b"))
	cycle.employees.append(_make_employee(&"b", &"a"))
	_expect("ciclo detectado", cycle.validate().size() > 0, true)

	# El catálogo real del juego
	var real_errors: Array[String] = GameState.CATALOG.validate()
	for error: String in real_errors:
		push_error("Catálogo de empleados: %s" % error)
	_expect("catálogo real sin errores", real_errors.size(), 0)

	# Modifiers (con una estadística de prueba que no usa nada del juego)
	var stat: StringName = &"test_stat"
	_expect("mods base", Modifiers.get_value(stat, 10.0), 10.0)
	Modifiers.set_modifier(stat, &"a", Modifiers.Op.ADD, 5.0)
	_expect("mods suma", Modifiers.get_value(stat, 10.0), 15.0)
	Modifiers.set_modifier(stat, &"b", Modifiers.Op.MULT, 2.0)
	_expect("mods multiplicación", Modifiers.get_value(stat, 10.0), 30.0)
	Modifiers.set_modifier(stat, &"c", Modifiers.Op.ADD, 1.0)
	_expect("mods suma y multiplicación", Modifiers.get_value(stat, 10.0), 32.0)
	Modifiers.set_modifier(stat, &"a", Modifiers.Op.ADD, 3.0)
	_expect("mods reemplazo", Modifiers.get_value(stat, 10.0), 28.0)
	Modifiers.remove_modifier(stat, &"b")
	_expect("mods quitar uno", Modifiers.get_value(stat, 10.0), 14.0)
	Modifiers.remove_source(&"a")
	Modifiers.remove_source(&"c")
	_expect("mods todo quitado", Modifiers.get_value(stat, 10.0), 10.0)
	_expect("stat de empleado", Modifiers.employee_tps_stat(&"tortillera"), &"tps:tortillera")

	# GameFlow: estados y pausa nativa (se restaura el estado original al terminar)
	var previous := GameFlow.state
	GameFlow.set_state(GameFlow.State.PLAYING)
	_expect("flujo: jugando no pausa el árbol", get_tree().paused, false)
	GameFlow.toggle_pause()
	_expect("flujo: toggle desde jugando pasa a pausa", GameFlow.state, GameFlow.State.PAUSED)
	_expect("flujo: pausa congela el árbol", get_tree().paused, true)
	GameFlow.toggle_pause()
	_expect("flujo: toggle desde pausa vuelve a jugar", GameFlow.state, GameFlow.State.PLAYING)
	_expect("flujo: jugar reanuda el árbol", get_tree().paused, false)
	GameFlow.set_state(GameFlow.State.TITLE)
	_expect("flujo: inicio congela el árbol", get_tree().paused, true)
	GameFlow.toggle_pause()
	_expect("flujo: no se pausa desde el inicio", GameFlow.state, GameFlow.State.TITLE)
	GameFlow.set_state(GameFlow.State.CINEMATIC)
	GameFlow.toggle_pause()
	_expect("flujo: no se pausa en una cinemática", GameFlow.state, GameFlow.State.CINEMATIC)
	_expect("flujo: cinemática congela el árbol", get_tree().paused, true)
	GameFlow.set_state(previous)

	# Cada función _test_* añadida al final del archivo se ejecuta aquí.
	for method: Dictionary in get_method_list():
		var method_name: String = method["name"]
		if method_name.begins_with("_test_"):
			call(method_name)

	print("Autopruebas: %d fallos" % _failures)


## Empleado de prueba con valores completos (los mismos que usaba la tortillera).
func _make_employee(employee_id: StringName, requires: StringName = &"") -> EmployeeData:
	var employee := EmployeeData.new()
	employee.id = employee_id
	employee.name_key = "TEST_NAME"
	employee.base_cost = 15.0
	employee.cost_growth = 1.15
	employee.base_tps = 0.1
	employee.max_level = 100
	employee.milestone_every = 25
	employee.milestone_multiplier = 1.5
	employee.unlock_employee_id = requires
	employee.unlock_level = 10
	return employee


func _expect(label: String, actual: Variant, expected: Variant) -> void:
	var same: bool = false
	if actual is float and expected is float:
		same = is_equal_approx(actual, expected)
	else:
		same = actual == expected
	if not same:
		_failures += 1
		push_error("FALLO %s: esperaba %s y salió %s" % [label, expected, actual])
		



func _test_menus() -> void:
	var scene: Node = get_tree().current_scene
	var title := scene.get_node_or_null("%TitleScreen") as Control
	var pause := scene.get_node_or_null("%PauseMenu") as Control
	if title == null or pause == null:
		_failures += 1
		push_error("FALLO menús: no se encuentran TitleScreen o PauseMenu (¿Access as Unique Name?)")
		return
	var previous := GameFlow.state
	GameFlow.set_state(GameFlow.State.TITLE)
	_expect("menús: inicio muestra la pantalla de inicio", title.visible, true)
	_expect("menús: inicio oculta la pausa", pause.visible, false)
	GameFlow.set_state(GameFlow.State.PAUSED)
	_expect("menús: pausa muestra el menú de pausa", pause.visible, true)
	_expect("menús: pausa oculta la pantalla de inicio", title.visible, false)
	GameFlow.set_state(GameFlow.State.PLAYING)
	_expect("menús: jugando oculta el menú de pausa", pause.visible, false)
	_expect("menús: jugando oculta la pantalla de inicio", title.visible, false)
	GameFlow.set_state(previous)
	



# --- Teclas y autopruebas del guardado ---
# G guardar ahora | L cargar el hueco 1 | B borrar el hueco 1 (solo mientras se juega)

func _key_G() -> void:
	print("Guardar ahora (hueco %d): %s" % [SaveManager.current_slot, SaveManager.save_current()])


func _key_L() -> void:
	print("Cargar hueco 1: %s" % SaveManager.load_slot(SaveManager.DEBUG_SLOT))


func _key_B() -> void:
	SaveManager.delete_slot(SaveManager.DEBUG_SLOT)
	print("Hueco 1 borrado. Sin partida en curso: no se guarda hasta empezar otra.")


func _test_save() -> void:
	# Lectura con saneo
	var raw: Dictionary = {"a": 5.5, "b": "texto", "c": -3.0, "d": 1e30}
	_expect("guardado: float válido", SaveManager.read_float(raw, "a", 1.0), 5.5)
	_expect("guardado: float de texto usa el valor por defecto", SaveManager.read_float(raw, "b", 1.0), 1.0)
	_expect("guardado: float negativo se recorta a 0", SaveManager.read_float(raw, "c", 1.0), 0.0)
	_expect("guardado: float ausente", SaveManager.read_float(raw, "zzz", 7.0), 7.0)
	_expect("guardado: int recortado al máximo", SaveManager.read_int(raw, "d", 0, 0, 100), 100)
	_expect("guardado: int de texto usa el valor por defecto", SaveManager.read_int(raw, "b", 4, 0, 100), 4)

	# Cada sistema sanea datos hostiles (y luego se restaura el estado real)
	var snapshot: Dictionary = SaveManager.build_save()["systems"]
	var first: EmployeeData = GameState.get_all_employees()[0]
	GameState.load_data({"tacos": -5, "tacos_earned_total": "x",
			"employee_levels": {str(first.id): 9999, "fantasma": 3}})
	_expect("guardado: tacos negativos quedan en 0", GameState.tacos, 0.0)
	_expect("guardado: nivel recortado al máximo", GameState.get_employee_level(first.id), first.max_level)
	_expect("guardado: empleado desconocido descartado", GameState.get_employee_level(&"fantasma"), 0)
	DayCycle.load_data({"state": 77, "day_time": 99999.0, "day_number": -4})
	_expect("guardado: hora del día recortada", DayCycle.day_time, DayCycle.DAY_DURATION)
	_expect("guardado: el día mínimo es 1", DayCycle.day_number, 1)
	BonusManager.load_data({"stars": 99, "popularity": -2})
	_expect("guardado: estrellas recortadas", BonusManager.stars, BonusManager.MAX_LEVEL)
	_expect("guardado: popularidad recortada", BonusManager.popularity, 0)
	SaveManager.apply_systems(snapshot)

	# Ciclo completo con un hueco de prueba (el 99), sin tocar la partida real
	var previous_slot: int = SaveManager.current_slot
	var test_slot: int = 99
	var tacos_before: float = GameState.tacos_earned_total
	var day_before: int = DayCycle.day_number
	SaveManager.delete_slot(test_slot)
	_expect("guardado: crea el archivo", SaveManager.save_slot(test_slot), true)
	_expect("guardado: el hueco existe", SaveManager.slot_exists(test_slot), true)
	SaveManager.save_slot(test_slot)  # el segundo guardado deja el primero como respaldo
	var broken: FileAccess = FileAccess.open(SaveManager.slot_path(test_slot), FileAccess.WRITE)
	broken.store_string("{ esto no es json")
	broken.close()
	_expect("guardado: con el principal roto carga el respaldo", SaveManager.load_slot(test_slot), true)
	_expect("guardado: conserva los tacos", GameState.tacos_earned_total, tacos_before)
	_expect("guardado: conserva el día", DayCycle.day_number, day_before)
	SaveManager.delete_slot(test_slot)
	var future: FileAccess = FileAccess.open(SaveManager.slot_path(test_slot), FileAccess.WRITE)
	future.store_string(JSON.stringify({"format_version": SaveManager.FORMAT_VERSION + 1, "systems": {}}))
	future.close()
	_expect("guardado: rechaza una versión más nueva", SaveManager.load_slot(test_slot), false)
	SaveManager.delete_slot(test_slot)
	_expect("guardado: borrar elimina el hueco", SaveManager.slot_exists(test_slot), false)
	SaveManager.current_slot = previous_slot
	
	

# --- Teclas y autopruebas del aviso de guardado y la salida ---
# M alterna autoguardado/solo manual | F simula un guardado fallido (aviso rojo)

func _key_M() -> void:
	var manual: bool = SaveManager.autosave_seconds > 0.0
	SaveManager.autosave_seconds = 0.0 if manual else SaveManager.DEFAULT_AUTOSAVE_SECONDS
	print("Guardado: %s" % ("solo manual" if manual else "automático cada %d s" % SaveManager.autosave_seconds))


func _key_F() -> void:
	SaveManager.save_failed.emit(SaveManager.current_slot)


func _test_unsaved_changes() -> void:
	var previous_slot: int = SaveManager.current_slot
	var previous_seconds: float = SaveManager.autosave_seconds
	var tacos_before: float = GameState.tacos
	var test_slot: int = 99
	SaveManager.delete_slot(test_slot)
	SaveManager.current_slot = test_slot
	SaveManager.save_current()
	_expect("cambios: recién guardado no hay cambios", SaveManager.has_unsaved_changes(), false)
	GameState.tacos += 1.0
	_expect("cambios: tras ganar tacos hay cambios", SaveManager.has_unsaved_changes(), true)
	SaveManager.autosave_seconds = 0.0
	_expect("cambios: en manual con cambios se pregunta", SaveManager.needs_exit_confirmation(), true)
	SaveManager.save_current()
	_expect("cambios: guardar quita la pregunta", SaveManager.needs_exit_confirmation(), false)
	SaveManager.autosave_seconds = 60.0
	GameState.tacos += 1.0
	_expect("cambios: en automático no se pregunta", SaveManager.needs_exit_confirmation(), false)
	SaveManager.close_game()
	_expect("cambios: sin partida en curso no hay cambios", SaveManager.has_unsaved_changes(), false)
	SaveManager.delete_slot(test_slot)
	GameState.tacos = tacos_before
	SaveManager.current_slot = previous_slot
	SaveManager.autosave_seconds = previous_seconds



func _test_slots() -> void:
	var test_slot: int = 99
	SaveManager.delete_slot(test_slot)
	_expect("partidas: hueco vacío no tiene ficha", SaveManager.get_slot_info(test_slot).is_empty(), true)
	SaveManager.save_slot(test_slot)
	var info: Dictionary = SaveManager.get_slot_info(test_slot)
	_expect("partidas: ficha válida", info.get("valid", false), true)
	_expect("partidas: ficha con el día", info.get("day", -1), DayCycle.day_number)
	_expect("partidas: ficha con tacos", info["currencies"].has("tacos"), true)
	_expect("partidas: ficha con fecha", info.get("saved_at", 0) > 0, true)
	SaveManager.delete_slot(test_slot)
	var broken: FileAccess = FileAccess.open(SaveManager.slot_path(test_slot), FileAccess.WRITE)
	broken.store_string("{ roto")
	broken.close()
	_expect("partidas: hueco dañado se marca ilegible", SaveManager.get_slot_info(test_slot).get("valid", true), false)
	SaveManager.delete_slot(test_slot)
	# Las monedas se mezclan por dentro: cada moneda nueva aporta la suya.
	var summary: Dictionary = {"currencies": {"tacos": 1.0}}
	SaveManager._merge_summary(summary, {"currencies": {"golden_tacos": 2.0}})
	_expect("partidas: las monedas se mezclan", summary["currencies"].size(), 2)



# --- Combinaciones Shift + tecla para los ajustes ---
# 1 modo de pantalla | 2 tamaño de ventana | 3 V-Sync | 4 límite de FPS | 5 idioma
# 6 / 7 volumen maestro -10 / +10 | 8 autoguardado | 9 partículas | 0 efectos
# B FPS en segundo plano | K pantalla encendida | R restablecer | I imprimir | H esta ayuda

func _cycle_setting(key: StringName) -> void:
	Settings.cycle_value(key)
	print("%s = %s" % [key, Settings.get_value(key)])


func _change_master_volume(delta: int) -> void:
	Settings.set_value(Settings.MASTER_VOLUME, int(Settings.get_value(Settings.MASTER_VOLUME)) + delta)
	var percent: int = int(Settings.get_value(Settings.MASTER_VOLUME))
	print("Volumen maestro: %d %% (amplitud %s, %s dB)" % [percent,
			snappedf(Settings.volume_to_amplitude(percent), 0.001),
			snappedf(linear_to_db(maxf(Settings.volume_to_amplitude(percent), 0.0001)), 0.1)])


func _shift_1() -> void:
	_cycle_setting(Settings.WINDOW_MODE)


func _shift_2() -> void:
	_cycle_setting(Settings.WINDOW_SCALE)


func _shift_3() -> void:
	_cycle_setting(Settings.VSYNC)


func _shift_4() -> void:
	_cycle_setting(Settings.FPS_LIMIT)


func _shift_5() -> void:
	_cycle_setting(Settings.LANGUAGE)


func _shift_6() -> void:
	_change_master_volume(-10)


func _shift_7() -> void:
	_change_master_volume(10)


func _shift_8() -> void:
	_cycle_setting(Settings.AUTOSAVE_MINUTES)


func _shift_9() -> void:
	_cycle_setting(Settings.PARTICLES)


func _shift_0() -> void:
	_cycle_setting(Settings.EFFECTS)


func _shift_B() -> void:
	_cycle_setting(Settings.LOW_FPS_IN_BACKGROUND)


func _shift_K() -> void:
	_cycle_setting(Settings.KEEP_SCREEN_ON)


func _shift_R() -> void:
	Settings.reset_to_defaults()
	print("Ajustes restablecidos")
	_shift_I()


func _shift_I() -> void:
	for entry: Dictionary in Settings.SCHEMA:
		print("  %s = %s" % [entry["key"], Settings.get_value(entry["key"])])


func _shift_H() -> void:
	print("Shift+: 1 modo pantalla, 2 tamaño, 3 V-Sync, 4 FPS, 5 idioma, 6/7 volumen -/+, 8 autoguardado, "
			+ "9 partículas, 0 efectos, B FPS en segundo plano, K pantalla encendida, R restablecer, I imprimir")


func _test_settings() -> void:
	# La tabla: claves únicas y valores por defecto válidos
	var keys: Array[StringName] = []
	for entry: Dictionary in Settings.SCHEMA:
		var key: StringName = entry["key"]
		_expect("ajustes: clave única %s" % key, key in keys, false)
		keys.append(key)
		_expect("ajustes: valor por defecto válido de %s" % key,
				Settings.sanitize(key, Settings.get_default(key)), Settings.get_default(key))

	# Saneo de valores raros
	_expect("ajustes: volumen mayor a 100 se recorta", Settings.sanitize(Settings.MASTER_VOLUME, 150), 100)
	_expect("ajustes: volumen negativo se recorta", Settings.sanitize(Settings.MASTER_VOLUME, -5), 0)
	_expect("ajustes: volumen de texto usa el defecto", Settings.sanitize(Settings.MASTER_VOLUME, "alto"), 80)
	_expect("ajustes: idioma desconocido usa el del sistema",
			Settings.sanitize(Settings.LANGUAGE, "xx"), Settings.get_default(Settings.LANGUAGE))
	_expect("ajustes: opción inexistente usa el defecto", Settings.sanitize(Settings.FPS_LIMIT, 77), 60)
	_expect("ajustes: interruptor con texto usa el defecto", Settings.sanitize(Settings.VSYNC, "si"), true)
	var scale_options: Array[Dictionary] = Settings.get_options(Settings.WINDOW_SCALE)
	_expect("ajustes: tamaño enorme se recorta al mayor que cabe",
			Settings.sanitize(Settings.WINDOW_SCALE, 99), scale_options.back()["value"])

	# Curva del volumen
	_expect("ajustes: curva 100 % = 1", Settings.volume_to_amplitude(100), 1.0)
	_expect("ajustes: curva 80 % = 0.64", Settings.volume_to_amplitude(80), 0.64)
	_expect("ajustes: curva 0 % = 0", Settings.volume_to_amplitude(0), 0.0)

	# Canales de audio y volumen
	for bus_name: StringName in [Settings.BUS_MASTER, Settings.BUS_MUSIC, Settings.BUS_SFX]:
		_expect("ajustes: existe el canal %s" % bus_name, AudioServer.get_bus_index(bus_name) != -1, true)
	var music_bus: int = AudioServer.get_bus_index(Settings.BUS_MUSIC)
	var previous_music: int = Settings.get_value(Settings.MUSIC_VOLUME)
	Settings.set_value(Settings.MUSIC_VOLUME, 50)
	_expect("ajustes: el canal sigue la curva", AudioServer.get_bus_volume_db(music_bus), linear_to_db(0.25))
	Settings.set_value(Settings.MUSIC_VOLUME, 0)
	_expect("ajustes: volumen 0 silencia el canal", AudioServer.is_bus_mute(music_bus), true)
	Settings.set_value(Settings.MUSIC_VOLUME, previous_music)

	# Autoguardado
	var previous_autosave: int = Settings.get_value(Settings.AUTOSAVE_MINUTES)
	Settings.set_value(Settings.AUTOSAVE_MINUTES, 2)
	_expect("ajustes: autoguardado cada 2 min", SaveManager.autosave_seconds, 120.0)
	Settings.set_value(Settings.AUTOSAVE_MINUTES, 0)
	_expect("ajustes: solo guardado manual", SaveManager.autosave_seconds, 0.0)
	Settings.set_value(Settings.AUTOSAVE_MINUTES, previous_autosave)

	# Idioma
	var previous_language: String = Settings.get_value(Settings.LANGUAGE)
	Settings.set_value(Settings.LANGUAGE, "en")
	_expect("ajustes: cambia el idioma", TranslationServer.get_locale().begins_with("en"), true)
	Settings.set_value(Settings.LANGUAGE, previous_language)

	# Ciclar y archivo (con partículas, que no tienen efecto visible)
	var previous_particles: int = Settings.get_value(Settings.PARTICLES)
	Settings.cycle_value(Settings.PARTICLES)
	_expect("ajustes: ciclar cambia el valor", Settings.get_value(Settings.PARTICLES) != previous_particles, true)
	Settings.cycle_value(Settings.PARTICLES)
	Settings.cycle_value(Settings.PARTICLES)
	_expect("ajustes: ciclar da la vuelta", Settings.get_value(Settings.PARTICLES), previous_particles)
	var test_path: String = "user://settings_test.cfg"
	Settings.set_value(Settings.PARTICLES, Settings.ParticleLevel.NONE)
	Settings.save_to(test_path)
	Settings.set_value(Settings.PARTICLES, Settings.ParticleLevel.ALL)
	_expect("ajustes: el archivo se lee de vuelta", Settings.load_from(test_path), true)
	_expect("ajustes: el archivo recupera el valor", Settings.get_value(Settings.PARTICLES), Settings.ParticleLevel.NONE)
	DirAccess.remove_absolute(test_path)
	Settings.set_value(Settings.PARTICLES, previous_particles)
	
	

# Shift+F: mostrar u ocultar el contador de FPS.
func _shift_F() -> void:
	_cycle_setting(Settings.SHOW_FPS)

func _test_slot_totals() -> void:
	var test_slot: int = 99
	SaveManager.delete_slot(test_slot)
	SaveManager.save_slot(test_slot)
	var info: Dictionary = SaveManager.get_slot_info(test_slot)
	_expect("partidas: la ficha trae lo que tienes", info["currencies"].get("tacos", -1.0), GameState.tacos)
	_expect("partidas: la ficha trae el total ganado", info["lifetime"].get("tacos", -1.0), GameState.tacos_earned_total)
	SaveManager.delete_slot(test_slot)


func _test_fps_limit() -> void:
	_expect("fps: 0 (sin límite) ya no es válido", Settings.sanitize(Settings.FPS_LIMIT, 0), 60)
	var previous: int = Settings.get_value(Settings.FPS_LIMIT)
	for option: Dictionary in Settings.get_options(Settings.FPS_LIMIT):
		Settings.set_value(Settings.FPS_LIMIT, option["value"])
		_expect("fps: el motor respeta el límite %d" % option["value"], Engine.max_fps, option["value"])
	Settings.set_value(Settings.FPS_LIMIT, previous)




func _test_settings_screen() -> void:
	var screen := get_tree().current_scene.get_node_or_null("%SettingsScreen") as SettingsScreen
	if screen == null:
		_failures += 1
		push_error("FALLO ajustes: no se encuentra SettingsScreen (¿Access as Unique Name?)")
		return
	var rows: int = 0
	for list_name: String in ["%GeneralList", "%SoundList", "%DisplayList"]:
		rows += screen.get_node(list_name).get_child_count()
	_expect("ventana de ajustes: una fila por ajuste", rows, Settings.SCHEMA.size())
	screen.open()
	_expect("ventana de ajustes: se abre", screen.visible, true)

	var previous_volume: int = Settings.get_value(Settings.MASTER_VOLUME)
	var previous_vsync: bool = Settings.get_value(Settings.VSYNC)
	var previous_fps: int = Settings.get_value(Settings.FPS_LIMIT)

	# El control sigue al ajuste...
	var slider := screen.get_control(Settings.MASTER_VOLUME) as HSlider
	Settings.set_value(Settings.MASTER_VOLUME, 55)
	_expect("ventana de ajustes: el deslizador sigue al ajuste", slider.value, 55.0)
	# ...y el ajuste sigue al control.
	slider.value = 30.0
	_expect("ventana de ajustes: mover el deslizador cambia el ajuste", Settings.get_value(Settings.MASTER_VOLUME), 30)
	var check := screen.get_control(Settings.VSYNC) as CheckButton
	check.button_pressed = not previous_vsync
	_expect("ventana de ajustes: el interruptor cambia el ajuste", Settings.get_value(Settings.VSYNC), not previous_vsync)
	var fps_list := screen.get_control(Settings.FPS_LIMIT) as OptionButton
	fps_list.item_selected.emit(0)
	_expect("ventana de ajustes: elegir en la lista cambia el ajuste",
			Settings.get_value(Settings.FPS_LIMIT), Settings.get_options(Settings.FPS_LIMIT)[0]["value"])

	Settings.set_value(Settings.MASTER_VOLUME, previous_volume)
	Settings.set_value(Settings.VSYNC, previous_vsync)
	Settings.set_value(Settings.FPS_LIMIT, previous_fps)
	screen.close()
	_expect("ventana de ajustes: se cierra", screen.visible, false)
	



# --- Estadísticas ---
# Shift+S imprime las estadísticas (partida y globales) | Shift+Z borra las globales
# Las teclas de depuración (6, 7, C, T, E, R...) alteran las estadísticas: Shift+Z para limpiar.

func _shift_S() -> void:
	for scope: Stats.Scope in [Stats.Scope.GAME, Stats.Scope.GLOBAL]:
		print("--- Estadísticas %s ---" % ("de la partida" if scope == Stats.Scope.GAME else "globales"))
		for entry: Dictionary in Stats.get_entries(scope):
			var key: StringName = entry["key"]
			print("  %s: %s" % [key, Stats.format_value(key, Stats.get_value(key, scope))])


func _shift_Z() -> void:
	Stats.reset_global()
	print("Estadísticas globales borradas")


func _test_stats() -> void:
	# StatsStore: sumar, récords y saneo
	var keys: Array[StringName] = [&"a", &"b", &"c"]
	var store := StatsStore.new()
	store.add(&"a", 5.0)
	store.add(&"a", 2.5)
	_expect("stats: suma", store.get_value(&"a"), 7.5)
	store.add(&"a", -1.0)  # error esperado en rojo: "cantidad inválida"
	_expect("stats: una cantidad negativa no cambia nada", store.get_value(&"a"), 7.5)
	_expect("stats: récord nuevo", store.record_max(&"m", 3.0), true)
	_expect("stats: récord menor no cuenta", store.record_max(&"m", 2.0), false)
	_expect("stats: récord igual no cuenta", store.record_max(&"m", 3.0), false)
	_expect("stats: el récord se conserva", store.get_value(&"m"), 3.0)
	store.load_from({"values": {"a": -5.0, "b": "x", "c": 1.0e30, "zzz": 9.0}, "last_report_day": -3}, keys)
	_expect("stats: valor negativo se descarta", store.get_value(&"a"), 0.0)
	_expect("stats: valor de texto se descarta", store.get_value(&"b"), 0.0)
	_expect("stats: valor enorme se recorta", store.get_value(&"c"), StatsStore.MAX_VALUE)
	_expect("stats: clave desconocida se descarta", store.get_value(&"zzz"), 0.0)
	_expect("stats: último día negativo se descarta", store.last_report_day, 0)

	# Contar días terminados
	var counted := StatsStore.new()
	var report := DayReport.new()
	report.day = 5
	report.mode = DayCycle.Mode.ACTIVE
	report.tacos = 1000.0
	report.result = BonusManager.DayResult.EXCELLENT
	Stats._count_report(counted, report, 12.5, 3.0)
	report = DayReport.new()
	report.day = 6
	report.mode = DayCycle.Mode.ACTIVE
	report.tacos = 500.0
	report.result = BonusManager.DayResult.REGULAR
	Stats._count_report(counted, report, 1.0, 1.0)
	report = DayReport.new()
	report.day = 7
	report.mode = DayCycle.Mode.IDLE
	report.tacos = 2000.0
	Stats._count_report(counted, report, 20.0, 4.0)
	_expect("stats: días jugados", counted.get_value(Stats.DAYS_PLAYED), 3.0)
	_expect("stats: días en modo activo", counted.get_value(Stats.DAYS_ACTIVE), 2.0)
	_expect("stats: días en modo idle", counted.get_value(Stats.DAYS_IDLE), 1.0)
	_expect("stats: jornadas excelentes", counted.get_value(Stats.DAYS_EXCELLENT), 1.0)
	_expect("stats: jornadas normales", counted.get_value(Stats.DAYS_REGULAR), 1.0)
	_expect("stats: jornadas malas", counted.get_value(Stats.DAYS_BAD), 0.0)
	_expect("stats: mejor día en tacos", counted.get_value(Stats.BEST_DAY_TACOS), 2000.0)
	_expect("stats: mejor día, número", counted.get_value(Stats.BEST_DAY_NUMBER), 7.0)
	_expect("stats: mejor día, tacos por clic", counted.get_value(Stats.BEST_DAY_CLICK), 4.0)
	_expect("stats: mejor día, tacos por segundo", counted.get_value(Stats.BEST_DAY_TPS), 20.0)

	# La partida guarda y carga sin perder nada (misma partida, mismo fotograma)
	var snapshot: Dictionary = Stats.save_data()
	Stats.load_data(snapshot)
	for key: String in snapshot["values"]:
		_expect("stats: conserva %s" % key, Stats.game_stats.get_value(key), snapshot["values"][key])
	_expect("stats: conserva el último día contado", Stats.game_stats.last_report_day, snapshot["last_report_day"])
	_expect("stats: tiempo total no es negativo", Stats.get_value(Stats.TOTAL_SECONDS) >= 0.0, true)

	# Formato de los valores
	_expect("stats: formato de bono", Stats.format_value(Stats.MAX_STAR_BONUS, 1.5), "1.5x")
	_expect("stats: lo no logrado se ve como guion", Stats.format_value(Stats.BEST_DAY_NUMBER, 0.0), "-")
	_expect("stats: formato de duración", Stats.format_value(Stats.PLAYED_SECONDS, 12000.0), "3 h 20 min")
	_expect("stats: formato de conteo", Stats.format_value(Stats.CLICKS, 1234.0), NumberFormat.compact(1234.0))
	_expect("stats: duración en segundos", NumberFormat.duration(45.0), "45 s")
	_expect("stats: duración en minutos", NumberFormat.duration(720.0), "12 min")
	_expect("stats: duración en días", NumberFormat.duration(90000.0), "1 d 1 h")

	# Archivo seguro con respaldo (el que usan las estadísticas globales)
	var path: String = "user://stats_test.json"
	for suffix: String in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(path + suffix)
	var data: Dictionary = {"format_version": 1, "global": {"values": {"a": 1.0}}}
	_expect("stats: escribe el archivo", SaveManager.write_json_safely(path, data), "")
	SaveManager.write_json_safely(path, data)  # el segundo guardado deja el primero como respaldo
	var broken: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	broken.store_string("{ roto")
	broken.close()
	_expect("stats: archivo roto usa el respaldo", SaveManager.read_json_with_backup(path, "global").has("global"), true)
	_expect("stats: sin la clave requerida no es válido", SaveManager.read_json_with_backup(path, "otra").is_empty(), true)
	for suffix: String in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(path + suffix)

	# Borrar el hueco de pruebas no cuenta como partida borrada
	var emitted: Array[bool] = [false]
	var on_deleted: Callable = func(_slot: int) -> void: emitted[0] = true
	SaveManager.game_deleted.connect(on_deleted)
	SaveManager.save_slot(99)
	SaveManager.delete_slot(99)
	SaveManager.game_deleted.disconnect(on_deleted)
	_expect("stats: borrar el hueco de pruebas no cuenta", emitted[0], false)




func _test_stats_panel() -> void:
	var panel := get_tree().current_scene.get_node_or_null("%StatsPanel") as StatsPanel
	if panel == null:
		_failures += 1
		push_error("FALLO estadísticas: no se encuentra StatsPanel (¿Access as Unique Name?)")
		return
	var was_visible: bool = panel.visible
	panel.show()
	panel.set_scope(Stats.Scope.GAME)
	_expect("ventana de estadísticas: una fila por estadística", panel.get_row_count(), Stats.STATS.size())
	_expect("ventana de estadísticas: en Partida no se ven las globales", panel.is_row_shown(Stats.GAMES_CREATED), false)
	_expect("ventana de estadísticas: valor de la partida", panel.get_value_text(Stats.CLICKS),
			Stats.format_value(Stats.CLICKS, Stats.get_value(Stats.CLICKS)))
	panel.set_scope(Stats.Scope.GLOBAL)
	_expect("ventana de estadísticas: en Global se ven las globales", panel.is_row_shown(Stats.GAMES_CREATED), true)
	_expect("ventana de estadísticas: valor global", panel.get_value_text(Stats.CLICKS),
			Stats.format_value(Stats.CLICKS, Stats.get_value(Stats.CLICKS, Stats.Scope.GLOBAL)))
	panel.set_scope(Stats.Scope.GAME)
	panel.visible = was_visible



# Shift+P: monitores de rendimiento. Con el tiempo deben quedarse estables (si suben sin parar, hay fuga).
func _shift_P() -> void:
	print("FPS %d | proceso %.2f ms | memoria %.1f MB | video %.1f MB | objetos %d | nodos %d | huérfanos %d | recursos %d" % [
		Performance.get_monitor(Performance.TIME_FPS),
		Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
		Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
		Performance.get_monitor(Performance.OBJECT_COUNT),
		Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),
		Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)])




func _test_tutorial() -> void:
	for error: String in Tutorial.validate_steps():
		_failures += 1
		push_error("FALLO tutorial: %s" % error)
	var scene: Node = get_tree().current_scene
	if not scene.has_method("_tutorial_targets"):
		_failures += 1
		push_error("FALLO tutorial: main.gd no tiene _tutorial_targets()")
		return
	var targets: Dictionary = scene.call("_tutorial_targets")
	for id: StringName in Tutorial.TARGET_IDS:
		_expect("tutorial: main entrega la zona %s" % id, targets.get(id) is Control, true)
	var reveals: Dictionary = scene.call("_tutorial_reveals")
	for id: StringName in Tutorial.REVEAL_IDS:
		_expect("tutorial: main entrega lo que aparece: %s" % id, reveals.get(id) is Control, true)




# --- Registro de rendimiento: una línea por minuto en el Output y en user://logs/godot.log ---
const PERF_LOG_SECONDS: float = 60.0
var _perf_since_log: float = 0.0


func _process(delta: float) -> void:
	_perf_since_log += delta
	if _perf_since_log >= PERF_LOG_SECONDS:
		_perf_since_log = 0.0
		print("[%s] %s" % [NumberFormat.duration(Time.get_ticks_msec() / 1000.0), _perf_line()])


func _perf_line() -> String:
	return "FPS %d | proceso %.2f ms | dibujos %d | memoria %.1f MB | objetos %d | nodos %d" % [
		Performance.get_monitor(Performance.TIME_FPS),
		Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
		Performance.get_monitor(Performance.OBJECT_COUNT),
		Performance.get_monitor(Performance.OBJECT_NODE_COUNT)]
		


# Shift+N: mostrar el consejo del letrero aunque esté oculto (para probarlo).
func _shift_N() -> void:
	var shown: bool = Tips.show_tip(&"sign_change", null,
			{"kind": tr("TIP_BONUS_POPULARITY"), "bonus": "x1.4"}, true)
	print("Consejo mostrado: %s" % shown)


func _test_tips() -> void:
	for error: String in Tips.validate_tips():
		_failures += 1
		push_error("FALLO consejos: %s" % error)
	var previous: bool = Tips.is_hidden(&"sign_change")
	Tips.set_hidden(&"sign_change", true)
	_expect("consejos: se oculta", Tips.is_hidden(&"sign_change"), true)
	_expect("consejos: oculto no se muestra", Tips.show_tip(&"sign_change"), false)
	Tips.reset_hidden()
	_expect("consejos: restablecer los vuelve a mostrar", Tips.is_hidden(&"sign_change"), false)
	Tips.set_hidden(&"sign_change", previous)
