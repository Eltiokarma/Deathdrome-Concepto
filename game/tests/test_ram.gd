extends GutTest
## PUR-045: embestida. Fijación corta, impulso asistido, daño y empuje por masa, autodaño
## y lentitud al fallar. Física real a 60 Hz fijos (--fixed-fps).

const RUNNER := preload("res://entities/runner/runner.tscn")
const SANDBOX := preload("res://levels/domain_01/penal_altiplano_sandbox.tscn")
const STEP := 1.0 / 60.0

var arena: Node3D
var shooter: Runner
var rival: Runner


func test_lock_uses_ram_range_time_and_announces_the_weapon() -> void:
	var reach: float = Balance.get_f("weapons.ram.lock_range_m")
	await _make_duel(Vector3(0, 0, -(reach + 5.0)))
	watch_signals(EventBus)
	shooter.missile_lock.tick(1.0, true, &"ram")
	assert_null(shooter.missile_lock.target, "Fuera del alcance de la embestida")
	rival.global_position = Vector3(0, 0, -(reach - 5.0))
	await wait_physics_frames(2)
	shooter.missile_lock.tick(STEP, true, &"ram")
	assert_eq(shooter.missile_lock.target, rival)
	assert_null(shooter.missile_lock.locked_target(), "Aún no ha pasado el tiempo de fijación")
	assert_signal_emitted_with_parameters(EventBus, "lock_started", [shooter, rival, &"ram"])
	shooter.missile_lock.tick(Balance.get_f("weapons.ram.lock_time_s"), true, &"ram")
	assert_eq(shooter.missile_lock.locked_target(), rival)
	shooter.missile_lock.tick(STEP, true, &"missile")
	assert_null(shooter.missile_lock.locked_target(), "Cambiar de arma empieza de cero")


func test_locked_ram_dashes_hits_pushes_and_costs_the_attacker() -> void:
	await _make_duel(Vector3(4, 0, -18))
	watch_signals(EventBus)
	shooter.inventory.add(&"ram")
	await _wait_lock()
	shooter.input_frame.secondary = true
	await wait_physics_frames(1)
	shooter.input_frame = InputFrame.new()
	assert_true(shooter.status.is_dashing(), "Arranca el impulso")
	assert_eq(shooter.inventory.slots.size(), 0, "Consume la carga")
	assert_signal_emitted_with_parameters(EventBus, "secondary_fired", [shooter, &"ram"])
	var planar: float = Vector2(shooter.velocity.x, shooter.velocity.z).length()
	assert_almost_eq(planar, shooter.stats.max_speed_mps * Balance.get_f(
			"weapons.ram.dash_speed_mult"), 0.5, "Va al tope del impulso")
	var shooter_health: float = shooter.health.current
	await _wait_dash_end()
	assert_almost_eq(rival.health.current,
			rival.health.maximum - Balance.get_f("weapons.ram.damage"), 0.01)
	assert_almost_eq(shooter.health.current,
			shooter_health - Balance.get_f("weapons.ram.self_damage"), 0.2, "Se cobra el golpe")
	assert_eq(shooter.status.slow_left, 0.0, "Acertar no deja lento")
	var push: float = Balance.get_f("weapons.ram.push_mps") * (
			shooter.stats.mass / rival.stats.mass)
	assert_almost_eq(Vector2(rival.velocity.x, rival.velocity.z).length(), push, 0.01)
	assert_lt(rival.velocity.z, 0.0, "El empuje aleja al embestido")


func test_push_shrinks_with_the_mass_of_the_victim() -> void:
	var pushes: Array[float] = []
	for id: StringName in [&"puma", &"lloqlla"]:
		await _make_duel(Vector3(0, 0, -12), id)
		shooter.inventory.add(&"ram")
		await _wait_lock()
		shooter.input_frame.secondary = true
		await wait_physics_frames(1)
		shooter.input_frame = InputFrame.new()
		await _wait_dash_end()
		pushes.append(rival.velocity.length())
		arena.queue_free()
		await wait_physics_frames(1)
	assert_gt(pushes[0], pushes[1] * 1.2, "Al ligero lo manda más lejos que al pesado")


func test_missed_ram_leaves_the_runner_slow() -> void:
	await _make_duel(Vector3(80, 0, 80))
	shooter.inventory.add(&"ram")
	shooter.input_frame.secondary = true
	await wait_physics_frames(1)
	shooter.input_frame = InputFrame.new()
	assert_true(shooter.status.is_dashing(), "Sin fijación sale recta")
	await _wait_dash_end()
	assert_almost_eq(shooter.status.slow_left, Balance.get_f("weapons.ram.miss_slow_s"), 0.05)
	assert_eq(shooter.health.current, shooter.health.maximum, "Sin golpe no hay autodaño")
	assert_eq(rival.health.current, rival.health.maximum)
	shooter.input_frame.throttle = 1.0
	await wait_physics_frames(30)
	var slow: float = shooter.stats.max_speed_mps * Balance.get_f("weapons.ram.miss_slow_mult")
	assert_lt(Vector2(shooter.velocity.x, shooter.velocity.z).length(), slow + 0.01)
	await wait_physics_frames(roundi(Balance.get_f("weapons.ram.miss_slow_s") * 60.0))
	assert_eq(shooter.status.slow_left, 0.0)
	assert_eq(shooter.status.speed_scale(), 1.0, "Pasada la penalización vuelve a su tope")


func test_ram_kill_is_credited_and_recoil_can_destroy_the_attacker() -> void:
	await _make_duel(Vector3(0, 0, -12))
	watch_signals(EventBus)
	rival.health.current = Balance.get_f("weapons.ram.damage") - 1.0
	shooter.health.current = Balance.get_f("weapons.ram.self_damage") - 1.0
	shooter.inventory.add(&"ram")
	await _wait_lock()
	shooter.input_frame.secondary = true
	await wait_physics_frames(1)
	shooter.input_frame = InputFrame.new()
	await _wait_dash_end()
	assert_signal_emitted_with_parameters(EventBus, "runner_destroyed", [rival, shooter, &"ram"], 0)
	assert_true(shooter.health.destroyed, "El autodaño de la embestida puede costar la vida")
	assert_signal_emitted_with_parameters(EventBus, "runner_destroyed", [shooter, null, &"ram"], 1)


func test_reserves_hud_and_sound_know_the_ram() -> void:
	var seen: Dictionary = {}
	for gate: int in PenalAltiplanoGreybox.GATES:
		for id: String in PenalAltiplanoGreybox.room_layout(gate).reserves:
			if id.begins_with("M"):
				seen[PenalAltiplanoGreybox.reserve_weapon(id, gate)] = true
	assert_has(seen, &"ram", "Alguna reserva da la embestida")
	assert_has(seen, &"missile")
	assert_has(seen, &"shockwave")
	assert_eq(KillFeed.weapon_name(&"ram"), "embestida")
	assert_eq(CenterMessages.PICKUP_TEXT[&"ram"], "EMBESTIDA RECOGIDA")
	assert_has(Pickup.COLORS, &"ram")
	assert_not_null(SfxSynth.stream(SfxSynth.RAM_DASH))


func test_bot_picks_the_ram_in_range_and_waits_for_the_lock() -> void:
	var sandbox: Node3D = add_child_autofree(SANDBOX.instantiate())
	await wait_physics_frames(2)
	var bot: Runner = sandbox.add_bots(1)[0]
	var brain: BotBrain = bot.controller
	bot.inventory.add(&"drainer")
	bot.inventory.add(&"ram")
	var reach: float = Balance.get_f("weapons.ram.lock_range_m")
	assert_eq(brain.arsenal.wanted(brain.target, reach + 10.0), &"drainer",
			"Lejos, lo primero que lleve")
	assert_eq(brain.arsenal.wanted(brain.target, reach - 5.0), &"ram", "A su alcance, la embestida")
	var frame := InputFrame.new()
	brain.arsenal.use(frame, brain.target, reach - 5.0)
	assert_eq(frame.cycle_secondary, 1, "Cambia del drenador a la embestida")
	bot.inventory.cycle(1)
	frame = InputFrame.new()
	brain.arsenal.use(frame, brain.target, reach - 5.0)
	assert_false(frame.secondary, "Sin blanco fijado no embiste")
	assert_eq(frame.cycle_secondary, 0)
	bot.inventory.add(&"missile")
	assert_eq(brain.arsenal.wanted(brain.target, reach - 5.0), &"missile",
			"Con misil a mano, primero el misil: hace más daño por disparo")


func _make_duel(rival_position: Vector3, rival_id: StringName = &"amaru") -> void:
	arena = add_child_autofree(Node3D.new())
	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = 1
	floor_body.collision_mask = 0
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(400, 1, 400)
	collider.shape = box
	floor_body.add_child(collider)
	floor_body.position.y = -0.5
	arena.add_child(floor_body)
	shooter = RUNNER.instantiate()
	rival = RUNNER.instantiate()
	rival.runner_id = rival_id
	arena.add_child(shooter)
	arena.add_child(rival)
	shooter.controller = null
	rival.controller = null
	shooter.set_physics_process(false)
	rival.set_physics_process(false)
	shooter.reset_at(Vector3.ZERO)
	rival.reset_at(rival_position)
	await wait_physics_frames(2)
	shooter.set_physics_process(true)


func _wait_lock() -> void:
	for index: int in range(60):
		if shooter.missile_lock.locked_target() == rival:
			return
		await wait_physics_frames(1)
	fail_test("La embestida no llegó a fijar al rival")


func _wait_dash_end() -> void:
	for index: int in range(120):
		if not shooter.status.is_dashing():
			return
		await wait_physics_frames(1)
	fail_test("El impulso no terminó")


## El golpe fuerte avisa antes de salir: la víctima oye la fijación y ve crecer la cuña.
func test_locked_ram_warns_the_victim_before_hitting() -> void:
	for distance: float in [4.0, 12.0, 24.0]:
		await _make_duel(Vector3(0, 0, -distance))
		var heard: Array[int] = [-1]
		var listen := func(_from: Runner, to: Runner, _weapon: StringName) -> void:
			if to == rival and heard[0] < 0:
				heard[0] = Engine.get_physics_frames()
		EventBus.lock_started.connect(listen)
		shooter.inventory.add(&"ram")
		await _wait_lock()
		assert_not_null(shooter.status._wake, "La cuña ya se ve mientras fija")
		shooter.input_frame.secondary = true
		await wait_physics_frames(1)
		shooter.input_frame = InputFrame.new()
		var dash: int = Engine.get_physics_frames()
		await _wait_dash_end()
		EventBus.lock_started.disconnect(listen)
		var hit: int = Engine.get_physics_frames()
		assert_lt(rival.health.current, rival.health.maximum, "Acierta a %d m" % distance)
		gut.p("A %d m: avisa %.2f s antes; el impulso sale %.2f s antes" % [
				distance, (hit - heard[0]) * STEP, (hit - dash) * STEP])
		assert_gte((hit - heard[0]) * STEP, 0.3 - STEP, "Aviso a %d m" % distance)
		arena.queue_free()
		await wait_physics_frames(1)
