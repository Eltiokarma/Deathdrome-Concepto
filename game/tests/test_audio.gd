extends GutTest
## PUR-073: director de audio (AudioDirector). La síntesis se prueba en test_sfx_synth.gd.

const RUNNER := preload("res://entities/runner/runner.tscn")
const STEP := 1.0 / 60.0

var arena: Node3D
var director: AudioDirector
var player: Runner
var rival: Runner


func before_each() -> void:
	arena = add_child_autofree(Node3D.new())
	player = RUNNER.instantiate()
	rival = RUNNER.instantiate()
	arena.add_child(player)
	arena.add_child(rival)
	for runner: Runner in [player, rival]:
		runner.controller = null
		runner.set_physics_process(false)
		runner.get_node("RunnerCamera").set_physics_process(false)
	player.reset_at(Vector3.ZERO)
	rival.reset_at(Vector3(0, 0, -8))
	director = AudioDirector.new()
	director.player = player
	arena.add_child(director)
	# Las pruebas avanzan el director a mano para no depender del reloj del motor.
	director.set_process(false)


func after_each() -> void:
	Engine.time_scale = 1.0


func test_each_signal_creates_a_voice() -> void:
	var cases: Array[Callable] = [
		func() -> void: EventBus.secondary_fired.emit(rival, &"missile"),
		func() -> void: EventBus.secondary_fired.emit(rival, &"shockwave"),
		func() -> void: EventBus.shockwave_canceled.emit(rival),
		func() -> void: EventBus.runner_destroyed.emit(rival, player, &"laser"),
		func() -> void: EventBus.runner_damaged.emit(rival, _hit(Enums.DamageType.BARRIER), 1.0),
		func() -> void: EventBus.runner_damaged.emit(rival, _hit(Enums.DamageType.MISSILE), 1.0),
		func() -> void: EventBus.runner_damaged.emit(player, _hit(Enums.DamageType.LASER), 1.0),
		func() -> void: EventBus.pickup_collected.emit(rival, &"missile"),
		func() -> void: EventBus.pickup_collected.emit(player, &"missile"),
		func() -> void: EventBus.purge_started.emit(),
		func() -> void: EventBus.quota_reached.emit(player),
		func() -> void: EventBus.runner_escaped.emit(rival, 12.0),
		func() -> void: EventBus.fusion_tower_detonated.emit(rival, player),
		func() -> void: EventBus.defense_used.emit(rival, &"shield"),
		func() -> void: EventBus.shield_broken.emit(rival),
		func() -> void: EventBus.round_state_changed.emit(RoundManager.State.COUNTDOWN),
		func() -> void: EventBus.round_started.emit(),
	]
	for index: int in range(cases.size()):
		var before: int = _voices()
		cases[index].call()
		assert_eq(_voices(), before + 1, "El caso %d crea un reproductor" % index)


func test_world_sounds_are_positional_and_interface_sounds_are_not() -> void:
	EventBus.runner_destroyed.emit(rival, player, &"laser")
	assert_eq(director.world_voice_count(), 1)
	var blast := director.get_child(director.get_child_count() - 1) as AudioStreamPlayer3D
	assert_not_null(blast, "La explosión es posicional")
	assert_eq(blast.global_position, rival.global_position)
	assert_eq(blast.stream, SfxSynth.stream(&"explosion"))
	assert_true(blast.playing)
	EventBus.purge_started.emit()
	assert_eq(director.ui_voice_count(), 1, "La sirena no tiene posición")
	assert_eq(director.world_voice_count(), 1)


func test_events_without_a_valid_place_are_ignored() -> void:
	EventBus.runner_destroyed.emit(null, null, &"laser")
	EventBus.fusion_tower_detonated.emit(null, null)
	EventBus.runner_damaged.emit(rival, null, 0.0)
	EventBus.quota_reached.emit(rival)
	EventBus.runner_damaged.emit(rival, _hit(Enums.DamageType.LASER), 1.0)
	assert_eq(_voices(), 0, "Ni errores ni sonidos")


func test_voice_is_freed_when_the_sound_ends() -> void:
	var beep: AudioStreamPlayer = director.play_ui(&"countdown_beep")
	assert_eq(director.ui_voice_count(), 1)
	for _frame: int in range(30):
		director.tick(STEP)
	assert_eq(director.ui_voice_count(), 0, "Tras 0,5 s el pitido de 0,12 s ya se soltó")
	await wait_process_frames(2)
	assert_false(is_instance_valid(beep), "Y el reproductor se liberó")


func test_finished_signal_frees_the_voice() -> void:
	var blast: AudioStreamPlayer3D = director.play_at(&"barrier_hit", Vector3.ZERO)
	blast.finished.emit()
	assert_eq(director.world_voice_count(), 0)
	await wait_process_frames(2)
	assert_false(is_instance_valid(blast))


func test_voice_limit_is_respected() -> void:
	var first: AudioStreamPlayer3D = director.play_at(&"barrier_hit", Vector3.ZERO)
	for index: int in range(AudioDirector.MAX_WORLD_VOICES * 2):
		director.play_at(&"barrier_hit", Vector3(index, 0, 0))
	assert_eq(director.world_voice_count(), AudioDirector.MAX_WORLD_VOICES)
	for index: int in range(AudioDirector.MAX_UI_VOICES * 2):
		director.play_ui(&"pickup")
	assert_eq(director.ui_voice_count(), AudioDirector.MAX_UI_VOICES)
	await wait_process_frames(2)
	assert_false(is_instance_valid(first), "El más antiguo cedió su sitio")
	var players: int = 0
	for child: Node in director.get_children():
		players += int(child is AudioStreamPlayer3D or child is AudioStreamPlayer)
	# Cuatro bucles (motor y láser de dos Runners) más los sonidos sueltos permitidos.
	assert_lte(players, AudioDirector.MAX_WORLD_VOICES + AudioDirector.MAX_UI_VOICES + 4)


func test_engine_climbs_through_the_gears() -> void:
	director.tick(STEP)
	var engine: AudioStreamPlayer3D = director.engine_voice(player)
	assert_not_null(engine, "Cada Runner tiene su motor")
	assert_true(engine.playing, "El motor suena al ralentí")
	assert_eq(engine.get_parent(), director, "El reproductor no cuelga del Runner")
	assert_not_same(engine.stream, director.engine_voice(rival).stream,
			"Cada uno cruza sus capas por su cuenta")
	var idle: float = engine.pitch_scale
	var drops: int = 0
	var before: float = idle
	for frame: int in range(180):
		player.velocity = Vector3(0, 0, -player.stats.max_speed_mps * frame / 180.0)
		director.tick(STEP)
		drops += int(engine.pitch_scale < before * 0.97)
		before = engine.pitch_scale
	assert_gt(engine.pitch_scale, idle * 2.0, "A tope suena mucho más agudo")
	assert_gt(drops, 3, "Y por el camino cae en cada cambio")


func test_engine_steps_aside_for_a_hit() -> void:
	for _frame: int in range(60):
		director.tick(STEP)
	var engine: AudioStreamPlayer3D = director.engine_voice(player)
	var normal_db: float = engine.volume_db
	EventBus.runner_damaged.emit(player, _hit(Enums.DamageType.MISSILE), 1.0)
	for _frame: int in range(6):
		director.tick(STEP)
	assert_lt(engine.volume_db, normal_db - 6.0, "A 0,1 s del golpe el motor está apartado")
	for _frame: int in range(12):
		director.tick(STEP)
	assert_almost_eq(engine.volume_db, normal_db, 1.0, "A 0,3 s ya volvió")


func test_far_blast_uses_its_far_version() -> void:
	var near: AudioStreamPlayer3D = director.play_at(SfxSynth.EXPLOSION, director._ear())
	assert_same(near.stream, SfxSynth.stream(SfxSynth.EXPLOSION))
	var far: AudioStreamPlayer3D = director.play_at(SfxSynth.EXPLOSION,
			director._ear() + Vector3(AudioDirector.FAR_FROM_M + 5.0, 0, 0))
	assert_same(far.stream, SfxSynth.far_stream(SfxSynth.EXPLOSION))


func test_remote_engines_are_quieter_and_limited() -> void:
	var extras: Array[Runner] = []
	for index: int in range(4):
		var extra: Runner = RUNNER.instantiate()
		arena.add_child(extra)
		extra.controller = null
		extra.set_physics_process(false)
		extra.reset_at(Vector3(40 + index * 10, 0, 0))
		extras.append(extra)
	for _frame: int in range(30):
		director.tick(STEP)
	assert_gt(director.engine_voice(player).volume_db, director.engine_voice(rival).volume_db,
			"El motor del jugador manda")
	var audible: int = 0
	for runner: Runner in [rival] + extras:
		audible += int(director.engine_voice(runner).playing)
	assert_eq(audible, AudioDirector.MAX_REMOTE_ENGINES, "Solo suenan los más cercanos")
	assert_false(director.engine_voice(extras[3]).playing, "El más lejano calla")


func test_engine_stops_when_destroyed_and_voice_leaves_with_the_runner() -> void:
	director.tick(STEP)
	var engine: AudioStreamPlayer3D = director.engine_voice(rival)
	rival.health.destroyed = true
	for _frame: int in range(60):
		director.tick(STEP)
	assert_false(engine.playing, "Un Runner destruido no zumba")
	rival.health.destroyed = false
	rival.remove_from_group("runners")
	director.tick(STEP)
	assert_null(director.engine_voice(rival))
	await wait_process_frames(2)
	assert_false(is_instance_valid(engine), "Sus bucles se liberan")


func test_laser_loop_plays_while_firing_and_rises_with_the_ramp() -> void:
	director.tick(STEP)
	var laser: AudioStreamPlayer3D = director.laser_voice(rival)
	assert_false(laser.playing)
	rival.last_input.laser = true
	director.tick(STEP)
	assert_true(laser.playing, "Suena mientras dispara")
	assert_almost_eq(laser.pitch_scale, 1.0, 0.001, "Sin blanco no hay rampa")
	rival.laser.target = player
	for _frame: int in range(30):
		director.tick(STEP)
	assert_gt(laser.pitch_scale, 1.1, "Con blanco el tono sube")
	rival.last_input.laser = false
	for _frame: int in range(60):
		director.tick(STEP)
	assert_false(laser.playing, "Y calla al soltar el gatillo")


func test_lock_warning_only_when_the_player_is_the_target() -> void:
	EventBus.lock_started.emit(player, rival, &"missile")
	director.tick(STEP)
	assert_eq(director.ui_voice_count(), 0, "Fijar a otro no avisa")
	EventBus.lock_started.emit(rival, player, &"missile")
	director.tick(STEP)
	assert_eq(director.ui_voice_count(), 1, "Que te fijen, sí")
	var beep := director.get_child(director.get_child_count() - 1) as AudioStreamPlayer
	assert_eq(beep.stream, SfxSynth.stream(&"lock_warning"))
	assert_eq(beep.bus, AudioDirector.BUS_WARNINGS)
	for _frame: int in range(60):
		director.tick(STEP)
	var slow: int = _beeps_in_one_second()
	rival.missile_lock.progress = 1.0
	var fast: int = _beeps_in_one_second()
	assert_gt(fast, slow, "El pitido se acelera con la fijación")
	EventBus.lock_lost.emit(rival, player)
	assert_eq(_beeps_in_one_second(), 0, "Y calla al perderla")


func test_barrier_and_shockwave_are_read_from_public_state() -> void:
	director.tick(STEP)
	rival.last_input.barrier = true
	director.tick(STEP)
	assert_eq(director.world_voice_count(), 1, "Desplegar la barrera suena")
	director.tick(STEP)
	assert_eq(director.world_voice_count(), 1, "Una vez por despliegue")
	rival.last_input.barrier = false
	rival.secondary.charge_left = 0.3
	EventBus.secondary_fired.emit(rival, &"shockwave")
	assert_eq(director.world_voice_count(), 2, "Carga de la onda")
	director.tick(STEP)
	rival.secondary.charge_left = 0.0
	director.tick(STEP)
	var blast := director.get_child(director.get_child_count() - 1) as AudioStreamPlayer3D
	assert_eq(blast.stream, SfxSynth.stream(&"shockwave_blast"), "Descarga al acabar la carga")


func test_countdown_beeps_once_per_second() -> void:
	director.tick(STEP)
	EventBus.round_state_changed.emit(RoundManager.State.COUNTDOWN)
	var beeps: int = 1
	for _frame: int in range(int(Balance.get_f("round.countdown_s") * 60.0) + 30):
		var before: int = director.get_child_count()
		director.tick(STEP)
		beeps += maxi(0, director.get_child_count() - before)
	assert_eq(beeps, Balance.get_i("round.countdown_s"), "Un pitido por segundo")
	EventBus.round_clock_tick.emit(6.5)
	EventBus.round_clock_tick.emit(5.9)
	var before_final: int = director.get_child_count()
	EventBus.round_clock_tick.emit(4.9)
	EventBus.round_clock_tick.emit(4.8)
	assert_eq(director.get_child_count(), before_final + 1, "Pitido al entrar en cada segundo")


func test_director_only_listens() -> void:
	var integrity: float = rival.current_integrity
	var place: Vector3 = rival.global_position
	var children: int = rival.get_child_count()
	EventBus.runner_damaged.emit(rival, _hit(Enums.DamageType.MISSILE), 1.0)
	EventBus.defense_used.emit(rival, &"shield")
	for _frame: int in range(10):
		director.tick(STEP)
	assert_eq(rival.current_integrity, integrity)
	assert_eq(rival.global_position, place)
	assert_eq(rival.get_child_count(), children, "No cuelga nodos del Runner")
	assert_eq(rival.health.shield_s, 0.0, "Ni aplica la defensa por su cuenta")


func test_fast_round_keeps_whole_sounds_but_fewer_and_softer() -> void:
	var normal: AudioStreamPlayer3D = director.play_at(SfxSynth.EXPLOSION, Vector3.ZERO)
	assert_not_null(director.play_at(SfxSynth.EXPLOSION, Vector3.ZERO), "A ×1 suenan todos")
	var normal_db: float = normal.volume_db
	var length_s: float = normal.get_meta(&"left_s")
	Engine.time_scale = 4.0
	var fast: AudioStreamPlayer3D = director.play_at(SfxSynth.EXPLOSION, Vector3.ZERO)
	assert_almost_eq(fast.volume_db, normal_db + AudioDirector.FAST_DUCK_DB, 0.001)
	assert_eq(fast.pitch_scale, 1.0, "A su tono")
	assert_null(director.play_at(SfxSynth.EXPLOSION, Vector3.ZERO), "La repetición se calla")
	assert_not_null(director.play_at(SfxSynth.PICKUP, Vector3.ZERO), "Otro sonido sí suena")
	# El motor entrega el delta ya multiplicado: 4 pasos de juego son uno de reloj.
	var elapsed: float = 0.0
	while elapsed < AudioDirector.FAST_REPEAT_GAP_S + STEP:
		director.tick(STEP * 4.0)
		elapsed += STEP
	assert_gt(length_s, elapsed)
	assert_almost_eq(float(fast.get_meta(&"left_s")), length_s - elapsed, 0.001,
			"El sonido dura en tiempo real, no se corta a la cuarta parte")
	assert_not_null(director.play_at(SfxSynth.EXPLOSION, Vector3.ZERO), "Pasado el rato, vuelve")
	var siren: AudioStreamPlayer = director.play_ui(SfxSynth.PURGE_SIREN,
			AudioDirector.BUS_WARNINGS, AudioDirector.SIREN_DB)
	assert_eq(siren.volume_db, AudioDirector.SIREN_DB, "Los avisos no bajan")
	Engine.time_scale = 1.0


func test_buses_exist_and_work_headless() -> void:
	for bus: StringName in AudioDirector.BUSES:
		assert_gt(AudioServer.get_bus_index(bus), 0, "Bus %s" % bus)
	var sfx: int = AudioServer.get_bus_index(AudioDirector.BUS_SFX)
	assert_true(AudioServer.get_bus_effect(sfx, 0) is AudioEffectHardLimiter, "SFX limitado")
	var siren: AudioStreamPlayer = director.play_ui(&"purge_siren", AudioDirector.BUS_WARNINGS)
	assert_true(siren.playing, "Reproduce también con el driver Dummy")


func _voices() -> int:
	return director.world_voice_count() + director.ui_voice_count()


func _beeps_in_one_second() -> int:
	var beeps: int = 0
	for _frame: int in range(60):
		var before: int = director.get_child_count()
		director.tick(STEP)
		beeps += maxi(0, director.get_child_count() - before)
	return beeps


func _hit(type: Enums.DamageType) -> DamageInfo:
	var info := DamageInfo.new()
	info.type = type
	info.amount = 5.0
	info.source = player
	return info
