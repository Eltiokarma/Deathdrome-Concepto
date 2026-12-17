extends GutTest

const VEHICLE := preload("res://entities/runner/runner.tscn")
var attacker: Runner
var victim: Runner


func before_each() -> void:
	attacker = _runner(Vector3(0, 0, 10))
	victim = _runner(Vector3.ZERO)
	await wait_physics_frames(2)


func _runner(point: Vector3) -> Runner:
	var result: Runner = VEHICLE.instantiate()
	result.position = point
	add_child_autofree(result)
	result.controller = null
	result.set_physics_process(false)
	result.get_node("RunnerCamera").set_physics_process(false)
	return result


func _damage(kind: Enums.DamageType = Enums.DamageType.LASER) -> DamageInfo:
	var info := DamageInfo.new()
	info.type = kind
	info.amount = 10.0
	info.source = attacker
	info.weapon_id = &"test"
	info.direction = Vector3.RIGHT
	return info


func test_direction_and_attacker_stats() -> void:
	var info: DamageInfo = _damage()
	info.direction = Vector3.BACK
	assert_almost_eq(victim.health.apply(info), 7.0, 0.0001, "frente")
	info.direction = Vector3.FORWARD
	assert_almost_eq(victim.health.apply(info), 12.0, 0.0001, "espalda")
	attacker.setup(&"chikchi")
	info.direction = Vector3.RIGHT
	assert_almost_eq(victim.health.apply(info), 10.5, 0.0001, "costado y stat")


func test_safe_zone_on_either_side_blocks_damage() -> void:
	var info: DamageInfo = _damage()
	attacker.health.in_safe_zone = true
	assert_eq(victim.health.apply(info), 0.0)
	attacker.health.in_safe_zone = false
	victim.health.in_safe_zone = true
	assert_eq(victim.health.apply(info), 0.0)
	assert_null(victim.health.credited_attacker())


func test_protections_and_lethal_exceptions() -> void:
	victim.health.spawn_shield_s = 3.0
	assert_eq(victim.health.apply(_damage()), 0.0)
	victim.health.spawn_shield_s = 0.0
	victim.health.armored = true
	assert_eq(victim.health.apply(_damage()), 0.0)
	victim.health.in_safe_zone = true
	assert_eq(victim.health.apply(_damage(Enums.DamageType.BARRIER)), 0.0)
	victim.health.in_safe_zone = false
	# La barrera ya no es letal: respeta la coraza y, sin ella, quita lo que trae el golpe.
	assert_eq(victim.health.apply(_damage(Enums.DamageType.BARRIER)), 0.0)
	victim.health.armored = false
	assert_eq(victim.health.apply(_damage(Enums.DamageType.BARRIER)), 10.0)
	victim.health.reset(100)
	victim.health.in_safe_zone = true
	victim.health.armored = true
	victim.health.spawn_shield_s = 3.0
	assert_eq(victim.health.apply(_damage(Enums.DamageType.PURGE)), 100.0)


func test_self_damage_exceptions_and_environment_attribution() -> void:
	var info: DamageInfo = _damage()
	info.source = victim
	assert_eq(victim.health.apply(info), 0.0)
	info.type = Enums.DamageType.RAM
	assert_eq(victim.health.apply(info), 10.0)
	victim.health.apply(_damage())
	info.type = Enums.DamageType.TOWER
	info.amount = 1000
	victim.health.apply(info)
	assert_eq(victim.health.credited_attacker(), attacker)


func test_attribution_expires_and_environment_does_not_steal_it() -> void:
	victim.health.apply(_damage())
	victim.health.tick(4.9)
	var info: DamageInfo = _damage(Enums.DamageType.MAGMA)
	info.source = null
	victim.health.apply(info)
	assert_eq(victim.health.credited_attacker(), attacker)
	victim.health.tick(0.2)
	assert_null(victim.health.credited_attacker())


func test_destroyed_emits_once_and_unattributed_death_has_no_killer() -> void:
	watch_signals(EventBus)
	var info: DamageInfo = _damage(Enums.DamageType.TOWER)
	info.source = victim
	info.amount = 1000
	victim.health.apply(info)
	victim.health.apply(info)
	assert_signal_emit_count(EventBus, "runner_destroyed", 1)
	assert_null(victim.health.credited_attacker())
	assert_eq(victim.current_integrity, 0.0)


func test_autoaim_selects_center_and_respects_world_occlusion() -> void:
	var side: Runner = _runner(Vector3(1.5, 0, 0))
	await wait_physics_frames(2)
	assert_eq(attacker.laser.acquire_target(), victim)
	victim.health.in_safe_zone = true
	assert_eq(attacker.laser.acquire_target(), side)
	var wall := StaticBody3D.new()
	wall.position = Vector3(0, 0.5, 5)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(10, 3, 1)
	shape.shape = box
	wall.add_child(shape)
	add_child_autofree(wall)
	await wait_physics_frames(2)
	assert_null(attacker.laser.acquire_target())


func test_autoaim_rejects_outside_cone_and_range() -> void:
	victim.position = Vector3(10, 0, 0)
	await wait_physics_frames(2)
	assert_null(attacker.laser.acquire_target())
	victim.position = Vector3(0, 0, -Balance.get_f("weapons.laser.range_m") - 10.0)
	await wait_physics_frames(2)
	assert_null(attacker.laser.acquire_target())


func test_laser_real_shots_match_continuous_ttk_with_one_shot_tolerance() -> void:
	victim.rotation.y = PI / 2.0
	victim.health.reset(200)
	var seconds: float = 0.0
	while not victim.health.destroyed and seconds < 15.0:
		attacker.laser.tick(1.0 / 60.0, true)
		seconds += 1.0 / 60.0
	assert_true(victim.health.destroyed)
	assert_almost_eq(seconds, 13.0, 0.125)
	assert_eq(victim.health.credited_attacker(), attacker)


func test_ramp_resets_after_gap_and_target_switch() -> void:
	victim.health.reset(1000)
	for i: int in 120:
		attacker.laser.tick(1.0 / 60.0, true)
	assert_almost_eq(attacker.laser.get("_ramp_time"), 2.0, 0.001)
	attacker.laser.tick(0.41, false)
	assert_eq(attacker.laser.get("_ramp_time"), 0.0)
	attacker.laser.tick(0.125, true)
	assert_almost_eq(attacker.laser.get("_ramp_time"), 0.125, 0.001)
	victim.health.in_safe_zone = true
	_runner(Vector3(0.5, 0, 1))
	await wait_physics_frames(2)
	attacker.laser.tick(0.125, true)
	assert_almost_eq(attacker.laser.get("_ramp_time"), 0.125, 0.001)


func test_continuous_curve_matches_table_for_all_integrities_and_directions() -> void:
	for hp: float in [140.0, 170.0, 200.0, 230.0, 260.0]:
		for multiplier: float in [0.7, 1.0, 1.2]:
			var seconds: float = 2.0 + (hp / multiplier - 24.0) / 16.0
			assert_almost_eq(attacker.laser.integrated_damage(seconds) * multiplier, hp, 0.001)


func test_firing_breaks_spawn_shield_but_not_safe_zone() -> void:
	attacker.health.spawn_shield_s = 3.0
	attacker.laser.tick(0.125, true)
	assert_eq(attacker.health.spawn_shield_s, 0.0)
	attacker.health.in_safe_zone = true
	var before: float = victim.current_integrity
	attacker.laser.tick(1.0, true)
	assert_eq(victim.current_integrity, before)


func test_nonfinite_damage_cannot_corrupt_health_or_attribution() -> void:
	assert_eq(victim.health.apply(null), 0.0)
	var info: DamageInfo = _damage()
	info.direction = Vector3(NAN, 0, 0)
	assert_eq(victim.health.apply(info), 0.0)
	info.direction = Vector3.RIGHT
	info.amount = INF
	assert_eq(victim.health.apply(info), 0.0)
	info.amount = 10.0
	attacker.stats.laser_mult = INF
	assert_eq(victim.health.apply(info), 0.0)
	assert_eq(victim.current_integrity, 200.0)
	assert_null(victim.health.credited_attacker())


func test_death_state_is_final_before_damage_callbacks() -> void:
	watch_signals(EventBus)
	var info: DamageInfo = _damage()
	info.amount = 1000.0
	var nested: Dictionary = {"calls": 0, "damage": -1.0, "dead": false}
	var callback: Callable = func(received: Runner, _info: DamageInfo, _remaining: float) -> void:
		if received == victim and nested.calls == 0:
			nested.calls += 1
			nested.dead = victim.health.destroyed
			nested.damage = victim.health.apply(info)
	EventBus.runner_damaged.connect(callback)
	victim.health.apply(info)
	EventBus.runner_damaged.disconnect(callback)
	assert_true(nested.dead)
	assert_eq(nested.damage, 0.0)
	assert_signal_emit_count(EventBus, "runner_destroyed", 1)


func test_invalid_time_cannot_extend_shield_or_poison_attribution_clock() -> void:
	victim.health.apply(_damage())
	victim.health.spawn_shield_s = 3.0
	victim.health.tick(-100.0)
	victim.health.tick(NAN)
	assert_eq(victim.health.spawn_shield_s, 3.0)
	assert_eq(victim.health.credited_attacker(), attacker)
	victim.health.tick(5.1)
	assert_null(victim.health.credited_attacker())


func test_default_repair_waits_after_damage_then_heals_slowly() -> void:
	var health: HealthComponent = victim.health
	health.apply(_damage())
	var hurt: float = health.current
	var delay: float = Balance.get_f("damage.repair.delay_s")
	health.tick(delay - 0.5)
	assert_eq(health.current, hurt, "Sin reparar antes de la espera")
	health.tick(1.5)
	assert_almost_eq(health.current, hurt + Balance.get_f("damage.repair.per_s"), 0.01)
	health.apply(_damage())
	var again: float = health.current
	health.tick(delay - 0.5)
	assert_eq(health.current, again, "Un golpe nuevo reinicia la espera")
	health.tick(60.0)
	assert_eq(health.current, health.maximum, "Nunca pasa del máximo")
	health.apply(_damage())
	health.repairs = false
	health.tick(60.0)
	assert_lt(health.current, health.maximum, "Los blancos de práctica no se reparan")
