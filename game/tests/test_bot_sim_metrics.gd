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


func test_arms_at_fight_start_and_unarmed_time_by_cause() -> void:
	var metrics := BotSimMetrics.new()
	var steps: Array[Dictionary] = [
		# Vida 1 de A: sale sin armas, busca, ve a un rival sin haberse armado (pelea 1).
		{"state": "SALIR_HUB", "zone": "hub", "slots": 0, "life_s": 1.0, "sees": true},
		{"state": "BUSCAR_ARMAS", "slots": 0, "life_s": 2.0},
		{"state": "COMBATIR", "slots": 0, "life_s": 3.0, "sees": true},
		# Se arma a los 4 s de vida (dos huecos, uno de ataque) y gasta todo en 2 s.
		{"state": "COMBATIR", "slots": 2, "offense": 1, "life_s": 4.0, "sees": true},
		{"state": "COMBATIR", "slots": 1, "offense": 0, "life_s": 5.0, "sees": true},
		{"state": "COMBATIR", "slots": 0, "life_s": 6.0, "sees": true},
		# 3 s sin ver a nadie; se rearma a los 3 s de quedarse vacío.
		{"state": "CAZAR", "slots": 0, "life_s": 7.0},
		{"state": "BUSCAR_ARMAS", "slots": 0, "life_s": 8.0},
		{"state": "BUSCAR_ARMAS", "slots": 3, "offense": 3, "life_s": 9.0},
		# Vuelve a ver a un rival tras 3 s: pelea 2, con tres huecos.
		{"state": "COMBATIR", "slots": 3, "offense": 3, "life_s": 10.0, "sees": true},
		# Vida 2: reaparece vacío y ve a un rival al salir del hub (pelea 3, recién aparecido).
		{"state": "SALIR_HUB", "slots": 0, "life_s": 1.0, "sees": true},
		{"state": "ESCAPAR", "slots": 0, "life_s": 2.0, "sees": true}]
	for index: int in range(steps.size()):
		metrics.add_sample(1.0, index + 1.0, [_bot("A", Vector3(index * 10.0, 0, -100), "room",
				1, steps[index])])
	var report: Dictionary = metrics.report()
	assert_eq(report.fight_starts, 3, "Ver a un rival en el hub no empieza una pelea")
	assert_almost_eq(report.fight_start_armed_frac, 1.0 / 3.0, 0.001)
	assert_almost_eq(report.fight_start_fresh_frac, 2.0 / 3.0, 0.001)
	assert_almost_eq(report.fight_start_slots, 1.0, 0.01, "0 + 3 + 0 huecos en tres peleas")
	assert_almost_eq(report.fight_start_offense, 1.0, 0.01)
	assert_almost_eq(report.unarmed_frac, 8.0 / 12.0, 0.001)
	var why: Dictionary = report.unarmed_why_frac
	assert_almost_eq(why.fresh_leaving, 2.0 / 12.0, 0.001)
	assert_almost_eq(why.fresh_seeking, 1.0 / 12.0, 0.001)
	assert_almost_eq(why.fresh_combat, 1.0 / 12.0, 0.001)
	assert_almost_eq(why.spent_combat, 1.0 / 12.0, 0.001)
	assert_almost_eq(why.spent_hunting, 1.0 / 12.0, 0.001)
	assert_almost_eq(why.spent_seeking, 1.0 / 12.0, 0.001)
	assert_almost_eq(why.fresh_other, 1.0 / 12.0, 0.001, "ESCAPAR no es ninguna de las cuatro")
	assert_almost_eq(report.first_weapon_s_per_life, 4.0, 0.001, "Solo la vida 1 se armó")
	assert_almost_eq(report.armed_spell_s, 2.0, 0.001, "La racha cortada por la muerte no cuenta")
	assert_almost_eq(report.rearm_s, 3.0, 0.001)
	assert_almost_eq(report.slots_frac["0"], 8.0 / 12.0, 0.001)
	assert_almost_eq(report.slots_frac["3"], 2.0 / 12.0, 0.001)
	assert_almost_eq(report.no_offense_frac, 9.0 / 12.0, 0.001, "Un hueco con defensa no ataca")


func test_finishers_count_the_last_blow() -> void:
	var metrics := BotSimMetrics.new()
	for id: String in ["laser", "missile", "laser"]:
		metrics.add_finisher(id)
	assert_eq(metrics.report().finishers, {"laser": 2.0, "missile": 1.0})


func test_weapon_supply_and_hits_per_secondary() -> void:
	var metrics := BotSimMetrics.new()
	metrics.add_supply(1.0, {1: 9, 2: 18}, {1: 18, 2: 18})
	metrics.add_supply(3.0, {2: 6}, {1: 18, 2: 18})
	for shot: int in range(4):
		metrics.add_secondary_fired("missile")
	metrics.add_secondary_fired("shockwave")
	metrics.add_secondary_hit("missile")
	metrics.add_secondary_hit("shockwave")
	metrics.add_secondary_hit("shockwave")
	metrics.add_secondary_hit("fusion_tower")
	var report: Dictionary = metrics.report()
	assert_almost_eq(report.weapon_available_frac, (27.0 + 18.0) / 144.0, 0.001,
			"Media en el tiempo de armas sin recoger sobre puntos de arma")
	assert_almost_eq(report.weapon_available_by_area["1"], 9.0 / 72.0, 0.001)
	assert_almost_eq(report.weapon_available_by_area["2"], 36.0 / 72.0, 0.001)
	assert_eq(report.secondary_hits_per_shot, {"missile": 0.25, "shockwave": 2.0},
			"Solo las secundarias que dispararon los bots")


func test_plate_presses_are_counted_apart_on_purpose_and_in_passing() -> void:
	var metrics := BotSimMetrics.new()
	assert_eq(metrics.report().plates_on_purpose, 0)
	assert_eq(metrics.report().plates_passing, 0)
	metrics.add_plate(true)
	metrics.add_plate(false)
	metrics.add_plate(false)
	assert_eq(metrics.report().plates_on_purpose, 1)
	assert_eq(metrics.report().plates_passing, 2)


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
	assert_eq(entry.open_rooms.size(), 3, "La ronda 1 abre dos salas y su patio")
	assert_almost_eq(report.alive_bot_s, 42.0, 1.0, "Siete bots vivos seis segundos")
	var zones: Dictionary = report.zone_frac
	assert_almost_eq(zones.hub + zones.corridor + zones.room, 1.0, 0.01)
	assert_gt(zones.corridor + zones.room, 0.0, "En seis segundos alguno salió del hub")
	assert_almost_eq(report.hub_idle_frac, 0.0, 0.001, "Aún dentro del plazo de salida")
	assert_true(simulation.summary().by_round_index.has("1"))
	assert_almost_eq(report.weapon_available_frac, 1.0, 0.1, "Casi todas las armas en su sitio")
	assert_eq(report.weapon_available_by_area.size(), 3, "Solo lo que está abierto")
	assert_lt(report.slots_frac.get("0", 0.0), 0.35,
			"Salen del hub con el arma de su punto de aparición")


func _bot(bot_name: String, position: Vector3, zone: String, area: int,
		extra: Dictionary = {}) -> Dictionary:
	var sample: Dictionary = {"name": bot_name, "position": position, "zone": zone,
			"area": area, "state": "SALIR_HUB", "purposeful": false, "life_s": 0.0,
			"sees": false, "tracks": false, "firing": false}
	sample.merge(extra, true)
	return sample
