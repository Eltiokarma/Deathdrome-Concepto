extends GutTest
## Espera acelerada (RoundFastForward): con el jugador ya fuera de la ronda, el juego corre
## a `round.spectate_time_scale` hasta que la ronda se cierra; «jump» alterna la velocidad.

const DOMAIN := preload("res://levels/domain_01/penal_altiplano_sandbox.tscn")
const TICKS := 60

var sandbox: Node3D
var runner: Runner
var clock: RoundManager
var progress: RoundProgress
var fast: RoundFastForward
var factor: float


func before_each() -> void:
	MatchSetup.clear()
	_normal_speed()
	factor = Balance.get_f("round.spectate_time_scale")


func after_each() -> void:
	MatchSetup.clear()
	_normal_speed()


func test_round_runs_fast_once_the_player_escaped_and_normal_when_it_ends() -> void:
	await _load(true)
	assert_gt(factor, 1.0)
	_skip_to_play()
	fast.refresh()
	assert_false(fast.is_waiting(), "Con el jugador en la ronda no hay espera")
	assert_eq(Engine.time_scale, 1.0)
	assert_false(fast.hint.visible)
	_escape()
	fast.refresh()
	assert_true(fast.is_waiting())
	assert_eq(Engine.time_scale, factor, "Escapado: la ronda corre acelerada")
	assert_eq(Engine.physics_ticks_per_second, roundi(TICKS * factor))
	assert_true(fast.hint.visible)
	assert_string_contains(fast.hint.text, "ACELERADA ×%d" % roundi(factor))
	# En el bucle real: el reloj de la ronda corre ×factor y cada paso de física sigue
	# simulando 1/60 s, como a velocidad normal.
	var before: float = clock.seconds_left
	await wait_process_frames(30)
	assert_almost_eq(before - clock.seconds_left, 30.0 / TICKS * factor, 0.25)
	assert_almost_eq(sandbox.get_physics_process_delta_time(), 1.0 / TICKS, 0.0001)
	assert_true(clock.finish({"reason": "all_resolved"}))
	assert_eq(Engine.time_scale, 1.0, "Al cerrarse la ronda vuelve la velocidad normal")
	assert_eq(Engine.physics_ticks_per_second, TICKS)
	assert_false(fast.hint.visible)


func test_jump_toggles_speed_only_while_waiting_and_rearms_each_round() -> void:
	await _load(true)
	_skip_to_play()
	fast._unhandled_input(_jump_event())
	assert_true(fast.wanted, "Jugando, el salto es del Runner")
	_escape()
	fast.refresh()
	fast._unhandled_input(_jump_event())
	assert_false(fast.wanted)
	assert_eq(Engine.time_scale, 1.0, "El jugador elige mirar a velocidad normal")
	assert_true(fast.hint.visible, "El aviso sigue: explica cómo acelerar")
	assert_string_contains(fast.hint.text, "acelerar ×%d" % roundi(factor))
	fast._unhandled_input(_jump_event())
	assert_eq(Engine.time_scale, factor)
	fast._unhandled_input(_jump_event())
	assert_false(fast.wanted)
	clock.finish({"reason": "all_resolved"})
	sandbox.start_round(1)
	assert_true(fast.wanted, "Cada ronda empieza con la espera acelerada armada")
	assert_eq(Engine.time_scale, 1.0)


func test_player_without_lives_or_purged_also_waits_fast() -> void:
	await _load(true)
	_skip_to_play()
	var respawner: RoundRespawner = sandbox.get_node("RoundRespawner")
	var lives: int = Balance.get_i("round.lives_per_round")
	for life: int in range(lives):
		if life > 0:
			assert_true(respawner.respawn(runner, false))
		_destroy_player()
		fast.refresh()
		assert_eq(fast.is_waiting(), life == lives - 1, "Solo espera al perder la última vida")
	assert_eq(Engine.time_scale, factor)
	clock.finish({"reason": "all_resolved"})
	# En la Purga no se reaparece: caer ahí también es quedarse esperando.
	sandbox.start_round(1)
	_skip_to_play()
	clock.tick(clock.seconds_left + 0.001)
	assert_eq(clock.state, RoundManager.State.PURGE)
	fast.refresh()
	assert_eq(Engine.time_scale, 1.0, "Vivo en la Purga sigue jugando")
	_destroy_player()
	fast.refresh()
	assert_eq(Engine.time_scale, factor)


func test_without_a_menu_match_or_after_leaving_the_level_time_is_normal() -> void:
	await _load(false)
	sandbox.add_bots(7)
	sandbox.start_round(1)
	_skip_to_play()
	_escape()
	fast.refresh()
	assert_eq(Engine.time_scale, 1.0, "Sin partida del menú no se acelera nada")
	assert_false(fast.hint.visible)
	fast.watch(runner)
	assert_eq(Engine.time_scale, factor)
	sandbox.free()
	assert_eq(Engine.time_scale, 1.0, "Salir del nivel devuelve el reloj del motor")
	assert_eq(Engine.physics_ticks_per_second, TICKS)


func test_it_leaves_the_engine_clock_alone_until_it_has_to_speed_up() -> void:
	await _load(true)
	_skip_to_play()
	# Quien depura con otra escala (`--time-scale`) la conserva mientras juega y al volver.
	Engine.time_scale = 0.5
	await wait_process_frames(3)
	assert_eq(Engine.time_scale, 0.5, "Sin espera no toca el reloj del motor")
	_escape()
	fast.refresh()
	assert_eq(Engine.time_scale, 0.5 * factor)
	assert_eq(Engine.physics_ticks_per_second, roundi(TICKS * factor))
	clock.finish({"reason": "all_resolved"})
	assert_eq(Engine.time_scale, 0.5, "Vuelve a la escala que encontró")
	assert_eq(Engine.physics_ticks_per_second, TICKS)


func _normal_speed() -> void:
	Engine.time_scale = 1.0
	Engine.physics_ticks_per_second = TICKS


func _load(with_match: bool) -> void:
	if with_match:
		MatchSetup.request(&"chikchi")
	sandbox = add_child_autofree(DOMAIN.instantiate())
	await wait_physics_frames(4)
	runner = sandbox.get_node("Runner")
	clock = sandbox.get_node("RoundManager")
	progress = sandbox.get_node("RoundManager/RoundProgress")
	fast = sandbox.fast_forward


func _skip_to_play() -> void:
	clock.tick(Balance.get_f("round.intro_s") + Balance.get_f("round.countdown_s") + 0.001)
	assert_eq(clock.state, RoundManager.State.PLAYING, "La ronda está en juego")


func _jump_event() -> InputEventAction:
	var event := InputEventAction.new()
	event.action = "jump"
	event.pressed = true
	return event


## Fuera de la zona franca, donde el daño cuenta.
func _place_in_room(target: Runner, u: float) -> void:
	var point: Vector2 = sandbox.greybox.room_point(u, 120.0)
	target.reset_at(Vector3(point.x, 0.1, point.y), 0.0)


## Cuota cumplida con bajas atribuidas y escape publicado, como lo hace el portal.
func _escape() -> void:
	_place_in_room(runner, 0.0)
	for index: int in range(clock.quota):
		var prey: Runner = sandbox.director.bots[index]
		_place_in_room(prey, 12.0 + 8.0 * index)
		var hit := DamageInfo.new()
		hit.type = Enums.DamageType.BARRIER
		hit.source = runner
		hit.weapon_id = &"barrier"
		hit.amount = prey.health.current
		prey.health.apply(hit)
	assert_true(progress.has_quota(runner), "El jugador cumple la cuota")
	EventBus.runner_escaped.emit(runner, 42.0)


func _destroy_player() -> void:
	var hit := DamageInfo.new()
	hit.type = Enums.DamageType.PURGE
	hit.weapon_id = &"purge"
	hit.amount = runner.health.current
	runner.health.apply(hit)
	assert_true(runner.health.destroyed, "El jugador cae")
