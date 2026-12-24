extends GutTest
## PUR-063 (primera parte): menú principal, selección de Runner y encargo de partida.

const MENU := preload("res://ui/menus/main_menu.tscn")

var menu: MainMenu


func before_each() -> void:
	MatchSetup.clear()
	menu = add_child_autofree(MENU.instantiate())
	await wait_process_frames(2)


func after_each() -> void:
	MatchSetup.clear()
	get_tree().paused = false


func _press(action: String) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	Input.parse_input_event(event)
	await wait_process_frames(2)
	var release := InputEventAction.new()
	release.action = action
	Input.parse_input_event(release)
	await wait_process_frames(1)


func test_main_scene_is_the_menu() -> void:
	assert_eq(ProjectSettings.get_setting("application/run/main_scene"),
			"res://ui/menus/main_menu.tscn")


func test_menu_loads_with_options_and_initial_focus() -> void:
	var texts: Array[String] = []
	for button: Button in menu.buttons:
		texts.append(button.text)
	assert_eq(texts, ["Jugar · Dominio 1: Penal Altiplano", "Contraseña",
			"Práctica de conducción", "Práctica de armas", "Opciones", "Salir"])
	assert_true(menu.play_button.has_focus(), "El foco inicial está en Jugar")
	assert_true(menu.main.visible)
	assert_false(menu.select.visible)
	for path: String in [MainMenu.DOMAIN_SCENE, MainMenu.DRIVING_SCENE, MainMenu.WEAPONS_SCENE]:
		assert_true(ResourceLoader.exists(path), path)


func test_focus_moves_with_actions_and_wraps() -> void:
	await _press("ui_down")
	assert_true(menu.buttons[1].has_focus(), "Abajo baja una opción")
	await _press("ui_up")
	await _press("ui_up")
	assert_true(menu.quit_button.has_focus(), "Arriba desde la primera salta a la última")
	await _press("ui_down")
	assert_true(menu.play_button.has_focus())
	await _press("ui_cancel")
	assert_true(menu.quit_button.has_focus(), "Cancelar apunta a Salir sin cerrar")


func test_accept_opens_runner_select_and_cancel_returns() -> void:
	await _press("ui_accept")
	assert_true(menu.select.visible, "Aceptar en Jugar abre la selección")
	assert_false(menu.main.visible)
	assert_true(menu.select.go_button.has_focus())
	await _press("ui_cancel")
	assert_false(menu.select.visible, "Cancelar vuelve al menú")
	assert_true(menu.main.visible)
	assert_true(menu.play_button.has_focus())
	assert_false(MatchSetup.pending)


func test_select_walks_every_runner_and_shows_its_stats() -> void:
	menu.open_runner_select()
	var select: RunnerSelect = menu.select
	var ids: Array[StringName] = Balance.runner_ids()
	var seen: Array[StringName] = []
	for _index: int in range(ids.size()):
		var id: StringName = select.current_id()
		var stats: RunnerStats = Balance.runner(id)
		var card: Dictionary = Balance.runner_card(id)
		seen.append(id)
		assert_eq(select.name_label.text, stats.display_name.to_upper())
		assert_string_contains(select.meaning_label.text, card.meaning)
		var total: int = 0
		for stat: String in BalanceCatalog.STAT_NAMES:
			assert_eq(select.shown_points(stat), int(card[stat]), "%s.%s" % [id, stat])
			total += select.shown_points(stat)
		assert_eq(total, 12, "Las barras suman los 12 puntos del Runner")
		assert_string_contains(select.detail_label.text, "%.0f PI" % stats.max_integrity)
		assert_eq(select.model.get_meta(&"runner_id"), id, "La vista lleva la silueta de %s" % id)
		assert_eq(select.model.get_meta(&"color"), stats.color)
		assert_not_null(select.model.get_node_or_null(RunnerModel.MESH_NODE))
		await _press("ui_right")
	assert_eq(seen, ids, "Derecha recorre runners.json en orden")
	assert_eq(select.current_id(), ids[0], "Y da la vuelta")
	await _press("ui_left")
	assert_eq(select.current_id(), ids[-1], "Izquierda retrocede")


func test_runner_view_spins_without_game_logic() -> void:
	menu.open_runner_select()
	var select: RunnerSelect = menu.select
	var before: float = select.pivot.rotation.y
	await wait_process_frames(5)
	assert_ne(select.pivot.rotation.y, before, "El modelo gira")
	assert_false(select.model is Runner, "Solo el modelo visual")
	assert_eq(get_tree().get_nodes_in_group("runners").size(), 0, "Ningún Runner en juego")
	assert_true(select.model.get_viewport() is SubViewport)


func test_accept_leaves_pending_setup_and_changes_to_domain() -> void:
	menu.open_runner_select()
	await _press("ui_right")
	await _press("ui_right")
	var chosen: StringName = menu.select.current_id()
	assert_true(menu.select.go_button.has_focus(), "Aceptar pulsa ¡VAMOS!")
	menu.select.go_button.pressed.emit()
	assert_true(MatchSetup.pending, "Aceptar deja el encargo pendiente")
	assert_eq(MatchSetup.runner_id, chosen)
	assert_eq(MatchSetup.runner_id, Balance.runner_ids()[2])
	assert_eq(MatchSetup.bot_count, 7)
	await wait_process_frames(3)
	var current: Node = get_tree().current_scene
	assert_not_null(current, "Hay escena nueva")
	if current == null:
		return
	assert_eq(current.scene_file_path, MainMenu.DOMAIN_SCENE)
	# De punta a punta: la escena cargada atiende el encargo del menú.
	await wait_physics_frames(4)
	assert_false(MatchSetup.pending, "El Dominio consume el encargo")
	assert_eq((current.get_node("Runner") as Runner).runner_id, chosen)
	assert_eq(current.director.bots.size(), 7)
	assert_ne(current.get_node("RoundManager").state, RoundManager.State.LOADING)
	current.free()
	get_tree().current_scene = null


func test_match_setup_is_consumed_once() -> void:
	assert_false(MatchSetup.consume(), "Sin encargo no hay nada que consumir")
	MatchSetup.request(&"wikuna", 3)
	assert_true(MatchSetup.consume())
	assert_false(MatchSetup.pending)
	assert_false(MatchSetup.consume())
	assert_eq(MatchSetup.runner_id, &"wikuna", "Recuerda el último Runner")
	assert_eq(MatchSetup.bot_count, 3)


func test_options_never_reach_the_key_hint() -> void:
	var hint: Label = menu.main.get_child(menu.main.get_child_count() - 1)
	assert_lt(menu.quit_button.get_global_rect().end.y, hint.get_global_rect().position.y)
