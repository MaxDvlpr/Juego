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
	var keycode: Key = (event as InputEventKey).keycode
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
