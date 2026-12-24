extends GutTest
## Cámara de la espera (MatchSpectator): sigue de cerca a un bot para que la ronda se vea y
## se oiga. La vista general quedaba fuera del alcance de los sonidos del mundo.

const DOMAIN := preload("res://levels/domain_01/penal_altiplano_sandbox.tscn")

var sandbox: Node3D
var runner: Runner
var clock: RoundManager
var spectator: MatchSpectator


func before_each() -> void:
	MatchSetup.clear()
	Engine.time_scale = 1.0
	Engine.physics_ticks_per_second = 60


func after_each() -> void:
	MatchSetup.clear()
	Engine.time_scale = 1.0
	Engine.physics_ticks_per_second = 60


func test_waiting_follows_a_bot_within_earshot() -> void:
	await _load(true)
	assert_false(spectator.watching)
	assert_false(spectator.camera.current, "Jugando manda la cámara del Runner")
	_escape()
	await wait_process_frames(20)
	assert_true(spectator.watching)
	assert_true(spectator.camera.current)
	var followed: Runner = spectator.camera.followed
	assert_true(followed in sandbox.director.bots)
	assert_lt(spectator.camera.global_position.distance_to(followed.global_position), 25.0)
	assert_string_contains(sandbox.fast_forward.hint.text, followed.stats.display_name.to_upper())
	assert_false(spectator.camera._label.visible, "Sin rótulo de depuración")
	for ceiling: Node3D in get_tree().get_nodes_in_group(&"greybox_ceiling"):
		if sandbox.is_ancestor_of(ceiling):
			assert_false(ceiling.visible, "Los techos no tapan la cámara")
			break


## Lo que fallaba: a ×4 el sonido de la pelea salía, pero lejos de quien escucha.
func test_the_fight_of_the_followed_bot_reaches_the_listener() -> void:
	await _load(true)
	_escape()
	await wait_process_frames(20)
	assert_gt(Engine.time_scale, 1.0, "La espera corre acelerada")
	var followed: Runner = spectator.camera.followed
	var ear: Vector3 = get_viewport().get_camera_3d().global_position
	var director: AudioDirector = GameAudio
	director._fast_gaps.clear()
	var voice: AudioStreamPlayer3D = director.play_at(SfxSynth.MISSILE_LAUNCH,
			followed.global_position)
	assert_not_null(voice)
	assert_lt(ear.distance_to(voice.global_position), voice.max_distance * 0.5,
			"El disparo del bot seguido queda bien dentro del alcance")


func test_a_round_that_closes_shows_the_overview_and_the_next_one_the_player() -> void:
	await _load(true)
	_escape()
	await wait_process_frames(5)
	clock.finish({"reason": "all_resolved"})
	await wait_process_frames(3)
	assert_false(spectator.watching)
	assert_true(sandbox.overview.current, "Los resultados van sobre la vista general")
	assert_null(sandbox.fast_forward.watched)
	sandbox.start_round(1)
	await wait_process_frames(3)
	assert_true(runner.is_ancestor_of(get_viewport().get_camera_3d()))


func test_a_player_without_lives_sees_the_explosion_first() -> void:
	await _load(true)
	_skip_to_play()
	clock.tick(clock.seconds_left + 0.001)
	assert_eq(clock.state, RoundManager.State.PURGE)
	spectator.set_process(false)
	_damage(runner, null)
	spectator.refresh(MatchSpectator.DEATH_VIEW_S * 0.5)
	assert_false(spectator.watching, "Primero, su propia explosión")
	spectator.refresh(MatchSpectator.DEATH_VIEW_S * 0.6)
	assert_true(spectator.watching)


func test_camera_lingers_on_a_destroyed_bot_and_then_moves_on() -> void:
	await _load(true)
	_escape()
	await wait_process_frames(5)
	var camera: BotsPreviewCamera = spectator.camera
	camera.set_physics_process(false)
	var fallen: Runner = camera.followed
	_place_in_room(fallen, 20.0)
	camera._physics_process(0.01)
	fallen = camera.followed
	_damage(fallen, null)
	assert_true(fallen.health.destroyed)
	camera._physics_process(0.01)
	assert_eq(camera.followed, fallen, "Se queda a ver la explosión")
	# El tiempo de los planos es el de quien mira: a ×4 hace falta ×4 de tiempo de juego.
	camera._physics_process(MatchSpectator.LINGER_S * 0.9)
	assert_eq(camera.followed, fallen)
	camera._physics_process(MatchSpectator.LINGER_S * Engine.time_scale)
	camera._physics_process(0.01)
	assert_ne(camera.followed, fallen, "Y pasa a otro bot vivo")
	assert_true(camera._valid(camera.followed))


func test_benches_without_a_menu_match_keep_their_overview() -> void:
	await _load(false)
	sandbox.add_bots(7)
	sandbox.start_round(1)
	_skip_to_play()
	EventBus.runner_escaped.emit(runner, 42.0)
	await wait_process_frames(5)
	assert_false(spectator.watching)
	assert_true(sandbox.overview.current)


func _load(with_match: bool) -> void:
	if with_match:
		MatchSetup.request(&"chikchi")
	sandbox = add_child_autofree(DOMAIN.instantiate())
	await wait_physics_frames(4)
	runner = sandbox.get_node("Runner")
	clock = sandbox.get_node("RoundManager")
	spectator = sandbox.spectator


func _skip_to_play() -> void:
	clock.tick(Balance.get_f("round.intro_s") + Balance.get_f("round.countdown_s") + 0.001)


func _place_in_room(target: Runner, u: float) -> void:
	var point: Vector2 = sandbox.greybox.room_point(u, 120.0)
	target.reset_at(Vector3(point.x, 0.1, point.y), 0.0)


func _damage(victim: Runner, source: Runner) -> void:
	var hit := DamageInfo.new()
	hit.type = Enums.DamageType.BARRIER if source != null else Enums.DamageType.PURGE
	hit.source = source
	hit.weapon_id = &"barrier" if source != null else &"purge"
	hit.amount = victim.health.current
	victim.health.apply(hit)


## Cuota cumplida y escape publicado, como lo hace el portal.
func _escape() -> void:
	_skip_to_play()
	_place_in_room(runner, 0.0)
	for index: int in range(clock.quota):
		var prey: Runner = sandbox.director.bots[index]
		_place_in_room(prey, 12.0 + 8.0 * index)
		_damage(prey, runner)
	EventBus.runner_escaped.emit(runner, 42.0)
