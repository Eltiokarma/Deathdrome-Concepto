extends GutTest
## Métricas de `--bots-sim` (BotSimMetrics): el cálculo con muestras hechas a mano y una
## comprobación corta de que BotSimulation las alimenta con bots de verdad.

const SANDBOX := preload("res://levels/domain_01/penal_altiplano_sandbox.tscn")


func test_metrics_from_hand_made_samples() -> void:
	var metrics := BotSimMetrics.new()
	# 4 s: A y B a 5 m en la sala 1 (amontonados); A ve a B y dispara.
	for second: int in range(4):
		metrics.add_sample(1.0, second + 1.0, [
			_bot("A", Vector3(0, 0, -100), "room", 1, {"sees": true, "tracks": true,
					"firing": true, "life_s": second + 1.0}),
			_bot("B", Vector3(5, 0, -100), "room", 1, {"life_s": second + 1.0})])
	# 4 s: A sigue solo en su sala; B cruza el corredor de la sala 2, lejos.
	for second: int in range(4, 8):
		metrics.add_sample(1.0, second + 1.0, [
			_bot("A", Vector3(0, 0, -100), "room", 1, {"life_s": second + 1.0}),
			_bot("B", Vector3(60, 0, 0), "corridor", 2, {"life_s": second + 1.0})])
	# 2 s: A en el hub pasado el plazo de salida (sin motivo); B en el hub camino del portal.
	for second: int in range(8, 10):
		metrics.add_sample(1.0, second + 1.0, [
			_bot("A", Vector3(0, 0, -20), "hub", 0, {"life_s": second + 1.0}),
			_bot("B", Vector3(0, 0, 20), "hub", 0, {"purposeful": true, "life_s": 1.0,
					"sees": true})])
	metrics.add_crash("A", "wall")
	metrics.add_crash("A", "wall")
	metrics.add_crash("B", "runner")
	for hit: int in range(12):
		metrics.add_laser_hit()
	var report: Dictionary = metrics.report()
	assert_almost_eq(report.alive_bot_s, 20.0, 0.001)
	assert_almost_eq(report.zone_frac.room, 0.6, 0.001, "12 de 20 s de bot en salas")
	assert_almost_eq(report.zone_frac.corridor, 0.2, 0.001)
	assert_almost_eq(report.zone_frac.hub, 0.2, 0.001)
	assert_almost_eq(report.area_frac["1"], 0.6, 0.001)
	assert_almost_eq(report.clumped_frac, 0.4, 0.001, "8 s de bot a menos de 12 m de otro")
	assert_almost_eq(report.clumped_by_zone.room, 0.4, 0.001)
	assert_almost_eq(report.clumped_by_zone.hub, 0.0, 0.001, "A 40 m en el hub no se amontonan")
	assert_almost_eq(report.hub_frac, 0.1, 0.001, "Ir al portal no cuenta como estar en el hub")
	assert_almost_eq(report.hub_idle_frac, 0.1, 0.001)
	assert_almost_eq(report.alone_in_room_frac, 4.0 / 12.0, 0.001)
	assert_almost_eq(report.sees_rival_frac, 0.3, 0.001)
	assert_almost_eq(report.has_target_frac, 0.2, 0.001)
	assert_eq(report.first_contact_s, [1.0, 9.0], "Segundo de ronda del primer rival visto")
	assert_eq(report.bots_without_contact, 0)
	# A lo vio al segundo 1 de su vida; B, en su segunda vida, al segundo 1.
	assert_almost_eq(report.search_s_per_life, 1.0, 0.001)
	assert_eq(report.lives_with_contact, 2)
	assert_almost_eq(report.crashes_per_bot_min.wall, 6.0, 0.001, "2 choques en 1/3 de minuto")
	assert_almost_eq(report.crashes_per_bot_min.runner, 3.0, 0.001)
	assert_almost_eq(report.laser_hits_per_fire_s, 3.0, 0.001, "12 impactos en 4 s de láser")


func test_pickups_unarmed_time_stalls_and_third_runner_joining_a_fight() -> void:
	var metrics := BotSimMetrics.new()
	# 3 s: A (sin secundarias, quieto) dispara a B en la sala 1; C viene por el corredor 2.
	for second: int in range(3):
		metrics.add_sample(1.0, second + 1.0, [
			_bot("A", Vector3(0, 0, -100), "room", 1, {"firing": true, "armed": false}),
			_bot("B", Vector3(40 + second * 10.0, 0, -100), "room", 1),
			_bot("C", Vector3(60 + second * 10.0, 0, 0), "corridor", 2)])
	# 1 s: C llega a la sala 1 (tercero, a los 3 s de empezar la pelea).
	metrics.add_sample(1.0, 4.0, [
		_bot("A", Vector3(0, 0, -100), "room", 1, {"armed": false}),
		_bot("B", Vector3(70, 0, -100), "room", 1),
		_bot("C", Vector3(20, 0, -60), "room", 1)])
	metrics.add_pickup("B", "missile")
	metrics.add_pickup("B", "shield")
	metrics.add_pickup("C", "health_orb")
	var report: Dictionary = metrics.report()
	assert_almost_eq(report.unarmed_frac, 4.0 / 12.0, 0.001, "A pasa sus 4 s sin secundarias")
	assert_almost_eq(report.unarmed_state_frac["SALIR_HUB"], 4.0 / 12.0, 0.001)
	assert_almost_eq(report.stalled_frac, 3.0 / 12.0, 0.001, "A no se mueve en 3 intervalos")
	assert_eq(report.pickups, {"missile": 1.0, "shield": 1.0, "health_orb": 1.0})
	assert_almost_eq(report.weapon_pickups_per_bot, 2.0 / 3.0, 0.01)
	assert_almost_eq(report.health_pickups_per_bot, 1.0 / 3.0, 0.01)
	assert_eq(report.fights, 1)
	assert_eq(report.fights_joined, 1)
	assert_almost_eq(report.fight_join_s, 3.0, 0.001, "De 1 s (empieza) a 4 s (llega C)")


func test_hub_time_inside_the_exit_window_is_not_idle() -> void:
	var metrics := BotSimMetrics.new()
	metrics.add_sample(1.0, 1.0, [_bot("A", Vector3.ZERO, "hub", 0, {"life_s": 2.0})])
	metrics.add_sample(1.0, 2.0, [_bot("A", Vector3.ZERO, "hub", 0,
			{"life_s": BotSimMetrics.HUB_EXIT_S + 1.0})])
	var report: Dictionary = metrics.report()
	assert_almost_eq(report.hub_frac, 1.0, 0.001)
	assert_almost_eq(report.hub_idle_frac, 0.5, 0.001)
	assert_eq(report.bots_without_contact, 1)


func test_summary_groups_rounds_by_round_index() -> void:
	var entries: Array[Dictionary] = [
		{"index": 3, "quota_needed": 4, "open_rooms": [1, 2, 3, 4], "bots": 7, "kills": 14,
				"quota": 1, "metrics": {"sees_rival_frac": 0.2}},
		{"index": 3, "quota_needed": 4, "open_rooms": [1, 2, 3, 4], "bots": 7, "kills": 7,
				"quota": 0, "metrics": {"sees_rival_frac": 0.4}},
		{"index": 1, "quota_needed": 2, "open_rooms": [1, 2], "bots": 7, "kills": 21,
				"quota": 5, "metrics": {"sees_rival_frac": 0.5}}]
	var grouped: Dictionary = BotSimulation.by_round_index(entries)
	assert_eq(grouped["3"].rounds, 2)
	assert_eq(grouped["3"].open_rooms, 4)
	assert_almost_eq(grouped["3"].kills_per_bot, 1.5, 0.001)
	assert_almost_eq(grouped["3"].bots_with_quota, 0.5, 0.001)
	assert_almost_eq(grouped["3"].sees_rival_frac, 0.3, 0.001)
	assert_almost_eq(grouped["1"].kills_per_bot, 3.0, 0.001)


func test_simulation_feeds_metrics_from_real_bots() -> void:
	var sandbox: Node3D = add_child_autofree(SANDBOX.instantiate())
	await wait_physics_frames(2)
	var simulation: BotSimulation = sandbox.start_bot_simulation(1)
	var clock: RoundManager = sandbox.get_node("RoundManager")
	clock.tick(Balance.get_f("round.intro_s") + Balance.get_f("round.countdown_s"))
	await wait_physics_frames(60 * 6)
	clock.finish({"reason": "test"})
	assert_eq(simulation.rounds.size(), 1)
	var entry: Dictionary = simulation.rounds[0]
	var report: Dictionary = entry.metrics
	assert_eq(entry.bots, 7)
	assert_eq(entry.open_rooms.size(), 2, "La ronda 1 abre dos salas")
	assert_almost_eq(report.alive_bot_s, 42.0, 1.0, "Siete bots vivos seis segundos")
	var zones: Dictionary = report.zone_frac
	assert_almost_eq(zones.hub + zones.corridor + zones.room, 1.0, 0.01)
	assert_gt(zones.corridor + zones.room, 0.0, "En seis segundos alguno salió del hub")
	assert_almost_eq(report.hub_idle_frac, 0.0, 0.001, "Aún dentro del plazo de salida")
	assert_true(simulation.summary().by_round_index.has("1"))


func _bot(bot_name: String, position: Vector3, zone: String, area: int,
		extra: Dictionary = {}) -> Dictionary:
	var sample: Dictionary = {"name": bot_name, "position": position, "zone": zone,
			"area": area, "state": "SALIR_HUB", "purposeful": false, "life_s": 0.0,
			"sees": false, "tracks": false, "firing": false}
	sample.merge(extra, true)
	return sample
