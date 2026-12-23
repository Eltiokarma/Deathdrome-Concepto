extends GutTest
## PUR-038: los bots pisan a propósito las placas de antigravedad (BotPlates y el desvío de
## BotBrain). Sección 2-B del Taller: caja u −48…48, d 83…93, placa en (0, 88).

const SANDBOX := preload("res://levels/domain_01/penal_altiplano_sandbox.tscn")
const PICKUP_SCENE := preload("res://entities/pickups/pickup.tscn")
const THINK_S := 1.0 / 30.0

var sandbox: Node3D
var clock: RoundManager
var director: BotDirector
var plates: BotPlates
var bots: Array[Runner]
var button: ZoneButton
var route_m: float
## Pelea dentro de la sección 2-B y sitio desde el que la placa queda de camino.
var fight: Vector3
var start: Vector3


func before_each() -> void:
	sandbox = add_child_autofree(SANDBOX.instantiate())
	clock = sandbox.get_node("RoundManager")
	await wait_physics_frames(2)
	bots = sandbox.add_bots(2)
	director = sandbox.director
	plates = director.plates
	sandbox.start_round(1)
	clock.tick(Balance.get_f("round.intro_s") + Balance.get_f("round.countdown_s"))
	for bot: Runner in bots:
		bot.set_physics_process(false)
	for pickup: Pickup in get_tree().get_nodes_in_group(&"pickups"):
		pickup.available = false
		pickup.respawn_left = 1000.0
	# Las placas no miran solas quién las pisa: cada prueba las pulsa cuando quiere.
	for plate: ZoneButton in get_tree().get_nodes_in_group(&"zone_buttons"):
		plate.set_physics_process(false)
	button = sandbox.greybox.get_node("Antigrav/Button2B")
	route_m = Balance.get_f("ai.antigrav.route_m")
	fight = _at(0, 98, 2)
	start = _at(0, 70, 2)
	_place(bots[0], start)
	_place(bots[1], Vector3(4, 0.1, 4))


func test_picks_a_ready_plate_on_the_way_to_a_fight_inside_its_section() -> void:
	assert_true(BotPlates.is_fight_in_zone(button.zone, fight, 0.0) or BotPlates.is_fight_in_zone(
			button.zone, fight, Balance.get_f("ai.antigrav.fight_margin_m")))
	assert_eq(plates.pick(bots[0], fight, route_m), button)
	assert_eq(plates.held(bots[0]), button)
	assert_true(plates.is_seeking(bots[0], button.zone))
	assert_false(plates.is_seeking(bots[1], button.zone), "El otro bot no iba a por ella")
	assert_null(plates.pick(bots[0], Vector3.INF, route_m), "Sin pelea a la vista, ninguna")
	assert_false(plates.is_seeking(bots[0], button.zone), "Y suelta la reserva")
	assert_null(plates.pick(bots[0], fight, 5.0), "Fuera del tope de ruta, ninguna")
	var elsewhere: Vector3 = _at(0, 88 + Balance.get_f("ai.antigrav.fight_margin_m") + 40.0, 2)
	assert_null(plates.pick(bots[0], elsewhere, route_m),
			"Una pelea fuera de la sección no justifica encenderla")


func test_does_not_turn_back_for_a_plate_that_is_not_on_the_way() -> void:
	# El bot ya pasó la placa (d 88) y la pelea sigue delante, dentro de la sección.
	var extra: float = Balance.get_f("ai.antigrav.extra_m")
	_place(bots[0], _at(extra + 10.0, 91, 2))
	var ahead: Vector3 = _at(extra + 30.0, 91, 2)
	assert_true(BotPlates.is_fight_in_zone(button.zone, ahead, 0.0))
	assert_lt(director.scout.route_length(bots[0].global_position, button.global_position),
			route_m, "La placa está dentro del tope: lo que falla es el rodeo")
	assert_null(plates.pick(bots[0], ahead, route_m))


func test_respects_the_plate_that_is_active_or_cooling_down() -> void:
	assert_eq(plates.pick(bots[0], fight, route_m), button)
	assert_true(button.press(bots[0]))
	assert_null(plates.held(bots[0]), "Encendida: ya no hay nada que pisar")
	assert_null(plates.pick(bots[0], fight, route_m), "No insiste con la sección activa")
	button.zone.deactivate()
	button.tick(0.1)
	assert_eq(button.state, ZoneButton.State.COOLDOWN)
	assert_null(plates.pick(bots[0], fight, route_m), "Ni mientras se enfría")
	button.tick(Balance.get_f("antigrav.cooldown_s") + 0.1)
	assert_eq(button.state, ZoneButton.State.READY)
	assert_eq(plates.pick(bots[0], fight, route_m), button, "Lista otra vez, vuelve a valer")


func test_one_bot_per_plate_and_gives_up_what_it_cannot_reach() -> void:
	_place(bots[1], _at(0, 75, 2))
	assert_eq(plates.pick(bots[0], fight, route_m), button)
	assert_null(plates.pick(bots[1], fight, route_m), "Dos bots no van a la misma placa")
	plates.release(bots[0])
	assert_eq(plates.pick(bots[1], fight, route_m), button)
	plates.release(bots[1])
	assert_eq(plates.pick(bots[0], fight, route_m), button)
	plates.tick(Balance.get_f("ai.antigrav.give_up_s") + 0.1)
	assert_eq(plates.pick(bots[0], fight, route_m), button, "Reelegirla no reinicia el plazo")
	assert_null(plates.held(bots[0]), "Pasado el plazo sin pisarla, la deja")
	assert_null(plates.pick(bots[0], fight, route_m), "Y no la reintenta enseguida")
	plates.tick(Balance.get_f("ai.antigrav.retry_s") + 0.1)
	assert_eq(plates.pick(bots[0], fight, route_m), button)


func test_bot_heading_to_a_fight_in_the_section_detours_to_its_plate() -> void:
	var brain: BotBrain = bots[0].controller
	director.heat.add(fight, 300.0)
	brain.think(THINK_S)
	assert_eq(brain.state, BotBrain.State.SEEK_WEAPONS, "Se desvía a la placa")
	assert_lt(brain.goal.distance_to(button.global_position), 0.5)
	assert_true(plates.is_seeking(bots[0], button.zone))
	# La pisa: la sección se enciende y el bot sigue hacia la pelea.
	assert_true(button.press(bots[0]))
	brain.think(THINK_S)
	assert_eq(brain.state, BotBrain.State.HUNT)
	assert_gt(brain.goal.distance_to(button.global_position), 5.0)
	# Con la sección activa o enfriándose no vuelve a por la placa.
	for step: int in range(int(3.0 / THINK_S)):
		brain.think(THINK_S)
		assert_ne(brain.state, BotBrain.State.SEEK_WEAPONS)


func test_bot_without_a_fight_in_the_section_leaves_the_plate_alone() -> void:
	var brain: BotBrain = bots[0].controller
	for step: int in range(40):
		brain.think(THINK_S)
		assert_ne(brain.state, BotBrain.State.SEEK_WEAPONS, "Sin pelea no enciende nada")
	assert_eq(button.state, ZoneButton.State.READY)


func test_supplies_retreat_and_quota_come_before_the_plate() -> void:
	var brain: BotBrain = bots[0].controller
	director.heat.add(fight, 300.0)
	# Un arma cerca y un slot libre: primero se arma.
	var weapon: Pickup = _pickup(_at(10, 70, 2))
	weapon.collection_enabled = false
	brain.think(THINK_S)
	assert_eq(brain.state, BotBrain.State.SEEK_WEAPONS)
	assert_eq(brain._pickup, weapon, "Va por el arma, no por la placa")
	assert_false(plates.is_seeking(bots[0], button.zone))
	weapon.available = false
	# Malherido con un orbe: retirada.
	var orb: Pickup = _pickup(_at(-10, 70, 2), &"health_orb")
	orb.collection_enabled = false
	bots[0].health.current = bots[0].stats.max_integrity * (
			Balance.get_f("ai.states.retreat_below_frac") - 0.05)
	brain._pickup_wait.clear()
	brain.think(THINK_S)
	assert_eq(brain.state, BotBrain.State.RETREAT)
	assert_eq(brain._pickup, orb)
	orb.available = false
	bots[0].health.current = bots[0].stats.max_integrity
	# Con la cuota hecha va al portal.
	director.progress._kills[bots[0].get_instance_id()] = clock.quota
	brain._pickup_wait.clear()
	brain.think(THINK_S)
	assert_eq(brain.state, BotBrain.State.ESCAPE)
	assert_false(plates.is_seeking(bots[0], button.zone))


func test_a_visible_rival_closer_than_the_plate_keeps_the_bot_fighting() -> void:
	var brain: BotBrain = bots[0].controller
	# El rival, entre el bot y la placa, a la vista y dentro de la sección.
	_place(bots[1], _at(0, 84, 2))
	_face(bots[0], bots[1].global_position)
	await wait_physics_frames(2)
	brain.think(THINK_S)
	assert_true(brain.perception.can_see(bots[1]), "Lo tiene delante")
	assert_eq(brain.state, BotBrain.State.COMBAT, "Pelea; la placa queda más lejos que él")
	assert_false(plates.is_seeking(bots[0], button.zone))


func test_simulation_counts_plates_pressed_on_purpose_apart_from_passing_ones() -> void:
	var simulation := BotSimulation.new()
	sandbox.add_child(simulation)
	simulation.setup(sandbox, 1)
	sandbox.start_round(1)
	clock.tick(Balance.get_f("round.intro_s") + Balance.get_f("round.countdown_s"))
	_place(bots[0], start)
	var other: ZoneButton = sandbox.greybox.get_node("Antigrav/Button2A")
	assert_true(other.press(bots[1]), "De paso: nadie iba a por ella")
	assert_eq(plates.pick(bots[0], fight, route_m), button)
	assert_true(button.press(bots[0]), "A propósito")
	clock.finish({"reason": "test"})
	var report: Dictionary = simulation.rounds[0].metrics
	assert_eq(report.plates_on_purpose, 1)
	assert_eq(report.plates_passing, 1)


func _at(u: float, d: float, gate: int) -> Vector3:
	var point: Vector2 = sandbox.greybox.room_point(u, d, gate)
	return Vector3(point.x, 0.1, point.y)


func _place(bot: Runner, point: Vector3) -> void:
	bot.reset_at(point, 0.0)
	bot.health.in_safe_zone = director.area_at(point) == 0
	(bot.controller as BotBrain).perception.forget_all()


func _face(bot: Runner, point: Vector3) -> void:
	var flat := Vector3(point.x, bot.global_position.y, point.z)
	bot.look_at(flat, Vector3.UP)


func _pickup(point: Vector3, kind: StringName = &"weapon") -> Pickup:
	var pickup: Pickup = PICKUP_SCENE.instantiate()
	pickup.kind = kind
	pickup.position = point
	sandbox.add_child(pickup)
	return pickup
