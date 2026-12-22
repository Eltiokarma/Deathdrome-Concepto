extends GutTest
## BotScout y el reparto del BotDirector: pickups por longitud de ruta y disputados, pelea
## más conveniente y sala con más rivales. Física real a 60 Hz fijos (--fixed-fps).

const SANDBOX := preload("res://levels/domain_01/penal_altiplano_sandbox.tscn")
const PICKUP_SCENE := preload("res://entities/pickups/pickup.tscn")

var sandbox: Node3D
var clock: RoundManager
var director: BotDirector
var scout: BotScout
var bots: Array[Runner]


func before_each() -> void:
	sandbox = add_child_autofree(SANDBOX.instantiate())
	clock = sandbox.get_node("RoundManager")
	await wait_physics_frames(2)
	bots = sandbox.add_bots(2)
	director = sandbox.director
	scout = director.scout
	sandbox.start_round(1)
	clock.tick(Balance.get_f("round.intro_s") + Balance.get_f("round.countdown_s"))
	for bot: Runner in bots:
		bot.set_physics_process(false)
	# Solo cuentan los pickups que pone cada prueba.
	for pickup: Pickup in get_tree().get_nodes_in_group(&"pickups"):
		pickup.available = false
		pickup.respawn_left = 1000.0


func test_route_length_follows_the_floor_not_the_straight_line() -> void:
	var from: Vector3 = _at(0, 60, 1)
	var to: Vector3 = _at(0, 60, 2)
	var route: float = scout.route_length(from, to)
	assert_true(is_finite(route), "Las salas 1 y 2 están abiertas en la ronda 1")
	assert_gt(route, from.distance_to(to) * 1.2, "De sala a sala se pasa por el hub")
	assert_almost_eq(scout.route_length(_at(90, 50, 2), _at(90, 60, 2)), 10.0, 1.0)


func test_every_greybox_pickup_can_be_reached_by_route() -> void:
	var from: Vector3 = _at(0, 20, 1)
	sandbox.start_round(3)
	for pickup: Pickup in get_tree().get_nodes_in_group(&"pickups"):
		assert_true(is_finite(scout.route_length(from, pickup.global_position)),
				"%s en %s" % [pickup.name, pickup.global_position])


func test_picks_the_weapon_with_the_shortest_route_not_the_closest_in_a_straight_line() -> void:
	# Taller (sala 2): un arma en la cornisa, justo encima pero con la rampa lejos, y otra en
	# el suelo algo más allá.
	_place(bots[0], _at(-20, 47, 2))
	var ledge := Vector3.UP * PenalAltiplanoGreybox.LARGE_LEDGE_HEIGHT
	var above: Pickup = _pickup(_at(-20, 53, 2) + ledge)
	var floor_one: Pickup = _pickup(_at(-5, 40, 2))
	var origin: Vector3 = bots[0].global_position
	assert_lt(origin.distance_to(above.global_position), origin.distance_to(
			floor_one.global_position), "En línea recta gana la de la cornisa")
	assert_gt(scout.route_length(origin, above.global_position), scout.route_length(origin,
			floor_one.global_position), "Por ruta gana la del suelo")
	assert_eq(scout.pick(bots[0], &"weapon", INF), floor_one)
	assert_true(scout.holds(bots[0], floor_one))
	assert_null(scout.pick(bots[0], &"weapon", 5.0), "Fuera del límite de ruta no hay ninguna")
	assert_false(scout.holds(bots[0], floor_one), "Y suelta la reserva")


func test_contested_pickup_goes_to_the_bot_that_arrives_first() -> void:
	var near_one: Pickup = _pickup(_at(90, 60, 2))
	var far_one: Pickup = _pickup(_at(90, 120, 2))
	_place(bots[0], _at(90, 30, 2))
	_place(bots[1], _at(90, 50, 2))
	assert_eq(scout.pick(bots[0], &"weapon", INF), near_one, "Solo, va por la más cercana")
	assert_eq(scout.pick(bots[1], &"weapon", INF), near_one, "El que llega antes se la queda")
	assert_false(scout.holds(bots[0], near_one))
	assert_eq(scout.pick(bots[0], &"weapon", INF), far_one, "El otro no persigue la misma")
	assert_eq(scout.pick(bots[1], &"weapon", INF), near_one, "Y el titular la conserva")
	bots[1].health.destroyed = true
	assert_eq(scout.pick(bots[0], &"weapon", INF), near_one, "Un titular destruido no reserva")
	bots[1].health.destroyed = false


func test_detour_only_takes_a_weapon_that_is_on_the_way() -> void:
	_place(bots[0], _at(90, 60, 2))
	var fight: Vector3 = _at(90, 160, 2)
	var behind: Pickup = _pickup(_at(90, 60 - Balance.get_f("ai.pickups.detour_extra_m") * 0.75, 2))
	var extra: float = Balance.get_f("ai.pickups.detour_extra_m")
	assert_null(scout.pick(bots[0], &"weapon", INF, fight, extra), "A contramano no se desvía")
	assert_eq(scout.pick(bots[0], &"weapon", INF), behind, "Sin destino sí iría por ella")
	var ahead: Pickup = _pickup(_at(84, 120, 2))
	assert_eq(scout.pick(bots[0], &"weapon", INF, fight, extra), ahead, "De camino, la recoge")


func test_unavailable_wrong_kind_closed_room_and_given_up_pickups_are_not_candidates() -> void:
	_place(bots[0], _at(0, 60, 1))
	var taken: Pickup = _pickup(_at(0, 70, 1))
	taken.available = false
	var orb: Pickup = _pickup(_at(0, 80, 1), &"health_orb")
	_pickup(_at(0, 60, 3))
	var weapon: Pickup = _pickup(_at(0, 90, 1))
	assert_eq(scout.candidates(bots[0], &"weapon"), [weapon] as Array[Pickup],
			"Ni recogidos, ni de otro tipo, ni en salas cerradas")
	assert_eq(scout.pick(bots[0], &"health_orb", INF), orb)
	scout.give_up(bots[0], weapon)
	assert_null(scout.pick(bots[0], &"weapon", INF), "Lo dejó por imposible")
	assert_eq(scout.pick(bots[1], &"weapon", INF), weapon, "Otro bot sí puede ir")
	scout.tick(Balance.get_f("ai.pickups.give_up_ban_s") + 1.0)
	assert_eq(scout.candidates(bots[0], &"weapon").size(), 1, "Pasado el plazo vuelve a contar")


func test_fight_point_is_the_best_reachable_fight_and_not_the_one_already_reached() -> void:
	_place(bots[0], _at(0, 60, 1))
	assert_eq(scout.fight_point(bots[0]), Vector3.INF, "Sin ruido no hay pelea")
	director.heat.add(_at(0, 60, 3), 500.0)
	director.heat.add(Vector3.ZERO, 500.0)
	assert_eq(scout.fight_point(bots[0]), Vector3.INF, "Ni salas cerradas ni la zona franca")
	director.heat.add(_at(5, 65, 1), 500.0)
	assert_eq(scout.fight_point(bots[0]), Vector3.INF, "La que tiene encima no cuenta")
	var same_room: Vector3 = _at(0, 170, 1)
	var other_room: Vector3 = _at(0, 60, 2)
	director.heat.add(same_room, 30.0)
	director.heat.add(other_room, 40.0)
	assert_lt(scout.fight_point(bots[0]).distance_to(same_room), 5.0,
			"Algo más de ruido en otra sala no compensa la ruta")
	director.heat.add(other_room, 600.0)
	assert_lt(scout.fight_point(bots[0]).distance_to(other_room), 5.0,
			"Una pelea mucho mayor sí")


func test_fight_behind_a_lit_link_portal_counts_as_near() -> void:
	# Bot al fondo de la sala 1. Dos peleas igual de ruidosas: una en su sala, a unos 130 m,
	# y otra al fondo de la sala 2, a más de 500 m por el hub y a menos de 100 m por el portal.
	_place(bots[0], _at(60, 186, 1))
	var own_room: Vector3 = _at(0, 60, 1)
	var next_room: Vector3 = _at(-60, 186, 2)
	director.heat.add(own_room, 100.0)
	director.heat.add(next_room, 100.0)
	var links: DomainLinkPortals = sandbox.link_portals
	sandbox.greybox.set_gate_open(2, false)
	links.sync_navigation()
	sandbox.greybox.set_gate_open(2, true)
	assert_gt(scout.route_length(bots[0].global_position, next_room), 500.0,
			"Con el enlace apagado solo se llega por el hub")
	assert_lt(scout.fight_point(bots[0]).distance_to(own_room), 5.0, "y gana la de su sala")
	links.sync_navigation()
	assert_lt(scout.route_length(bots[0].global_position, next_room), 100.0,
			"Con el enlace encendido se llega por el portal")
	assert_lt(scout.fight_point(bots[0]).distance_to(next_room), 5.0, "y gana la de la vecina")


func test_damage_kills_and_shots_feed_the_combat_heat() -> void:
	_place(bots[0], _at(0, 60, 1))
	_place(bots[1], _at(0, 90, 1))
	var hit := DamageInfo.new()
	hit.amount = 30.0
	hit.source = bots[0]
	hit.weapon_id = &"laser"
	EventBus.runner_damaged.emit(bots[1], hit, 100.0)
	var foci: Array[Dictionary] = director.heat.foci()
	assert_eq(foci.size(), 1)
	assert_lt(foci[0].position.distance_to(bots[1].global_position), 1.0, "En el sitio de la víctima")
	assert_almost_eq(float(foci[0].heat), 30.0 * Balance.get_f("ai.heat.per_damage"), 0.01)
	var purge := DamageInfo.new()
	purge.amount = 500.0
	EventBus.runner_damaged.emit(bots[1], purge, 100.0)
	assert_almost_eq(float(director.heat.foci()[0].heat), float(foci[0].heat), 0.01,
			"El daño sin autor no es una pelea")
	EventBus.secondary_fired.emit(bots[0], &"missile")
	EventBus.runner_destroyed.emit(bots[1], bots[0], &"missile")
	var total: float = 0.0
	for focus: Dictionary in director.heat.foci():
		total += float(focus.heat)
	assert_almost_eq(total, float(foci[0].heat) + Balance.get_f("ai.heat.shot")
			+ Balance.get_f("ai.heat.kill"), 0.01)


func test_busiest_room_is_never_an_empty_one_and_claim_room_follows_the_fight() -> void:
	_place(bots[0], _at(0, 60, 1))
	_place(bots[1], Vector3(4, 0.1, 4))
	assert_eq(scout.busiest_room(bots[0]), -1, "Con todas las salas vacías no elige")
	sandbox.spawn_targets([Vector2(0, 60), Vector2(10, 60)], 2)
	sandbox.spawn_targets([Vector2(0, 120)], 1)
	await wait_physics_frames(2)
	assert_eq(scout.busiest_room(bots[0]), 2, "La sala con más rivales vivos")
	assert_eq(director.claim_room(bots[0]), 2)
	director.heat.add(_at(0, 150, 1), 200.0)
	assert_eq(director.claim_room(bots[0]), 1, "Una pelea en curso manda sobre el recuento")


func test_bot_without_target_hunts_toward_the_fight_it_hears() -> void:
	var brain: BotBrain = bots[0].controller
	_place(bots[0], _at(0, 60, 1))
	_place(bots[1], Vector3(4, 0.1, 4))
	var fight: Vector3 = _at(0, 100, 2)
	director.heat.add(fight, 300.0)
	for step: int in range(3):
		brain.think(1.0 / 30.0)
	assert_eq(brain.state, BotBrain.State.HUNT, "Sin blanco, va hacia el ruido")
	assert_lt(brain.goal.distance_to(fight), 5.0)
	assert_eq(director.room_of(bots[0]), 2, "Y pasa a contar como bot de esa sala")
	director.heat.clear()
	for step: int in range(40):
		brain.think(1.0 / 30.0)
	assert_eq(brain.state, BotBrain.State.HUNT, "Sigue un momento aunque se apague el ruido")


func test_idle_bot_arms_itself_and_gives_up_a_pickup_it_cannot_reach() -> void:
	var brain: BotBrain = bots[0].controller
	_place(bots[0], _at(0, 60, 1))
	_place(bots[1], Vector3(4, 0.1, 4))
	var weapon: Pickup = _pickup(_at(20, 90, 1))
	weapon.collection_enabled = false
	brain.think(1.0 / 30.0)
	assert_eq(brain.state, BotBrain.State.SEEK_WEAPONS, "Sin nada mejor que hacer, se arma")
	# El bot está inmóvil (física apagada): no avanza hacia el pickup.
	for step: int in range(int(Balance.get_f("ai.pickups.give_up_s") * 30.0) + 40):
		brain.think(1.0 / 30.0)
	assert_ne(brain.state, BotBrain.State.SEEK_WEAPONS, "No se queda buscando lo que no alcanza")
	assert_eq(scout.candidates(bots[0], &"weapon").size(), 0)


func test_hurt_bot_detours_to_a_nearby_health_orb_but_not_past_a_visible_rival() -> void:
	var brain: BotBrain = bots[0].controller
	_place(bots[0], _at(0, 60, 1))
	_place(bots[1], Vector3(4, 0.1, 4))
	for id: int in range(Balance.get_i("inventory.secondary_slots")):
		bots[0].inventory.add(&"missile")
	var orb: Pickup = _pickup(_at(0, 60 + Balance.get_f("ai.pickups.health_route_m") * 0.6, 1),
			&"health_orb")
	assert_eq(brain._detour_state(), -1, "Sano no va por salud")
	bots[0].health.current = bots[0].stats.max_integrity * (
			Balance.get_f("ai.pickups.health_below_frac") - 0.1)
	brain._pickup_wait.clear()
	assert_eq(brain._detour_state(), BotBrain.State.SEEK_WEAPONS, "Tocado, recoge la cercana")
	assert_eq(brain._pickup, orb)


func _at(u: float, d: float, gate: int) -> Vector3:
	var point: Vector2 = sandbox.greybox.room_point(u, d, gate)
	return Vector3(point.x, 0.1, point.y)


func _place(bot: Runner, point: Vector3) -> void:
	bot.reset_at(point, 0.0)
	bot.health.in_safe_zone = director.area_at(point) == 0
	(bot.controller as BotBrain).perception.forget_all()


func _pickup(point: Vector3, kind: StringName = &"weapon") -> Pickup:
	var pickup: Pickup = PICKUP_SCENE.instantiate()
	pickup.kind = kind
	pickup.position = point
	sandbox.add_child(pickup)
	return pickup
