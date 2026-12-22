extends GutTest
## Memoria de salto: un bot que acaba de saltar por un portal de enlace no cuenta con ese
## enlace durante `ai.link_memory_s` (DomainNavigation.remember_jump), ni para conducir ni
## para decidir adónde va. Física real a 60 Hz fijos (--fixed-fps). Las posiciones salen de
## los portales de la red, no de cotas fijas: los portales pueden moverse.

const SANDBOX := preload("res://levels/domain_01/penal_altiplano_sandbox.tscn")
const STEP := 1.0 / 60.0
## Metros hacia dentro de la sala, desde el puesto de salida, del punto «cerca del portal».
const INSIDE_M := 30.0

var sandbox: Node3D
var greybox: PenalAltiplanoGreybox
var links: DomainLinkPortals
var navigation: DomainNavigation
var bots: Array[Runner] = []


func before_each() -> void:
	sandbox = add_child_autofree(SANDBOX.instantiate())
	greybox = sandbox.get_node("Greybox")
	links = sandbox.link_portals
	(sandbox.get_node("Runner") as Runner).set_physics_process(false)
	links.set_physics_process(false)
	await wait_physics_frames(2)
	bots = sandbox.add_bots(2)
	for bot: Runner in bots:
		bot.set_physics_process(false)
	navigation = sandbox.director.navigation
	navigation.set_physics_process(false)
	greybox.set_gate_open(3, true)
	links.sync_navigation()


## La máscara de capas de la consulta deja fuera un enlace y solo ese (Godot 4.6.3).
func test_layer_mask_of_a_query_filters_a_single_link() -> void:
	var from: Vector3 = _near(2, 1)
	var to: Vector3 = _near(1, 2)
	var query := NavigationPathQueryParameters3D.new()
	var result := NavigationPathQueryResult3D.new()
	query.map = navigation.get_map()
	query.metadata_flags = NavigationPathQueryParameters3D.PATH_METADATA_INCLUDE_TYPES
	query.start_position = from
	query.target_position = to
	# Una consulta nueva solo mira la primera capa (la de la malla): no ve ningún enlace.
	NavigationServer3D.query_path(query, result)
	assert_eq(_link_steps(result), 0, "Con la capa de la malla sola no hay enlaces")
	query.navigation_layers = DomainNavigation.ALL_LAYERS
	NavigationServer3D.query_path(query, result)
	assert_eq(_link_steps(result), 1, "Con todas las capas, la ruta salta por el enlace 1↔2")
	# El primer enlace con bocas va en la capa siguiente a la de la malla.
	query.navigation_layers = DomainNavigation.ALL_LAYERS & ~(DomainNavigation.MESH_LAYER << 1)
	NavigationServer3D.query_path(query, result)
	assert_eq(_link_steps(result), 0, "Sin la capa del enlace 1↔2, la ruta no lo toma")
	assert_lt(result.path[-1].distance_to(to), 1.0, "y aun así llega, rodeando por el hub")
	query.start_position = _near(2, 3)
	query.target_position = _near(3, 2)
	NavigationServer3D.query_path(query, result)
	assert_eq(_link_steps(result), 1, "El enlace 2↔3 va en otra capa y sigue en la ruta")


func test_after_a_jump_neither_route_nor_length_use_that_link_until_memory_expires() -> void:
	var bot: Runner = bots[0]
	var landing: Vector3 = links.portal(2, 1).exit_point()
	var left: Vector3 = _near(1, 2)
	var mouth: Vector3 = links.portal(2, 1).global_position
	var by_link: float = navigation.route_length(landing, left, bot)
	assert_lt(by_link, 100.0, "Antes de saltar, lo de la otra sala queda cerca por el portal")
	assert_almost_eq(navigation.path(landing, left, bot)[-1], mouth, Vector3.ONE * 0.01)
	_jump(bot, 1, 2)
	assert_true(navigation.remembered_link(bot).is_valid(), "El salto queda apuntado")
	var by_hub: float = navigation.route_length(landing, left, bot)
	assert_gt(by_hub, 400.0, "Tras saltar, la sala que dejó le queda tan lejos como por el hub")
	assert_gt(navigation.route_length(left, landing, bot), 400.0, "En los dos sentidos")
	var route: PackedVector3Array = navigation.path(landing, left, bot)
	assert_false(route.is_empty(), "Sigue habiendo camino")
	assert_almost_eq(_length(route), by_hub, 1.0, "y es el del hub, sin tramo de enlace")
	assert_gt(_clearance(route, mouth), Balance.get_f("link_portals.radius_m"),
			"La ruta que conduce no pisa la boca por la que salió")
	var memory: float = Balance.get_f("ai.link_memory_s")
	navigation.tick(memory - 0.5)
	assert_gt(navigation.route_length(landing, left, bot), 400.0, "Dura todo el plazo")
	navigation.tick(1.0)
	assert_false(navigation.remembered_link(bot).is_valid(), "Pasado el plazo, se olvida")
	assert_almost_eq(navigation.route_length(landing, left, bot), by_link, 0.01)
	assert_almost_eq(navigation.path(landing, left, bot)[-1], mouth, Vector3.ONE * 0.01,
			"y la ruta vuelve a acabar dentro de la boca")
	gut.p("Del portal 2 → 1 a la sala 1: %.0f m por el enlace, %.0f m con memoria de salto"
			% [by_link, by_hub])


func test_other_bots_and_other_links_are_not_affected() -> void:
	var bot: Runner = bots[0]
	var other: Runner = bots[1]
	var landing: Vector3 = links.portal(2, 1).exit_point()
	var left: Vector3 = _near(1, 2)
	var onward: Vector3 = _near(3, 2)
	var free: float = navigation.route_length(landing, left)
	var free_onward: float = navigation.route_length(landing, onward)
	_jump(bot, 1, 2)
	assert_almost_eq(navigation.route_length(landing, left, other), free, 0.01,
			"Otro bot sigue contando con el enlace")
	assert_almost_eq(navigation.route_length(landing, left), free, 0.01,
			"y una consulta sin viajero también")
	assert_almost_eq(navigation.path(landing, left, other)[-1],
			links.portal(2, 1).global_position, Vector3.ONE * 0.01)
	assert_almost_eq(navigation.route_length(landing, onward, bot), free_onward, 0.01,
			"El enlace 2↔3 sigue abierto para el que saltó por el 1↔2")
	assert_almost_eq(navigation.path(_near(2, 3), onward, bot)[-1],
			links.portal(2, 3).global_position, Vector3.ONE * 0.01)
	# Un salto nuevo sustituye al anterior: solo se recuerda el último enlace.
	_jump(bot, 2, 3)
	assert_almost_eq(navigation.route_length(landing, left, bot), free, 0.01)
	assert_gt(navigation.route_length(links.portal(3, 2).exit_point(), _near(2, 3), bot), 400.0)


## Decisiones: una pelea fuerte en la sala que dejó y otra más floja en la sala nueva. Sin
## memoria gana la que dejó (a 20 m de coste por el portal); con memoria, la de la sala nueva.
func test_fight_and_weapon_choices_stop_pointing_back_through_the_link() -> void:
	var bot: Runner = bots[0]
	var scout: BotScout = sandbox.director.scout
	var behind: Vector3 = _near(1, 2)
	var ahead: Vector3 = sandbox.director.room_center(2)
	_jump(bot, 1, 2)
	navigation.tick(Balance.get_f("ai.link_memory_s") + 1.0)
	sandbox.director.heat.add(behind, 10.0)
	sandbox.director.heat.add(ahead, 5.0)
	assert_eq(greybox.area_at(scout.fight_point(bot)), 1, "Sin memoria, la pelea de la sala 1")
	# Solo queda en juego el arma de la sala 1 más cercana por el portal. El límite es su
	# distancia en línea recta: por el enlace cuesta menos y por el hub, más.
	var weapon: Pickup = _nearest_weapon(bot, 1)
	var limit: float = bot.global_position.distance_to(weapon.global_position) + 10.0
	for pickup: Pickup in scout.candidates(bot, &"weapon"):
		if pickup != weapon:
			scout.give_up(bot, pickup)
	assert_eq(scout.pick(bot, &"weapon", limit), weapon, "y el arma del otro lado")
	_jump(bot, 1, 2)
	assert_eq(greybox.area_at(scout.fight_point(bot)), 2, "Recién saltado, la de la sala 2")
	assert_null(scout.pick(bot, &"weapon", limit), "y esa arma ya no le queda a mano")
	navigation.tick(Balance.get_f("ai.link_memory_s") + 1.0)
	assert_eq(scout.pick(bot, &"weapon", limit), weapon, "Pasado el plazo, vuelve a valer")


## Un bot real cruza 1 → 2 y, nada más llegar, su destino pasa a estar en la sala que dejó,
## junto al portal: no vuelve a saltar mientras dura la memoria; después sí.
func test_real_bot_does_not_jump_back_within_the_memory_window() -> void:
	var bot: Runner = bots[0]
	var brain: BotBrain = bot.controller
	bot.controller = null
	bot.set_physics_process(true)
	links.set_physics_process(true)
	navigation.set_physics_process(true)
	var entry: LinkPortal = links.portal(1, 2)
	var back: Vector3 = _near(1, 2)
	var toward: Vector3 = entry.global_position - back
	bot.reset_at(back + Vector3.UP * 0.1, atan2(-toward.x, -toward.z))
	await wait_physics_frames(2)
	var memory: float = Balance.get_f("ai.link_memory_s")
	var jumped_at: int = -1
	var returned_at: int = -1
	var areas_in_window: Array[int] = []
	for frame: int in range(int(60 * (memory + 40.0))):
		var input := InputFrame.new()
		brain._repath_left -= STEP
		# Hasta que salta va a la sala 2; desde entonces, de vuelta al punto de partida.
		brain._drive(input, _near(2, 1) if jumped_at < 0 else back)
		brain._unstick(input, STEP)
		bot.input_frame = input
		await wait_physics_frames(1)
		if jumped_at < 0 and links.teleports == 1:
			jumped_at = frame
		elif jumped_at >= 0 and frame - jumped_at < int(60 * (memory - 0.5)):
			var area: int = greybox.area_at(bot.global_position)
			if area not in areas_in_window:
				areas_in_window.append(area)
			assert_eq(links.teleports, 1, "Sin segundo salto dentro del plazo")
			if links.teleports != 1:
				break
		elif links.teleports == 2:
			returned_at = frame
			break
	assert_gt(jumped_at, 0, "El bot cruza el portal 1 → 2")
	assert_does_not_have(areas_in_window, 1, "Durante el plazo no vuelve a la sala 1")
	assert_gt(returned_at, jumped_at, "Pasado el plazo, vuelve por el enlace")
	assert_eq(greybox.area_at(bot.global_position), 1)
	gut.p("Saltó en el fotograma %d y volvió %.1f s después (plazo %.0f s)" % [
			jumped_at, (returned_at - jumped_at) * STEP, memory])


## Vigilancia de bocas: lo que el bot haga sin seguir una ruta que acabe en la boca (duelo,
## esquiva, desatasco) no debe meterlo en ella.
func test_guard_steers_away_from_a_mouth_the_route_does_not_take() -> void:
	var bot: Runner = bots[0]
	var brain: BotBrain = bot.controller
	var portal: LinkPortal = links.portal(1, 2)
	var mouth: Vector3 = portal.global_position
	bot.reset_at(portal.exit_point() + portal.normal() * 2.0 + Vector3.UP * 0.1,
			portal.exit_yaw() + PI)
	bot.velocity = -portal.normal() * 10.0
	var frame := InputFrame.new()
	frame.throttle = 1.0
	brain._avoid_mouths(frame)
	assert_ne(frame.steering, 0.0, "Con la boca delante y sin ruta hacia ella, gira")
	assert_lte(frame.throttle, 0.4, "y suelta gas")
	frame = InputFrame.new()
	frame.throttle = 1.0
	brain._mouth_goal = mouth
	brain._avoid_mouths(frame)
	assert_eq(frame.steering, 0.0, "Si su ruta acaba en esa boca, entra sin estorbo")
	assert_eq(frame.throttle, 1.0)
	brain._mouth_goal = Vector3.INF
	bot.velocity = portal.normal() * 10.0
	bot.rotation.y = portal.exit_yaw()
	brain._avoid_mouths(frame)
	assert_eq(frame.steering, 0.0, "Alejándose de la boca no hay nada que evitar")
	bot.velocity = -portal.normal() * 10.0
	bot.rotation.y = portal.exit_yaw() + PI
	greybox.set_gate_open(2, false)
	links.sync_navigation()
	brain._avoid_mouths(frame)
	assert_eq(frame.steering, 0.0, "Un portal apagado no teletransporta: no se esquiva")


func test_real_bot_pushed_straight_at_a_mouth_does_not_enter_it() -> void:
	var bot: Runner = bots[0]
	var brain: BotBrain = bot.controller
	bot.controller = null
	bot.set_physics_process(true)
	links.set_physics_process(true)
	var portal: LinkPortal = links.portal(1, 2)
	bot.reset_at(portal.exit_point() + portal.normal() * 20.0 + Vector3.UP * 0.1,
			portal.exit_yaw() + PI)
	await wait_physics_frames(2)
	var closest: float = INF
	for frame: int in range(60 * 6):
		# Como en un duelo: gas a fondo hacia donde mira, sin ruta.
		var input := InputFrame.new()
		input.throttle = 1.0
		brain._avoid_mouths(input)
		bot.input_frame = input
		await wait_physics_frames(1)
		var gap: Vector3 = bot.global_position - portal.global_position
		closest = minf(closest, Vector2(gap.x, gap.z).length())
	assert_eq(links.teleports, 0, "No salta")
	assert_gt(closest, Balance.get_f("link_portals.radius_m"), "Nunca entró en la boca")
	gut.p("Pasó a %.1f m del centro de la boca" % closest)


## Punto de la malla dentro de `room`, INSIDE_M por delante del portal que lleva a `target`.
func _near(room: int, target: int) -> Vector3:
	var portal: LinkPortal = links.portal(room, target)
	return navigation.closest_point(portal.exit_point() + portal.normal() * INSIDE_M)


## Salto real de `bot` por el portal `from` → `to`.
func _jump(bot: Runner, from: int, to: int) -> void:
	var entry: LinkPortal = links.portal(from, to)
	bot.reset_at(entry.global_position + Vector3.UP * 0.1)
	entry.cooldowns.clear()
	assert_true(entry.teleport(bot), "Salto %d → %d" % [from, to])


func _nearest_weapon(bot: Runner, room: int) -> Pickup:
	var best: Pickup
	var best_reach: float = INF
	for pickup: Pickup in sandbox.director.scout.candidates(bot, &"weapon"):
		var reach: float = navigation.route_length(bot.global_position, pickup.global_position)
		if greybox.area_at(pickup.global_position) == room and reach < best_reach:
			best = pickup
			best_reach = reach
	return best


## Tramos de enlace de una consulta directa al servidor.
func _link_steps(result: NavigationPathQueryResult3D) -> int:
	return result.path_types.count(NavigationPathQueryResult3D.PATH_SEGMENT_TYPE_LINK)


func _length(route: PackedVector3Array) -> float:
	var total: float = 0.0
	for index: int in range(1, route.size()):
		total += route[index - 1].distance_to(route[index])
	return total


## Distancia horizontal mínima de los tramos de la ruta a `point`.
func _clearance(route: PackedVector3Array, point: Vector3) -> float:
	var flat := Vector2(point.x, point.z)
	var closest: float = INF
	for index: int in range(1, route.size()):
		var a := Vector2(route[index - 1].x, route[index - 1].z)
		var b := Vector2(route[index].x, route[index].z)
		closest = minf(closest, Geometry2D.get_closest_point_to_segment(flat, a, b).distance_to(
				flat))
	return closest
