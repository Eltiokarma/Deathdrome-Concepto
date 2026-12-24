extends GutTest
## PUR-046: drenador. Proyectil recto de alcance limitado, daño por segundo atribuido,
## barrera vacía y bloqueada. Física real a 60 Hz fijos (--fixed-fps).

const RUNNER := preload("res://entities/runner/runner.tscn")
const SANDBOX := preload("res://levels/domain_01/penal_altiplano_sandbox.tscn")

var arena: Node3D
var shooter: Runner
var rival: Runner


func test_projectile_hits_drains_the_barrier_and_emits_signals() -> void:
	await _make_duel(Vector3(0, 0, -30))
	watch_signals(EventBus)
	assert_gt(rival.barrier.energy, 0.0)
	_fire()
	assert_eq(shooter.inventory.slots.size(), 0, "Consume la carga")
	assert_signal_emitted_with_parameters(EventBus, "secondary_fired", [shooter, &"drainer"])
	assert_eq(_projectiles().size(), 1)
	assert_eq(rival.status.drain_left, 0.0, "El proyectil tarda en llegar")
	await _wait_projectiles()
	assert_signal_emitted_with_parameters(EventBus, "runner_drained", [rival, shooter])
	assert_eq(rival.status.drain_left, Balance.get_f("weapons.drainer.duration_s"))
	assert_eq(rival.barrier.energy, 0.0, "Vacía la barrera")
	assert_eq(rival.status.barrier_block_left, Balance.get_f("weapons.drainer.barrier_block_s"))
	assert_eq(rival.health.current, rival.health.maximum, "El daño llega por dosis, no al impacto")


func test_drain_deals_its_damage_per_second_for_its_duration() -> void:
	await _make_duel(Vector3(0, 0, -30))
	var per_s: float = Balance.get_f("weapons.drainer.damage_per_s")
	var duration: float = Balance.get_f("weapons.drainer.duration_s")
	var tick_s: float = Balance.get_f("weapons.drainer.tick_s")
	assert_true(rival.status.drain(shooter))
	watch_signals(EventBus)
	rival.status.tick(tick_s)
	assert_almost_eq(rival.health.maximum - rival.health.current, per_s * tick_s, 0.001)
	var info: DamageInfo = get_signal_parameters(EventBus, "runner_damaged")[1]
	assert_eq(info.weapon_id, &"drainer")
	assert_eq(info.type, Enums.DamageType.DRAIN)
	assert_eq(info.source, shooter)
	for index: int in range(100):
		rival.status.tick(0.1)
	assert_almost_eq(rival.health.maximum - rival.health.current, per_s * duration, 0.001,
			"30 PI en total")
	assert_eq(rival.status.drain_left, 0.0)
	assert_signal_emit_count(EventBus, "runner_damaged", roundi(duration / tick_s))


func test_second_hit_restarts_the_drain_without_stacking() -> void:
	await _make_duel(Vector3(0, 0, -30))
	var per_s: float = Balance.get_f("weapons.drainer.damage_per_s")
	var duration: float = Balance.get_f("weapons.drainer.duration_s")
	rival.status.drain(shooter)
	rival.status.tick(2.0)
	rival.status.drain(shooter)
	assert_eq(rival.status.drain_left, duration, "Reinicia, no suma")
	rival.status.tick(duration + 1.0)
	assert_almost_eq(rival.health.maximum - rival.health.current, per_s * (2.0 + duration), 0.001)


func test_drained_barrier_does_not_regenerate_until_the_block_ends() -> void:
	await _make_duel(Vector3(0, 0, -30))
	var block: float = Balance.get_f("weapons.drainer.barrier_block_s")
	rival.barrier.energy = 0.0
	rival.barrier.tick(block - 0.5, false)
	assert_gt(rival.barrier.energy, 0.0, "Sin drenaje, la barrera se recarga en ese tiempo")
	rival.status.drain(shooter)
	assert_eq(rival.barrier.energy, 0.0)
	rival.status.tick(block - 0.5)
	rival.barrier.tick(block - 0.5, false)
	assert_eq(rival.barrier.energy, 0.0, "Bloqueada mientras dura el efecto")
	rival.status.tick(0.6)
	rival.barrier.tick(1.0, false)
	assert_gt(rival.barrier.energy, 0.0, "Pasado el bloqueo vuelve a regenerar")


func test_projectile_expires_at_its_range_and_stops_at_walls() -> void:
	var reach: float = Balance.get_f("weapons.drainer.range_m")
	await _make_duel(Vector3(0, 0, -(reach + 8.0)))
	_fire()
	var projectile: DrainProjectile = _projectiles()[0]
	var start: Vector3 = projectile.global_position
	var last: Vector3 = start
	while is_instance_valid(projectile) and not projectile.is_queued_for_deletion():
		last = projectile.global_position
		await wait_physics_frames(1)
	assert_between(start.distance_to(last), reach - 1.0, reach + 0.01, "Recorre su alcance")
	assert_eq(rival.status.drain_left, 0.0, "Más allá del alcance no llega")
	rival.global_position = Vector3(0, 0, -30)
	var wall := StaticBody3D.new()
	wall.collision_layer = 1
	wall.collision_mask = 0
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(10, 4, 1)
	collider.shape = box
	wall.add_child(collider)
	wall.position = Vector3(0, 1, -15)
	arena.add_child(wall)
	await wait_physics_frames(2)
	_fire()
	await _wait_projectiles()
	assert_eq(rival.status.drain_left, 0.0, "La pared para el proyectil")
	wall.queue_free()
	await wait_physics_frames(2)
	_fire()
	await _wait_projectiles()
	assert_gt(rival.status.drain_left, 0.0, "Sin pared y a su alcance, impacta")


func test_drain_kill_is_credited_to_the_shooter() -> void:
	await _make_duel(Vector3(0, 0, -30))
	rival.health.current = 2.0
	watch_signals(EventBus)
	_fire()
	await _wait_projectiles()
	assert_false(rival.health.destroyed)
	rival.status.tick(Balance.get_f("weapons.drainer.tick_s"))
	assert_true(rival.health.destroyed)
	assert_signal_emitted_with_parameters(EventBus, "runner_destroyed",
			[rival, shooter, &"drainer"])


func test_aim_leads_a_moving_rival_inside_the_cone_only() -> void:
	await _make_duel(Vector3(2, 0, -30))
	rival.velocity = Vector3(10, 0, 0)
	var origin: Vector3 = shooter.laser.global_position
	var center: Vector3 = rival.get_node("CollisionShape3D").global_position
	var direct: Vector3 = (center - origin).normalized()
	var heading: Vector3 = DrainProjectile.aim(shooter)
	assert_gt(heading.x, direct.x + 0.05, "Apunta por delante del rival")
	rival.global_position = Vector3(20, 0, -30)
	await wait_physics_frames(2)
	assert_almost_eq(DrainProjectile.aim(shooter), Vector3.FORWARD, Vector3.ONE * 0.001,
			"Fuera del cono sale recto")


func test_reserves_hud_and_sound_know_the_drainer() -> void:
	var first_round: Dictionary = {}
	var counts: Dictionary = {}
	for gate: int in PenalAltiplanoGreybox.GATES:
		for id: String in PenalAltiplanoGreybox.room_layout(gate).reserves:
			if not id.begins_with("M"):
				continue
			var weapon: StringName = PenalAltiplanoGreybox.reserve_weapon(id, gate)
			counts[weapon] = int(counts.get(weapon, 0)) + 1
			if gate <= 2:
				first_round[weapon] = true
	for weapon: StringName in [&"missile", &"shockwave", &"ram", &"ion_whip", &"drainer"]:
		assert_has(first_round, weapon, "Las salas de la ronda 1 dan %s" % weapon)
	assert_eq(counts[&"ram"], counts[&"drainer"], "Las armas nuevas se reparten por igual")
	assert_eq(counts[&"ion_whip"], counts[&"drainer"])
	assert_gt(counts[&"missile"], counts[&"drainer"], "El misil sigue siendo el arma común")
	assert_eq(KillFeed.weapon_name(&"drainer"), "drenador")
	assert_eq(CenterMessages.PICKUP_TEXT[&"drainer"], "DRENADOR RECOGIDO")
	assert_has(Pickup.COLORS, &"drainer")
	assert_not_null(SfxSynth.stream(SfxSynth.DRAINER))


func test_bot_saves_the_drainer_for_an_undrained_rival_in_range() -> void:
	var sandbox: Node3D = add_child_autofree(SANDBOX.instantiate())
	await wait_physics_frames(2)
	var bot: Runner = sandbox.add_bots(1)[0]
	var brain: BotBrain = bot.controller
	sandbox.start_round(1)
	(sandbox.get_node("RoundManager") as RoundManager).tick(
			Balance.get_f("round.intro_s") + Balance.get_f("round.countdown_s"))
	bot.set_physics_process(false)
	var prey: Runner = sandbox.spawn_targets([Vector2(0, 55)])[0]
	var point: Vector2 = sandbox.greybox.room_point(0, 25)
	bot.reset_at(Vector3(point.x, 0.1, point.y), 0.0)
	await wait_physics_frames(2)
	brain.perception.update(0.1, brain.director.rivals_of(bot))
	brain.target = prey
	bot.inventory.add(&"drainer")
	bot.inventory.add(&"missile")
	var reach: float = Balance.get_f("weapons.drainer.range_m")
	assert_eq(brain.arsenal.wanted(brain.target, 20.0), &"missile", "Con misil, antes el misil")
	bot.inventory.clear()
	bot.inventory.add(&"drainer")
	assert_eq(brain.arsenal.wanted(brain.target, 20.0), &"drainer", "Sin nada mejor, el drenador")
	var frame := InputFrame.new()
	brain.arsenal.use(frame, brain.target, reach - 5.0)
	assert_false(frame.secondary, "De lejos no lo gasta: el rival ya se habría movido")
	brain.arsenal.use(frame, brain.target, 20.0)
	assert_true(frame.secondary, "De frente y cerca, lo lanza")
	prey.status.drain(bot)
	frame = InputFrame.new()
	brain.arsenal.use(frame, brain.target, 20.0)
	assert_false(frame.secondary, "A un drenado no le gasta otro")


func _fire() -> void:
	shooter.inventory.clear()
	shooter.inventory.add(&"drainer")
	shooter.secondary.tick(Balance.get_f("inventory.secondary_cooldown_s"), false)
	shooter.secondary.tick(0.0, true)


func _projectiles() -> Array[Node]:
	return get_tree().get_nodes_in_group("weapon_projectiles")


func _wait_projectiles() -> void:
	for index: int in range(240):
		if _projectiles().is_empty():
			return
		await wait_physics_frames(1)
	fail_test("El proyectil no terminó su vuelo")


func _make_duel(rival_position: Vector3) -> void:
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
