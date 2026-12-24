extends GutTest
## PUR-064: pausa con «Reiniciar ronda», pantalla de fin de ronda y resumen del Dominio.
## Las rondas se resuelven por el camino normal (bajas con atribución, escape publicado en
## EventBus) y se cierran con `RoundManager.finish`, sin esperar a los bots.

const DOMAIN := preload("res://levels/domain_01/penal_altiplano_sandbox.tscn")
const DRIVING := preload("res://levels/_test/driving_sandbox.tscn")
const ESCAPE_TIME_LEFT_S := 42.0

var sandbox: Node3D
var runner: Runner
var clock: RoundManager
var progress: RoundProgress
var score: RoundScore
var flow: MatchFlow
var results: MatchResultsScreen
var pause: PauseMenu


func before_each() -> void:
	MatchSetup.clear()
	GameState.reset()


func after_each() -> void:
	MatchSetup.clear()
	get_tree().paused = false


func _load(with_match: bool) -> void:
	if with_match:
		MatchSetup.request(&"chikchi")
	sandbox = add_child_autofree(DOMAIN.instantiate())
	await wait_physics_frames(4)
	runner = sandbox.get_node("Runner")
	clock = sandbox.get_node("RoundManager")
	progress = sandbox.get_node("RoundManager/RoundProgress")
	score = sandbox.get_node("RoundManager/RoundProgress/RoundScore")
	flow = sandbox.flow
	results = sandbox.results
	pause = sandbox.get_node("PauseMenu")


func _pause_event() -> InputEventAction:
	var event := InputEventAction.new()
	event.action = "pause"
	event.pressed = true
	return event


func _skip_to_play() -> void:
	clock.tick(Balance.get_f("round.intro_s") + Balance.get_f("round.countdown_s") + 0.001)
	assert_eq(clock.state, RoundManager.State.PLAYING, "La ronda está en juego")


## Fuera de la zona franca, donde el daño cuenta.
func _place_in_room(target: Runner, u: float) -> void:
	var point: Vector2 = sandbox.greybox.room_point(u, 120.0)
	target.reset_at(Vector3(point.x, 0.1, point.y), 0.0)


func _player_kills(count: int) -> void:
	_place_in_room(runner, 0.0)
	for index: int in range(count):
		var prey: Runner = sandbox.director.bots[index]
		_place_in_room(prey, 12.0 + 8.0 * index)
		var hit := DamageInfo.new()
		hit.type = Enums.DamageType.BARRIER
		hit.source = runner
		hit.weapon_id = &"barrier"
		hit.amount = prey.health.current
		prey.health.apply(hit)
	assert_eq(progress.kills_for(runner), count, "Bajas atribuidas al jugador")


func _purge_player() -> void:
	var hit := DamageInfo.new()
	hit.type = Enums.DamageType.PURGE
	hit.weapon_id = &"purge"
	hit.amount = runner.health.current
	runner.health.apply(hit)
	assert_true(runner.health.destroyed, "El jugador cae")


## Ronda superada: cuota cumplida, escape publicado y cierre de la ronda.
func _clear_round() -> void:
	_skip_to_play()
	_player_kills(clock.quota)
	EventBus.runner_escaped.emit(runner, ESCAPE_TIME_LEFT_S)
	assert_true(clock.finish({"reason": "all_resolved"}), "La ronda termina")


func test_pause_stops_the_tree_and_continue_resumes_it() -> void:
	await _load(true)
	_skip_to_play()
	await wait_physics_frames(3)
	sandbox._unhandled_input(_pause_event())
	assert_true(get_tree().paused, "La acción `pause` detiene el árbol")
	var frozen: float = clock.seconds_left
	await wait_physics_frames(10)
	assert_eq(clock.seconds_left, frozen, "El reloj de la ronda no corre en pausa")
	assert_true(pause.panel.visible, "Menú de pausa visible")
	assert_true(pause.resume_button.has_focus(), "Foco en Continuar")
	assert_true(pause.restart_button.visible, "Con ronda en curso se ofrece reiniciarla")
	pause.resume_button.pressed.emit()
	assert_false(get_tree().paused, "Continuar reanuda")
	await wait_physics_frames(10)
	assert_lt(clock.seconds_left, frozen, "El reloj vuelve a correr")
	assert_false(pause.panel.visible)
	assert_eq(clock.state, RoundManager.State.PLAYING, "La ronda sigue donde estaba")


func test_restart_round_from_pause_replays_the_same_round() -> void:
	await _load(true)
	_skip_to_play()
	clock.tick(30.0)
	_player_kills(1)
	sandbox._unhandled_input(_pause_event())
	await wait_process_frames(2)
	pause.restart_button.pressed.emit()
	assert_false(get_tree().paused, "Reiniciar quita la pausa")
	assert_eq(clock.state, RoundManager.State.INTRO, "La ronda vuelve a su intro")
	assert_eq(clock.round_index, 1, "Es la misma ronda")
	assert_eq(clock.seconds_left, Balance.get_f("round.duration_s"), "Reloj completo")
	assert_eq(progress.kills_for(runner), 0, "Las bajas de la ronda se pierden")
	assert_false(results.is_open(), "Reiniciar no es un fin de ronda")
	await wait_process_frames(2)
	assert_false(pause.panel.visible)


func test_restart_is_not_offered_without_a_round() -> void:
	await _load(false)
	sandbox._unhandled_input(_pause_event())
	await wait_process_frames(2)
	assert_true(pause.panel.visible)
	assert_false(pause.restart_button.visible, "Sin ronda empezada no hay qué reiniciar")
	get_tree().paused = false
	sandbox.free()
	var driving: Node3D = add_child_autofree(DRIVING.instantiate())
	get_tree().paused = true
	await wait_process_frames(2)
	assert_false(driving.get_node("PauseMenu").restart_button.visible, "Banco sin rondas")


func test_cleared_round_shows_summary_and_next_round_button() -> void:
	await _load(true)
	var before: int = score.points_for(runner)
	_clear_round()
	assert_true(results.is_open(), "Pantalla de fin de ronda")
	assert_eq(results.mode, MatchResultsScreen.Mode.ROUND)
	assert_eq(results.title_label.text, "ESCAPASTE POR EL PORTAL")
	var earned: int = score.points_for(runner) - before
	assert_gt(earned, 0, "La ronda dio puntos")
	assert_has(results.stat_texts, "BAJAS %d / %d" % [clock.quota, clock.quota])
	assert_has(results.stat_texts, "TIEMPO RESTANTE 00:42")
	assert_has(results.stat_texts, "PUNTAJE DE LA RONDA %d" % earned)
	assert_eq(results.row_texts.size(), 8, "Una fila por Runner de la ronda")
	var name: String = runner.stats.display_name
	assert_eq(results.row_texts[0], "%s · TÚ   %d/%d   ESCAPÓ   %d" % [name, clock.quota,
			clock.quota, earned], "El jugador encabeza la tabla con sus datos")
	assert_eq(results.primary_button.text, "Siguiente ronda")
	await wait_process_frames(2)
	assert_true(results.primary_button.has_focus(), "Foco en el botón principal")
	sandbox._unhandled_input(_pause_event())
	assert_false(get_tree().paused, "La pantalla de fin de ronda no se pausa")
	results.primary_button.pressed.emit()
	assert_false(results.is_open(), "La pantalla se cierra")
	assert_eq(clock.round_index, 2, "Empieza la ronda siguiente")
	assert_eq(clock.state, RoundManager.State.INTRO)


func test_purged_round_must_be_retried() -> void:
	await _load(true)
	_skip_to_play()
	_purge_player()
	clock.finish({"reason": "all_resolved"})
	assert_eq(results.title_label.text, "TE ALCANZÓ LA PURGA")
	assert_eq(results.primary_button.text, "Reintentar ronda")
	assert_string_contains(results.row_texts[-1], "PURGADO")
	results.primary_button.pressed.emit()
	assert_eq(clock.round_index, 1, "Sin escapar no se avanza")
	assert_eq(clock.state, RoundManager.State.INTRO)
	assert_eq(flow.domain_summary().rounds_cleared, 0, "La ronda fallida no cuenta")


func test_player_without_lives_reads_as_eliminated() -> void:
	await _load(true)
	_skip_to_play()
	var respawner: RoundRespawner = sandbox.get_node("RoundRespawner")
	for life: int in range(Balance.get_i("round.lives_per_round")):
		if life > 0:
			assert_true(respawner.respawn(runner, false))
		_purge_player()
	assert_true(progress.is_eliminated(runner))
	clock.finish({"reason": "all_resolved"})
	assert_eq(results.title_label.text, "ELIMINADO · SIN VIDAS")
	assert_eq(results.primary_button.text, "Reintentar ronda")


func test_quit_from_round_summary_returns_to_main_menu() -> void:
	await _load(true)
	_clear_round()
	results.menu_button.pressed.emit()
	await wait_process_frames(3)
	var current: Node = get_tree().current_scene
	assert_true(current is MainMenu, "La escena actual es el menú principal")
	if current != null:
		current.free()
	get_tree().current_scene = null


func test_third_round_leads_to_domain_summary_and_main_menu() -> void:
	await _load(true)
	var earned: Array[int] = []
	for index: int in range(1, MatchFlow.ROUNDS_PER_DOMAIN + 1):
		assert_eq(clock.round_index, index)
		var before: int = score.points_for(runner)
		_clear_round()
		earned.append(score.points_for(runner) - before)
		if index < MatchFlow.ROUNDS_PER_DOMAIN:
			assert_eq(results.primary_button.text, "Siguiente ronda")
			results.primary_button.pressed.emit()
	assert_eq(results.primary_button.text, "Resumen del Dominio")
	results.primary_button.pressed.emit()
	assert_eq(results.mode, MatchResultsScreen.Mode.DOMAIN, "Resumen del Dominio")
	assert_eq(clock.state, RoundManager.State.RESULTS, "No empieza otra ronda")
	assert_eq(results.title_label.text, "DOMINIO COMPLETADO")
	var total: int = earned[0] + earned[1] + earned[2]
	assert_has(results.stat_texts, "PUNTAJE TOTAL %d" % total)
	assert_has(results.stat_texts, "PUESTO 1 de 8")
	assert_has(results.stat_texts, "CONTRASEÑA DEL DOMINIO 2 %s" % DomainPassword.encode(
			2, Balance.get_i("campaign.start_credits")))
	assert_eq(results.row_texts.size(), 8, "Tabla final con todos los Runners")
	assert_eq(results.row_texts[0], "%s · TÚ   %d   %d   %d   %d" % [
			runner.stats.display_name, earned[0], earned[1], earned[2], total])
	assert_null(results.menu_button, "Solo queda volver al menú")
	assert_eq(results.primary_button.text, "Volver al menú principal")
	results.primary_button.pressed.emit()
	await wait_process_frames(3)
	var current: Node = get_tree().current_scene
	assert_true(current is MainMenu, "La escena actual es el menú principal")
	if current != null:
		current.free()
	get_tree().current_scene = null


func test_last_domain_gives_no_password() -> void:
	await _load(true)
	var summary: Dictionary = flow.domain_summary()
	assert_false(summary.password.is_empty())
	clock.domain_id = RoundManager.DOMAINS
	summary = flow.domain_summary()
	assert_eq(summary.password, "", "Tras el último Dominio no hay a dónde ir")
	results.show_domain(summary)
	for line: String in results.stat_texts:
		assert_false(line.contains("CONTRASEÑA"), line)


func test_round_without_human_match_shows_nothing() -> void:
	await _load(false)
	sandbox.add_bots(7)
	sandbox.start_round(1)
	_skip_to_play()
	clock.finish({"reason": "all_resolved"})
	await wait_process_frames(2)
	assert_false(flow.active, "Sin encargo del menú no hay partida con jugador")
	assert_false(results.is_open(), "Sin jugador no se muestra el fin de ronda")
	assert_true(flow.last_round.is_empty())
	assert_false(get_tree().paused, "Ni se detiene nada")
	sandbox.start_round(2)
	assert_eq(clock.round_index, 2, "El banco sigue encadenando rondas por su cuenta")
