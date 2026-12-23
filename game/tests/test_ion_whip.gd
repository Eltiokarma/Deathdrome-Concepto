extends GutTest
## PUR-047: látigo iónico. Rayo corto, daño, aturdimiento que conserva el impulso e
## inmunidad posterior. Física real a 60 Hz fijos (--fixed-fps).

const RUNNER := preload("res://entities/runner/runner.tscn")
const SANDBOX := preload("res://levels/domain_01/penal_altiplano_sandbox.tscn")
const STEP := 1.0 / 60.0

var arena: Node3D
var shooter: Runner
var rival: Runner


func test_whip_damages_stuns_and_emits_the_secondary_signals() -> void:
	await _make_duel(Vector3(2, 0, -10))
	watch_signals(EventBus)
	_fire()
	assert_eq(shooter.inventory.slots.size(), 0, "Consume la carga")
	assert_signal_emitted_with_parameters(EventBus, "secondary_fired", [shooter, &"ion_whip"])
	assert_almost_eq(rival.health.current,
			rival.health.maximum - Balance.get_f("weapons.ion_whip.damage"), 0.01)
	assert_true(rival.status.is_stunned())
	assert_almost_eq(rival.status.stun_left, Balance.get_f("weapons.ion_whip.stun_s"), 0.01)
	assert_signal_emitted_with_parameters(EventBus, "runner_stunned",
			[rival, Balance.get_f("weapons.ion_whip.stun_s")])
	var info: DamageInfo = get_signal_parameters(EventBus, "runner_damaged")[1]
	assert_eq(info.weapon_id, &"ion_whip")
	assert_eq(info.type, Enums.DamageType.ION)
	assert_eq(get_tree().get_nodes_in_group("weapon_effects").size(), 2, "Rayo y pulso de aturdir")


func test_whip_misses_beyond_range_outside_the_cone_and_behind_walls() -> void:
	var reach: float = Balance.get_f("weapons.ion_whip.range_m")
	await _make_duel(Vector3(0, 0, -(reach + 3.0)))
	_fire()
	assert_eq(rival.health.current, rival.health.maximum, "Fuera de alcance")
	assert_eq(shooter.inventory.slots.size(), 0, "El rayo perdido gasta la carga")
	rival.global_position = Vector3(-9, 0, -4)
	await wait_physics_frames(2)
	_fire()
	assert_eq(rival.health.current, rival.health.maximum, "Fuera del cono")
	rival.global_position = Vector3(0, 0, -10)
	var wall := StaticBody3D.new()
	wall.collision_layer = 1
	wall.collision_mask = 0
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(10, 4, 1)
	collider.shape = box
	wall.add_child(collider)
	wall.position = Vector3(0, 1, -5)
	arena.add_child(wall)
	await wait_physics_frames(2)
	_fire()
	assert_eq(rival.health.current, rival.health.maximum, "La pared corta el rayo")
	assert_false(rival.status.is_stunned())
	wall.queue_free()
	await wait_physics_frames(2)
	_fire()
	assert_lt(rival.health.current, rival.health.maximum, "A su alcance y de frente, acierta")


func test_stunned_runner_keeps_momentum_but_cannot_steer_or_fire() -> void:
	await _make_duel(Vector3(0, 0, -10))
	rival.set_physics_process(true)
	rival.inventory.add(&"missile")
	rival.input_frame.throttle = 1.0
	await wait_physics_frames(40)
	_fire()
	assert_true(rival.status.is_stunned())
	var yaw: float = rival.rotation.y
	var speed: float = Vector2(rival.velocity.x, rival.velocity.z).length()
	assert_gt(speed, 3.0, "Venía rodando")
	rival.input_frame.throttle = 0.0
	rival.input_frame.brake = 1.0
	rival.input_frame.steering = 1.0
	rival.input_frame.laser = true
	rival.input_frame.secondary = true
	await wait_physics_frames(30)
	assert_true(rival.status.is_stunned(), "Medio segundo después sigue aturdido")
	assert_almost_eq(rival.rotation.y, yaw, 0.001, "Sin dirección")
	assert_almost_eq(Vector2(rival.velocity.x, rival.velocity.z).length(), speed, 0.2,
			"Conserva el impulso aunque frene")
	assert_eq(rival.inventory.slots.size(), 1, "Sin disparo de secundaria")
	assert_false(rival.last_input.laser, "Sin láser")
	await wait_physics_frames(roundi(Balance.get_f("weapons.ion_whip.stun_s") * 60.0))
	assert_false(rival.status.is_stunned())
	assert_ne(rival.rotation.y, yaw, "Recupera la dirección")
	assert_eq(rival.inventory.slots.size(), 0, "Y el disparo")


func test_stun_immunity_lets_damage_through_but_not_a_second_stun() -> void:
	await _make_duel(Vector3(0, 0, -10))
	var damage: float = Balance.get_f("weapons.ion_whip.damage")
	var stun_s: float = Balance.get_f("weapons.ion_whip.stun_s")
	var immunity: float = Balance.get_f("weapons.ion_whip.stun_immunity_s")
	_fire()
	rival.status.tick(stun_s + 0.1)
	assert_false(rival.status.is_stunned())
	assert_almost_eq(rival.status.stun_immune_left, immunity - 0.1, 0.01,
			"La inmunidad cuenta desde que se recupera")
	watch_signals(EventBus)
	_fire()
	assert_almost_eq(rival.health.current, rival.health.maximum - damage * 2.0, 0.01)
	assert_false(rival.status.is_stunned(), "Inmune: el segundo látigo solo hace daño")
	assert_signal_not_emitted(EventBus, "runner_stunned")
	rival.status.tick(immunity)
	_fire()
	assert_true(rival.status.is_stunned(), "Pasada la inmunidad vuelve a aturdir")


func test_whip_kill_is_credited_and_protection_blocks_the_stun() -> void:
	await _make_duel(Vector3(0, 0, -10))
	rival.health.armor_s = 5.0
	_fire()
	assert_eq(rival.health.current, rival.health.maximum, "La coraza para el látigo")
	assert_false(rival.status.is_stunned(), "Sin daño no hay aturdimiento")
	rival.health.armor_s = 0.0
	rival.health.current = Balance.get_f("weapons.ion_whip.damage") - 1.0
	watch_signals(EventBus)
	_fire()
	assert_signal_emitted_with_parameters(EventBus, "runner_destroyed",
			[rival, shooter, &"ion_whip"])
	assert_signal_not_emitted(EventBus, "runner_stunned")


func test_stun_cuts_a_ram_dash() -> void:
	await _make_duel(Vector3(0, 0, -10))
	rival.status.start_dash(null)
	assert_true(rival.status.is_dashing())
	_fire()
	assert_false(rival.status.is_dashing(), "El aturdimiento corta la embestida")
	assert_eq(rival.status.speed_scale(), 1.0)


func test_reserves_hud_and_sound_know_the_whip() -> void:
	var seen: Dictionary = {}
	for gate: int in PenalAltiplanoGreybox.GATES:
		for id: String in PenalAltiplanoGreybox.room_layout(gate).reserves:
			if id.begins_with("M"):
				seen[PenalAltiplanoGreybox.reserve_weapon(id, gate)] = true
	assert_has(seen, &"ion_whip", "Alguna reserva da el látigo")
	assert_has(seen, &"missile")
	assert_has(seen, &"shockwave")
	assert_eq(KillFeed.weapon_name(&"ion_whip"), "látigo de iones")
	assert_eq(CenterMessages.PICKUP_TEXT[&"ion_whip"], "LÁTIGO DE IONES RECOGIDO")
	assert_has(Pickup.COLORS, &"ion_whip")
	assert_not_null(SfxSynth.stream(SfxSynth.ION_WHIP))


func test_bot_whips_only_a_close_rival_it_can_stun() -> void:
	var sandbox: Node3D = add_child_autofree(SANDBOX.instantiate())
	await wait_physics_frames(2)
	var bot: Runner = sandbox.add_bots(1)[0]
	var brain: BotBrain = bot.controller
	sandbox.start_round(1)
	(sandbox.get_node("RoundManager") as RoundManager).tick(
			Balance.get_f("round.intro_s") + Balance.get_f("round.countdown_s"))
	bot.set_physics_process(false)
	var prey: Runner = sandbox.spawn_targets([Vector2(0, 35)])[0]
	var point: Vector2 = sandbox.greybox.room_point(0, 25)
	bot.reset_at(Vector3(point.x, 0.1, point.y), 0.0)
	await wait_physics_frames(2)
	brain.perception.update(0.1, brain.director.rivals_of(bot))
	brain.target = prey
	bot.inventory.add(&"ion_whip")
	bot.inventory.add(&"missile")
	var reach: float = Balance.get_f("weapons.ion_whip.range_m")
	assert_eq(brain.arsenal.wanted(brain.target, reach + 5.0), &"missile", "Lejos, el misil")
	assert_eq(brain.arsenal.wanted(brain.target, 10.0), &"ion_whip", "Cerca, el látigo")
	var frame := InputFrame.new()
	brain.arsenal.use(frame, brain.target, 10.0)
	assert_true(frame.secondary, "De frente y a su alcance, lo descarga")
	prey.status.stun(1.0, 3.0)
	assert_eq(brain.arsenal.wanted(brain.target, 10.0), &"missile",
			"A un inmune no le gasta el látigo")
	frame = InputFrame.new()
	brain.arsenal.use(frame, brain.target, 10.0)
	assert_false(frame.secondary)
	assert_eq(frame.cycle_secondary, 1, "Cambia al misil")


func _fire() -> void:
	shooter.inventory.clear()
	shooter.inventory.add(&"ion_whip")
	shooter.secondary.tick(Balance.get_f("inventory.secondary_cooldown_s"), false)
	shooter.secondary.tick(0.0, true)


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
