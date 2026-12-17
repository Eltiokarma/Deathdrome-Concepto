extends GutTest
## docs/06 §5: capa F4 de depuración de bots y CSV de transiciones.

const SANDBOX := preload("res://levels/domain_01/penal_altiplano_sandbox.tscn")
const LOG_PATH := "user://test_bot_debug_ai.csv"

var sandbox: Node3D
var clock: RoundManager


func before_each() -> void:
	sandbox = add_child_autofree(SANDBOX.instantiate())
	clock = sandbox.get_node("RoundManager")
	await wait_physics_frames(2)


func after_each() -> void:
	if FileAccess.file_exists(LOG_PATH):
		DirAccess.remove_absolute(LOG_PATH)


func test_f4_toggles_overlay_with_one_label_per_bot() -> void:
	var bots: Array[Runner] = sandbox.add_bots(3)
	var overlay: BotDebugOverlay = sandbox.bot_debug
	overlay.log_path = LOG_PATH
	assert_false(overlay.shown, "Oculta por defecto")
	_press_f4()
	assert_true(overlay.shown)
	for bot: Runner in bots:
		var label: Label3D = overlay.label_for(bot)
		assert_not_null(label)
		assert_true(label.visible)
		assert_string_contains(label.text, (bot.controller as BotBrain).state_name())
	_press_f4()
	assert_false(overlay.shown)
	assert_false(overlay.label_for(bots[0]).visible)
	sandbox.add_bots(5)
	assert_eq(overlay.get_children().filter(func(node: Node) -> bool:
		return node is Label3D).size(), 5, "Una etiqueta por bot, sin duplicados")


func test_overlay_only_reads_game_state() -> void:
	var bots: Array[Runner] = sandbox.add_bots(2)
	_start_playing()
	await wait_physics_frames(30)
	var overlay: BotDebugOverlay = sandbox.bot_debug
	overlay.log_path = LOG_PATH
	var positions: Array[Vector3] = []
	var throttles: Array[float] = []
	for bot: Runner in bots:
		bot.set_physics_process(false)
		positions.append(bot.global_position)
		throttles.append(bot.last_input.throttle)
	var states: Array[String] = []
	for bot: Runner in bots:
		states.append((bot.controller as BotBrain).state_name())
	overlay.set_shown(true)
	await wait_frames(5)
	for index: int in range(bots.size()):
		var bot: Runner = bots[index]
		assert_eq(bot.global_position, positions[index])
		assert_eq(bot.last_input.throttle, throttles[index])
		assert_eq((bot.controller as BotBrain).state_name(), states[index])
		assert_string_contains(overlay.label_for(bot).text, states[index])


func test_csv_gets_one_row_per_transition_only_when_enabled() -> void:
	var bot: Runner = sandbox.add_bots(1)[0]
	var brain: BotBrain = bot.controller
	var overlay: BotDebugOverlay = sandbox.bot_debug
	overlay.log_path = LOG_PATH
	brain._set_state(BotBrain.State.HUNT)
	assert_false(FileAccess.file_exists(LOG_PATH), "Sin capa ni --bots-log no escribe")
	overlay.logging = true
	var before: int = brain.transitions.size()
	brain._set_state(BotBrain.State.SEEK_WEAPONS)
	brain._set_state(BotBrain.State.SEEK_WEAPONS)
	brain._set_state(BotBrain.State.COMBAT)
	assert_eq(brain.transitions.size() - before, 2)
	assert_eq(overlay.rows_written, 2, "Una fila por transición real")
	var lines: PackedStringArray = FileAccess.get_file_as_string(LOG_PATH).strip_edges().split(
			"\n")
	assert_eq(lines[0], BotDebugOverlay.CSV_HEADER)
	assert_eq(lines.size(), 3)
	var cells: PackedStringArray = lines[1].split(",")
	assert_eq(cells[0], bot.name)
	assert_eq(cells[1], str(bot.runner_id))
	assert_eq(cells[2], str(brain.difficulty))
	assert_eq(cells[4], "CAZAR")
	assert_eq(cells[5], "BUSCAR_ARMAS")
	assert_eq(lines[2].split(",")[5], "COMBATIR")


func _press_f4() -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_F4
	event.pressed = true
	sandbox._unhandled_input(event)


func _start_playing() -> void:
	sandbox.start_round(1)
	clock.tick(Balance.get_f("round.intro_s") + Balance.get_f("round.countdown_s"))
