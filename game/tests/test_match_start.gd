extends GutTest
## PUR-063 (primera parte): el Dominio 1 atiende el encargo del menú y los bancos vuelven a él.

const DOMAIN := preload("res://levels/domain_01/penal_altiplano_sandbox.tscn")
const DRIVING := preload("res://levels/_test/driving_sandbox.tscn")
const WEAPONS := preload("res://levels/_test/weapons_sandbox.tscn")


func before_each() -> void:
	MatchSetup.clear()


func after_each() -> void:
	MatchSetup.clear()
	get_tree().paused = false


func _pause_event() -> InputEventAction:
	var event := InputEventAction.new()
	event.action = "pause"
	event.pressed = true
	return event


func test_pending_setup_starts_round_one_with_chosen_runner_and_seven_bots() -> void:
	MatchSetup.request(&"chikchi")
	var sandbox: Node3D = add_child_autofree(DOMAIN.instantiate())
	assert_false(MatchSetup.pending, "El encargo se consume al cargar")
	var runner: Runner = sandbox.get_node("Runner")
	assert_eq(runner.runner_id, &"chikchi", "El jugador lleva el Runner elegido")
	assert_eq(runner.stats.max_integrity, Balance.runner(&"chikchi").max_integrity)
	assert_eq(runner.current_integrity, runner.stats.max_integrity)
	await wait_physics_frames(4)
	assert_not_null(sandbox.director, "Hay director de bots")
	assert_eq(sandbox.director.bots.size(), 7, "Siete bots")
	var used: Array[StringName] = []
	for bot: Runner in sandbox.director.bots:
		assert_true(bot.controller is BotBrain)
		assert_ne(bot.runner_id, &"chikchi", "Ningún bot repite el Runner del jugador")
		assert_does_not_have(used, bot.runner_id, "Ni se repiten entre ellos")
		used.append(bot.runner_id)
	var clock: RoundManager = sandbox.get_node("RoundManager")
	assert_ne(clock.state, RoundManager.State.LOADING, "La ronda empezó")
	assert_eq(clock.round_index, 1)
	assert_eq(clock.domain_id, 1)
	assert_not_null(runner.controller, "El jugador conserva el control")
	assert_eq(sandbox.get_node("RoundManager/RoundProgress").participants().size(), 8)


func test_without_setup_domain_behaves_as_before() -> void:
	var sandbox: Node3D = add_child_autofree(DOMAIN.instantiate())
	await wait_physics_frames(4)
	var runner: Runner = sandbox.get_node("Runner")
	assert_eq(runner.runner_id, &"amaru", "Runner por defecto de la escena")
	assert_null(sandbox.director, "Sin bots")
	assert_eq(sandbox.get_node("RoundManager").state, RoundManager.State.LOADING, "Sin ronda")
	assert_eq(get_tree().get_nodes_in_group("runners").size(), 1)
	assert_false(sandbox.get_node("PauseMenu").panel.visible, "Panel de pausa oculto")


func test_second_load_after_a_match_is_a_plain_sandbox() -> void:
	MatchSetup.request(&"puma")
	var first: Node3D = add_child_autofree(DOMAIN.instantiate())
	await wait_physics_frames(4)
	assert_eq(first.director.bots.size(), 7)
	first.free()
	var second: Node3D = add_child_autofree(DOMAIN.instantiate())
	await wait_physics_frames(4)
	assert_null(second.director, "El encargo no se repite")
	assert_eq(second.get_node("Runner").runner_id, &"amaru")


func test_pause_panel_follows_pause_in_every_sandbox() -> void:
	for scene: PackedScene in [DOMAIN, DRIVING, WEAPONS]:
		var sandbox: Node3D = add_child_autofree(scene.instantiate())
		await wait_process_frames(2)
		var pause: PauseMenu = sandbox.get_node("PauseMenu")
		assert_false(pause.panel.visible, "%s: oculto en juego" % sandbox.name)
		sandbox._unhandled_input(_pause_event())
		assert_true(get_tree().paused, "%s: Esc pausa" % sandbox.name)
		await wait_process_frames(2)
		assert_true(pause.panel.visible, "%s: panel visible en pausa" % sandbox.name)
		assert_true(pause.resume_button.has_focus(), "%s: foco en Continuar" % sandbox.name)
		sandbox._unhandled_input(_pause_event())
		await wait_process_frames(2)
		assert_false(get_tree().paused, "%s: Esc reanuda" % sandbox.name)
		assert_false(pause.panel.visible)
		assert_false(pause.resume_button.has_focus(), "%s: sin foco al reanudar" % sandbox.name)
		sandbox.free()


func test_continue_button_resumes() -> void:
	var sandbox: Node3D = add_child_autofree(DRIVING.instantiate())
	var pause: PauseMenu = sandbox.get_node("PauseMenu")
	get_tree().paused = true
	await wait_process_frames(2)
	pause.resume_button.pressed.emit()
	await wait_process_frames(2)
	assert_false(get_tree().paused)
	assert_false(pause.panel.visible)


func test_quit_to_menu_unpauses_and_loads_main_menu() -> void:
	var sandbox: Node3D = add_child_autofree(DRIVING.instantiate())
	var pause: PauseMenu = sandbox.get_node("PauseMenu")
	get_tree().paused = true
	await wait_process_frames(2)
	pause.menu_button.pressed.emit()
	assert_false(get_tree().paused, "Salir al menú quita la pausa")
	await wait_process_frames(3)
	var current: Node = get_tree().current_scene
	assert_true(current is MainMenu, "La escena actual es el menú principal")
	if current != null:
		current.free()
	get_tree().current_scene = null
