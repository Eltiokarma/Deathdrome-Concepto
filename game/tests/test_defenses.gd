extends GutTest
## Defensas de inventario y triángulo misil > onda > escudo > misil.

const RUNNER := preload("res://entities/runner/runner.tscn")

var arena: Node3D
var shooter: Runner
var rival: Runner


func before_each() -> void:
	arena = add_child_autofree(Node3D.new())
	shooter = RUNNER.instantiate()
	rival = RUNNER.instantiate()
	arena.add_child(shooter)
	arena.add_child(rival)
	for runner: Runner in [shooter, rival]:
		runner.controller = null
		runner.set_physics_process(false)
		runner.get_node("RunnerCamera").set_physics_process(false)
	shooter.reset_at(Vector3.ZERO)
	rival.reset_at(Vector3(0, 0, -5))
	await wait_physics_frames(2)
	# Dispara con tick manual: physics_process encendido solo marca que puede usar armas.
	shooter.set_physics_process(true)
	watch_signals(EventBus)


func test_shield_absorbs_laser_and_missile_but_the_wave_breaks_it() -> void:
	assert_true(DefenseKit.use(rival, &"shield"))
	assert_eq(rival.health.apply(_hit(Enums.DamageType.LASER)), 0.0, "Láser absorbido")
	assert_eq(rival.health.apply(_hit(Enums.DamageType.MISSILE)), 0.0, "Misil absorbido")
	assert_gt(rival.health.apply(_hit(Enums.DamageType.SHOCKWAVE)), 0.0, "La onda pega")
	assert_eq(rival.health.shield_s, 0.0, "Y rompe el escudo")
	assert_signal_emitted(EventBus, "shield_broken")
	assert_gt(rival.health.apply(_hit(Enums.DamageType.MISSILE)), 0.0, "Ya sin escudo")


func test_shield_runs_out() -> void:
	DefenseKit.use(rival, &"shield")
	rival.health.tick(Balance.get_f("defenses.shield.duration_s") + 0.01)
	assert_gt(rival.health.apply(_hit(Enums.DamageType.LASER)), 0.0)


func test_defense_takes_a_slot_and_is_used_with_the_secondary_button() -> void:
	shooter.inventory.add(&"armor_shell")
	shooter.secondary.tick(0.0, true)
	assert_eq(shooter.inventory.slots.size(), 0)
	assert_eq(shooter.health.armor_s, Balance.get_f("defenses.armor_shell.duration_s"))
	assert_signal_emitted_with_parameters(EventBus, "defense_used", [shooter, &"armor_shell"])
	assert_eq(shooter.health.apply(_hit(Enums.DamageType.MISSILE, rival)), 0.0, "Coraza")
	var purge: DamageInfo = _hit(Enums.DamageType.PURGE, null)
	assert_gt(shooter.health.apply(purge), 0.0, "La Purga atraviesa la coraza")


func test_repair_kit_heals_over_time_without_passing_the_maximum() -> void:
	var health: HealthComponent = rival.health
	health.current = health.maximum - 100.0
	var start: float = health.current
	DefenseKit.use(rival, &"repair_kit")
	var heal: float = Balance.get_f("defenses.repair_kit.heal")
	var seconds: float = Balance.get_f("defenses.repair_kit.duration_s")
	health.tick(seconds / 2.0)
	assert_almost_eq(health.current - start, heal / 2.0, 0.5, "Cura por tramos")
	health.tick(seconds)
	assert_almost_eq(health.current - start, heal, 0.5)
	DefenseKit.use(rival, &"repair_kit")
	health.tick(seconds * 2.0)
	assert_eq(health.current, health.maximum, "Nunca pasa del máximo")


func test_decoy_diverts_homing_missiles_and_resets_locks() -> void:
	rival.reset_at(Vector3(0, 0, -30))
	await wait_physics_frames(1)
	shooter.inventory.add(&"missile")
	shooter.inventory.add(&"missile")
	shooter.secondary.tick(shooter.stats.missile_lock_time_s + 0.01, false)
	assert_eq(shooter.missile_lock.locked_target(), rival)
	shooter.secondary.tick(0.0, true)
	var missile: MissileProjectile = get_tree().get_nodes_in_group("weapon_projectiles")[0]
	missile.set_physics_process(false)
	assert_eq(missile.homing_target(), rival)
	shooter.secondary.tick(shooter.stats.missile_lock_time_s + 0.01, false)
	assert_eq(shooter.missile_lock.locked_target(), rival, "Ya fija a por el segundo")
	DefenseKit.use(rival, &"decoy")
	assert_null(missile.homing_target(), "El misil deja de perseguirlo")
	assert_null(shooter.missile_lock.target, "Hay que volver a fijar")
	for _step: int in range(60):
		missile.tick(1.0 / 60.0)
	assert_false(is_instance_valid(missile) and missile.is_inside_tree()
			and missile.is_physics_processing(), "Revienta en la bengala")
	assert_eq(rival.health.current, rival.health.maximum)


func test_wave_charges_before_bursting() -> void:
	shooter.inventory.add(&"shockwave")
	shooter.secondary.tick(0.0, true)
	assert_true(shooter.secondary.is_charging())
	var charge: float = Balance.get_f("weapons.shockwave.charge_s")
	shooter.secondary.tick(charge - 0.05, false)
	assert_eq(rival.health.current, rival.health.maximum, "Aún cargando")
	shooter.secondary.tick(0.1, false)
	assert_lt(rival.health.current, rival.health.maximum, "Estalla al terminar la carga")


func test_missile_hit_cancels_a_charging_wave() -> void:
	shooter.inventory.add(&"shockwave")
	shooter.secondary.tick(0.0, true)
	shooter.health.apply(_hit(Enums.DamageType.MISSILE, rival))
	assert_false(shooter.secondary.is_charging())
	assert_signal_emitted(EventBus, "shockwave_canceled")
	shooter.secondary.tick(1.0, false)
	assert_eq(rival.health.current, rival.health.maximum, "La onda no salió")


func _hit(kind: Enums.DamageType, source: Runner = shooter) -> DamageInfo:
	var info := DamageInfo.new()
	info.type = kind
	info.amount = 20.0
	info.source = source
	info.weapon_id = &"test"
	info.direction = Vector3.RIGHT
	return info
