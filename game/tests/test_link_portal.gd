extends GutTest
## Portales de enlace entre salas (LinkPortal + DomainLinkPortals) sobre el greybox oficial
## del Penal Altiplano. Física real a 60 Hz fijos (--fixed-fps).

const SANDBOX := preload("res://levels/domain_01/penal_altiplano_sandbox.tscn")
const RUNNER := preload("res://entities/runner/runner.tscn")
const PILOT := preload("res://entities/pilot/pilot.tscn")
const STEP := 1.0 / 60.0
## Pista libre exigida por delante del último puesto de salida.
const RUNWAY_M := 10.0

var sandbox: Node3D
var greybox: PenalAltiplanoGreybox
var clock: RoundManager
var runner: Runner
var links: DomainLinkPortals


func before_each() -> void:
	sandbox = add_child_autofree(SANDBOX.instantiate())
	greybox = sandbox.get_node("Greybox")
	clock = sandbox.get_node("RoundManager")
	runner = sandbox.get_node("Runner")
	links = sandbox.link_portals
	runner.set_physics_process(false)
	links.set_physics_process(false)
	await wait_physics_frames(2)


func test_ring_has_two_portals_per_room_paired_both_ways() -> void:
	assert_eq(links.portals.size(), 8)
	for gate: int in greybox.GATES:
		var following: int = gate % 4 + 1
		var out: LinkPortal = links.portal(gate, following)
		var back: LinkPortal = links.portal(following, gate)
		assert_not_null(out, "Sala %d → %d" % [gate, following])
		assert_eq(out.partner, back)
		assert_eq(back.partner, out)
		assert_eq(out.color, back.color, "Un color por enlace")
		assert_eq(greybox.area_at(out.global_position), gate)
		assert_eq(out.label_text(), "→ SALA %d" % following)
		var local: Vector2 = greybox.LINK_PORTALS[gate]["next"]
		assert_gt(local.x, 0.0, "El portal a la sala siguiente está en el lado u > 0")
		assert_lt(greybox.LINK_PORTALS[gate]["prev"].x, 0.0)
		assert_between(local.y, 150.0, 204.0, "Al fondo de la sala")
		# Mira hacia el eje de la sala.
		var axis: Vector3 = greybox.GATES[gate]
		var inward: Vector3 = -axis.cross(Vector3.UP)
		assert_gt(out.normal().dot(inward), 0.99)


func test_teleports_runner_keeping_speed_and_facing_out() -> void:
	var entry: LinkPortal = links.portal(1, 2)
	var exit: LinkPortal = links.portal(2, 1)
	var tracker: AreaTracker = sandbox.get_node("AreaTracker")
	_place(entry.global_position, 0.3, 17.0)
	tracker.refresh()
	assert_eq(tracker.area_of(runner), 1)
	var integrity: float = runner.health.current
	watch_signals(EventBus)
	links.tick(STEP)
	assert_almost_eq(runner.global_position.x, exit.exit_point().x, 0.01)
	assert_almost_eq(runner.global_position.z, exit.exit_point().z, 0.01)
	assert_almost_eq(runner.global_position.y, 0.3, 0.01, "Misma altura sobre el suelo")
	var forward: Vector3 = -runner.global_basis.z
	assert_gt(forward.dot(exit.normal()), 0.999, "Sale mirando hacia fuera del portal")
	assert_almost_eq(runner.velocity.length(), 17.0, 0.01, "Conserva la rapidez")
	assert_gt(runner.velocity.normalized().dot(exit.normal()), 0.999)
	assert_eq(runner.health.current, integrity, "No es una reaparición")
	assert_signal_emitted_with_parameters(EventBus, "runner_teleported", [runner, 1, 2])
	assert_eq(links.teleports, 1)
	tracker.refresh()
	assert_eq(tracker.area_of(runner), 2, "Cuenta en la sala nueva")
	assert_false(exit.contains(runner.global_position), "Sale fuera del cilindro de entrada")


func test_slow_runner_leaves_at_minimum_exit_speed() -> void:
	_place(links.portal(3, 4).global_position, 0.0, 1.0)
	links.tick(STEP)
	assert_eq(greybox.area_at(runner.global_position), 4)
	assert_almost_eq(runner.velocity.length(),
			Balance.get_f("link_portals.min_exit_speed_mps"), 0.01)


func test_cooldown_prevents_bouncing_back() -> void:
	var entry: LinkPortal = links.portal(1, 2)
	var exit: LinkPortal = links.portal(2, 1)
	_place(entry.global_position, 0.0, 12.0)
	links.tick(STEP)
	assert_eq(greybox.area_at(runner.global_position), 2)
	# Vuelve a meterse en el portal de llegada antes de que acabe el enfriamiento.
	_place(exit.global_position, 0.0, 12.0)
	var cooldown: float = Balance.get_f("link_portals.cooldown_s")
	links.tick(cooldown * 0.5)
	assert_eq(greybox.area_at(runner.global_position), 2, "Sin rebote")
	assert_gt(exit.cooldown_left(runner), 0.0)
	assert_false(links.portal(2, 3).accepts(runner), "El enfriamiento vale para toda la red")
	links.tick(cooldown * 0.5 + STEP)
	assert_eq(greybox.area_at(runner.global_position), 1, "Pasado el enfriamiento, salta")


func test_inactive_while_either_room_is_closed() -> void:
	var expected := {1: [1], 2: [1, 2], 3: [1, 2, 3, 4]}
	for round_index: int in expected:
		sandbox.start_round(round_index)
		await wait_physics_frames(2)
		for gate: int in greybox.GATES:
			var following: int = gate % 4 + 1
			var open: bool = gate in expected[round_index]
			assert_eq(links.portal(gate, following).is_active(), open,
					"R%d enlace %d↔%d" % [round_index, gate, following])
			assert_eq(links.portal(following, gate).is_active(), open)
			assert_eq(links.portal(gate, following).get_node("Veil").visible, open,
					"Apagado se ve apagado")
	sandbox.start_round(1)
	await wait_physics_frames(2)
	# Sala 2 abierta, sala 3 cerrada: el portal 2 → 3 no lleva a nadie a la sala cerrada.
	var closed: LinkPortal = links.portal(2, 3)
	_place(closed.global_position, 0.0, 15.0)
	links.tick(STEP)
	assert_eq(greybox.area_at(runner.global_position), 2)
	assert_eq(links.teleports, 0)
	assert_eq(closed.get_node("Label").text, "SALA 3 · APAGADO")


func test_purge_switches_every_portal_off() -> void:
	sandbox.start_round(3)
	clock.tick(Balance.get_f("round.intro_s") + Balance.get_f("round.countdown_s") + 0.001)
	assert_eq(clock.state, RoundManager.State.PLAYING)
	for portal: LinkPortal in links.portals:
		assert_true(portal.is_active())
	clock.tick(Balance.get_f("round.duration_s") + 1.0)
	assert_eq(clock.state, RoundManager.State.PURGE)
	for portal: LinkPortal in links.portals:
		assert_false(portal.is_active(), "%s apagado en la Purga" % portal.name)
	_place(links.portal(1, 2).global_position, 0.0, 15.0)
	links.tick(STEP)
	assert_eq(greybox.area_at(runner.global_position), 1, "Nadie salta durante la Purga")
	assert_eq(links.teleports, 0)


func test_busy_exit_uses_next_slot_and_never_stacks_runners() -> void:
	var entry: LinkPortal = links.portal(1, 2)
	var exit: LinkPortal = links.portal(2, 1)
	var blockers: Array[Runner] = []
	for slot: int in range(LinkPortal.EXIT_SLOTS):
		var blocker: Runner = RUNNER.instantiate()
		sandbox.add_child(blocker)
		blocker.set_physics_process(false)
		blocker.global_position = Vector3(0, 0.1, 30.0 + 5.0 * slot)
		blockers.append(blocker)
	blockers[0].global_position = exit.exit_point(0) + Vector3.UP * 0.1
	_place(entry.global_position, 0.0, 15.0)
	links.tick(STEP)
	assert_almost_eq(runner.global_position.distance_to(exit.exit_point(1)), 0.1, 0.01,
			"Con el primer puesto ocupado sale por el segundo")
	assert_gt(runner.global_position.distance_to(blockers[0].global_position), 2.4,
			"Más de un casco de separación")
	for slot: int in range(LinkPortal.EXIT_SLOTS):
		blockers[slot].global_position = exit.exit_point(slot) + Vector3.UP * 0.1
	links.tick(Balance.get_f("link_portals.cooldown_s") + STEP)
	_place(entry.global_position, 0.0, 15.0)
	var before: int = links.teleports
	links.tick(STEP)
	assert_eq(links.teleports, before, "Sin puesto libre no hay salto")
	assert_eq(greybox.area_at(runner.global_position), 1)


func test_only_live_runners_are_teleported() -> void:
	var entry: LinkPortal = links.portal(1, 2)
	var pilot: Pilot = PILOT.instantiate()
	sandbox.add_child(pilot)
	pilot.set_physics_process(false)
	pilot.global_position = entry.global_position + Vector3.UP * 0.2
	var missile := MissileProjectile.new()
	sandbox.add_child(missile)
	missile.set_physics_process(false)
	missile.global_position = entry.global_position + Vector3.UP
	_place(entry.global_position, 0.0, 15.0)
	runner.health.destroyed = true
	links.tick(STEP)
	assert_eq(links.teleports, 0)
	assert_eq(greybox.area_at(pilot.global_position), 1, "El piloto a pie no pasa")
	assert_eq(greybox.area_at(missile.global_position), 1, "Los proyectiles no pasan")
	assert_eq(greybox.area_at(runner.global_position), 1, "Un Runner destruido no pasa")
	runner.health.destroyed = false


func test_teleport_cuts_barrier_trail_camera_and_missile_lock() -> void:
	var entry: LinkPortal = links.portal(1, 2)
	var exit: LinkPortal = links.portal(2, 1)
	var camera: RunnerCamera = runner.get_node("RunnerCamera")
	camera.set_physics_process(false)
	var start: Vector3 = entry.global_position + entry.normal() * 20.0
	_place(start, 0.0, 20.0)
	runner.look_at(entry.global_position + Vector3.UP * 0.1)
	camera.snap()
	var prey: Runner = RUNNER.instantiate()
	sandbox.add_child(prey)
	prey.set_physics_process(false)
	# Detrás del aro, fuera del cilindro de entrada.
	prey.global_position = entry.global_position - entry.normal() * 4.5 + Vector3.UP * 0.1
	await wait_physics_frames(2)
	runner.missile_lock.tick(STEP, true)
	assert_eq(runner.missile_lock.target, prey, "Fija a quien tiene delante")
	prey.missile_lock.set("target", runner)
	# Conduce soltando barrera hasta entrar en el portal.
	var interval: float = Balance.get_f("weapons.barrier.sample_interval_s")
	var frames: int = 0
	while links.teleports == 0 and frames < 240:
		runner.global_position -= runner.global_basis.z * 20.0 * STEP
		runner.barrier.tick(STEP, true)
		links.tick(STEP)
		frames += 1
	assert_eq(links.teleports, 1)
	assert_eq(greybox.area_at(runner.global_position), 2)
	# La cámara ya mira con el rumbo de salida y está encima del Runner.
	assert_almost_eq(angle_difference(camera.global_rotation.y, exit.exit_yaw()), 0.0, 0.001)
	var flat: Vector3 = camera.global_position - runner.global_position
	assert_lt(Vector2(flat.x, flat.z).length(), 0.5, "La cámara corta: no barre el mapa")
	for step: int in range(int(ceil(interval / STEP)) * 4):
		runner.global_position -= runner.global_basis.z * 20.0 * STEP
		runner.barrier.tick(STEP, true)
	var longest: float = 0.0
	var live: int = 0
	for segment: BarrierSegment in runner.barrier.segments:
		if segment.remaining > 0.0:
			live += 1
			longest = maxf(longest, (segment.scale * Vector3(0, 0, 1)).length())
			var area: int = greybox.area_at(segment.global_position)
			assert_true(area in [1, 2], "Ningún tramo flota entre las salas")
	assert_gt(live, 2, "Hay barrera antes y después del salto")
	assert_lt(longest, Balance.get_f("weapons.barrier.max_gap_m") + 0.5,
			"Ningún tramo cruza el mapa")
	assert_null(runner.missile_lock.target, "Suelta su fijación al saltar")
	prey.missile_lock.tick(STEP, true)
	assert_ne(prey.missile_lock.target, runner, "La fijación sobre él se pierde por distancia")


func test_exit_into_hub_safe_zone_rules_are_untouched() -> void:
	# Los portales están en salas: quien salta sigue fuera de la zona franca.
	var zone: SafeZone = sandbox.get_node("SafeZone")
	for portal: LinkPortal in links.portals:
		assert_gt(Vector2(portal.global_position.x, portal.global_position.z).length(),
				zone.radius + 50.0)


func test_every_portal_stands_on_free_floor_with_a_clear_runway() -> void:
	var space: PhysicsDirectSpaceState3D = greybox.get_world_3d().direct_space_state
	var radius: float = Balance.get_f("link_portals.radius_m")
	var reserves: Array[Node] = get_tree().get_nodes_in_group(&"design_reserve")
	assert_gt(reserves.size(), 60)
	for portal: LinkPortal in links.portals:
		var id: String = portal.name
		var down := PhysicsRayQueryParameters3D.create(
				portal.global_position + Vector3.UP * 2.0,
				portal.global_position + Vector3.DOWN * 2.0, 1)
		var ground: Dictionary = space.intersect_ray(down)
		assert_false(ground.is_empty(), "%s tiene suelo" % id)
		assert_almost_eq(float(ground.position.y), 0.0, 0.05, "%s a ras de suelo" % id)
		# Cilindro del aro más un metro de holgura, levantado para no tocar el suelo.
		var footprint := CylinderShape3D.new()
		footprint.radius = radius + 1.0
		footprint.height = 2.0 * radius
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = footprint
		query.transform = Transform3D(Basis.IDENTITY,
				portal.global_position + Vector3.UP * (radius + 0.3))
		query.collision_mask = 1
		assert_eq(space.intersect_shape(query).size(), 0,
				"%s no toca bloques, pilares ni rampas" % id)
		for reserve: Node3D in reserves:
			var offset: Vector3 = reserve.global_position - portal.global_position
			assert_gt(Vector2(offset.x, offset.z).length(), radius + 3.0,
					"%s lejos de %s" % [id, reserve.name])
		# Casco (1,2 × 2,4 m, con holgura) barrido desde el primer puesto de salida hasta
		# RUNWAY_M más allá del último.
		var hull := BoxShape3D.new()
		hull.size = Vector3(2.0, 1.0, 2.4)
		var sweep := PhysicsShapeQueryParameters3D.new()
		sweep.shape = hull
		sweep.transform = Transform3D(Basis(Vector3.UP, portal.exit_yaw()),
				portal.exit_point(0) + Vector3.UP * 0.9)
		var reach: float = portal.exit_point(LinkPortal.EXIT_SLOTS - 1).distance_to(
				portal.exit_point(0)) + RUNWAY_M
		sweep.motion = portal.normal() * reach
		sweep.collision_mask = 1
		assert_eq(space.intersect_shape(sweep).size(), 0, "%s: salida despejada" % id)
		var fractions: PackedFloat32Array = space.cast_motion(sweep)
		assert_eq(fractions[0], 1.0, "%s: %d m libres por delante" % [id, int(RUNWAY_M)])
		for reserve: Node3D in reserves:
			if not reserve is FusionTower:
				continue
			var ahead: Vector3 = reserve.global_position - portal.exit_point(0)
			var along: float = ahead.dot(portal.normal())
			var lateral: float = (ahead - portal.normal() * along).length()
			assert_false(along > -2.0 and along < reach and lateral < 3.0,
					"%s: la torre %s no está en la pista de salida" % [id, reserve.name])


func test_navigation_route_through_link_is_shorter_than_by_road() -> void:
	sandbox.add_bots(0)
	var navigation: DomainNavigation = sandbox.director.navigation
	assert_true(navigation.is_ready())
	var from: Vector2 = greybox.room_point(40, 186, 1)
	var to: Vector2 = greybox.room_point(-40, 186, 2)
	var start := Vector3(from.x, 0, from.y)
	var goal := Vector3(to.x, 0, to.y)
	var by_road: float = _length(navigation.path(start, goal))
	assert_gt(by_road, 350.0, "Sin enlaces, del fondo de la sala 1 al de la 2 por el patio")
	links.sync_navigation()
	var route: PackedVector3Array = navigation.path(start, goal)
	var entry: LinkPortal = links.portal(1, 2)
	var exit: LinkPortal = links.portal(2, 1)
	assert_true(_passes(route, entry.exit_point()), "La ruta llega por delante del portal 1 → 2")
	assert_almost_eq(route[route.size() - 1], entry.global_position, Vector3.ONE * 0.01,
			"y acaba dentro de su boca: el resto se pide al otro lado")
	var walked: float = _length(route) + _length(navigation.path(exit.exit_point(), goal))
	assert_lt(walked, 150.0, "Metros conducidos por el enlace")
	assert_lt(walked, by_road * 0.3)
	# Una ronda con la sala 2 cerrada apaga el enlace: la ruta vuelve a ser la del hub.
	greybox.set_gate_open(2, false)
	links.sync_navigation()
	assert_gt(_length(navigation.path(start, goal)), by_road + 100.0,
			"Con la sala 2 cerrada tampoco se pasa por el patio")
	greybox.set_gate_open(2, true)
	# En la Purga tampoco hay enlace para los bots.
	clock.state = RoundManager.State.PURGE
	links.sync_navigation()
	assert_false(_passes(navigation.path(start, goal), entry.global_position))
	clock.state = RoundManager.State.LOADING
	links.sync_navigation()
	assert_true(_passes(navigation.path(start, goal), entry.global_position))


func test_route_length_counts_the_link_as_its_crossing_cost() -> void:
	sandbox.add_bots(0)
	var navigation: DomainNavigation = sandbox.director.navigation
	var from: Vector2 = greybox.room_point(40, 186, 1)
	var to: Vector2 = greybox.room_point(-40, 186, 2)
	var start := Vector3(from.x, 0, from.y)
	var goal := Vector3(to.x, 0, to.y)
	var by_road: float = navigation.route_length(start, goal)
	assert_almost_eq(by_road, _length(navigation.path(start, goal)), 0.01,
			"Sin enlaces, la ruta mide lo que suman sus tramos")
	links.sync_navigation()
	var entry: LinkPortal = links.portal(1, 2)
	var exit: LinkPortal = links.portal(2, 1)
	var cost: float = Balance.get_f("link_portals.nav_cost_m")
	# El enlace va de un puesto de salida al otro (la malla no entra en las bocas).
	var expected: float = (navigation.route_length(start, entry.exit_point()) + cost
			+ navigation.route_length(exit.exit_point(), goal))
	assert_almost_eq(navigation.route_length(start, goal), expected, 1.0,
			"El salto cuenta su coste, no la recta entre las dos bocas")
	assert_almost_eq(navigation.route_length(goal, start), expected, 1.0, "Igual de vuelta")
	assert_lt(expected, by_road * 0.3, "Por el portal, el fondo de la sala vecina queda cerca")
	gut.p("Fondo de sala 1 a fondo de sala 2: %.0f m por el hub, %.0f m por el portal"
			% [by_road, expected])


## La malla no entra en el cilindro de un portal: una ruta que no lo toma lo rodea.
func test_navigation_mesh_keeps_clear_of_every_mouth() -> void:
	sandbox.add_bots(0)
	var navigation: DomainNavigation = sandbox.director.navigation
	links.sync_navigation()
	var radius: float = Balance.get_f("link_portals.radius_m")
	var crossed: int = 0
	for portal: LinkPortal in links.portals:
		var nearest: Vector3 = navigation.closest_point(portal.global_position)
		assert_gt(_flat_gap(nearest, portal.global_position), radius + 1.0,
				"%s: la malla no llega a la boca" % portal.name)
		assert_lt(_flat_gap(navigation.closest_point(portal.exit_point()), portal.exit_point()),
				DomainNavigation.LINK_REACH_M, "%s: el puesto de salida sí la toca" % portal.name)
		# De un lado al otro del aro, a lo largo del muro: la ruta lo rodea. Solo donde los
		# dos lados son suelo libre (en la sala 3 un lado es el pie de una plataforma).
		var side: Vector3 = portal.normal().cross(Vector3.UP) * (radius + 6.0)
		var left: Vector3 = portal.global_position - side
		var right: Vector3 = portal.global_position + side
		if navigation.closest_point(left).distance_to(left) > 1.0 or (
				navigation.closest_point(right).distance_to(right) > 1.0):
			continue
		var route: PackedVector3Array = navigation.path(left, right)
		assert_false(route.is_empty(), "%s: hay ruta de lado a lado" % portal.name)
		assert_gt(_clearance(route, portal.global_position), radius + 0.5,
				"%s: la ruta de lado a lado no pisa la boca" % portal.name)
		crossed += 1
	assert_gt(crossed, links.portals.size() / 2, "Rutas de lado a lado comprobadas")
	gut.p("Rutas de lado a lado comprobadas en %d de %d bocas" % [crossed, links.portals.size()])


## El caso que lo destapó: en la sala 2 el portal hacia la 1 quedó entre un arma (M8) y un
## orbe de salud (H2), en el mismo carril del muro. Los dos pickups ya no están ahí
## (`link_portals.pickup_clear_m`, test_link_portal_clearance.gd), pero el carril sigue
## siendo paso: un bot que lo recorre de punta a punta, rozando el aro, no debe saltar.
func test_real_bot_driving_past_a_mouth_does_not_jump() -> void:
	var bot: Runner = sandbox.add_bots(1)[0]
	var brain: BotBrain = bot.controller
	bot.controller = null
	bot.set_physics_process(true)
	links.set_physics_process(true)
	var from: Vector2 = greybox.room_point(-96, 172, 2)
	var to: Vector2 = greybox.room_point(-96, 200, 2)
	var destination := Vector3(to.x, 0, to.y)
	var mouth: Vector3 = links.portal(2, 1).global_position
	var toward: Vector3 = destination - Vector3(from.x, 0, from.y)
	bot.reset_at(Vector3(from.x, 0.1, from.y), atan2(-toward.x, -toward.z))
	await wait_physics_frames(2)
	var arrived_at: int = -1
	var closest: float = INF
	for frame: int in range(60 * 20):
		var input := InputFrame.new()
		brain._repath_left -= STEP
		brain._drive(input, destination)
		brain._unstick(input, STEP)
		bot.input_frame = input
		await wait_physics_frames(1)
		closest = minf(closest, _flat_gap(bot.global_position, mouth))
		if _flat_gap(bot.global_position, destination) < 4.0:
			arrived_at = frame
			break
	assert_gt(arrived_at, 0, "El bot llega al otro lado del aro")
	assert_eq(links.teleports, 0, "sin saltar")
	assert_eq(greybox.area_at(bot.global_position), 2, "y sigue en su sala")
	assert_gt(closest, Balance.get_f("link_portals.radius_m"), "Nunca entró en la boca")
	gut.p("Pasó a %.1f m del centro de la boca (radio %.1f m)" % [
			closest, Balance.get_f("link_portals.radius_m")])


func test_real_bot_crosses_the_link_and_keeps_going() -> void:
	var bot: Runner = sandbox.add_bots(1)[0]
	var brain: BotBrain = bot.controller
	bot.controller = null
	bot.set_physics_process(true)
	links.set_physics_process(true)
	var from: Vector2 = greybox.room_point(40, 186, 1)
	var to: Vector2 = greybox.room_point(60, 188, 2)
	var destination := Vector3(to.x, 0, to.y)
	bot.reset_at(Vector3(from.x, 0.1, from.y), -PI / 2.0)
	await wait_physics_frames(2)
	var jumped_at: int = -1
	var arrived_at: int = -1
	var areas: Array[int] = []
	for frame: int in range(60 * 30):
		var input := InputFrame.new()
		brain._repath_left -= STEP
		brain._drive(input, destination)
		brain._unstick(input, STEP)
		bot.input_frame = input
		await wait_physics_frames(1)
		var area: int = greybox.area_at(bot.global_position)
		if areas.is_empty() or areas[-1] != area:
			areas.append(area)
		if jumped_at < 0 and links.teleports > 0:
			jumped_at = frame
		var gap: Vector3 = bot.global_position - destination
		if Vector2(gap.x, gap.z).length() < 4.0:
			arrived_at = frame
			break
	assert_gt(jumped_at, 0, "El bot cruza el portal")
	assert_gt(arrived_at, jumped_at, "y llega a su destino en la otra sala")
	assert_lt(arrived_at, 60 * 20, "en menos de 20 s (por el hub son más de 500 m)")
	assert_eq(areas, [1, 2] as Array[int], "Sin volver atrás ni pasar por el hub")
	assert_eq(links.teleports, 1, "Un solo salto")


func test_radar_marks_lit_link_portals_with_their_own_shape_and_color() -> void:
	var radar: Radar = sandbox.get_node("UI/Radar")
	var near: LinkPortal = links.portal(1, 2)
	var far: LinkPortal = links.portal(1, 4)
	_place(near.global_position + near.normal() * 10.0, 0.0, 0.0)
	var marks: Array[Dictionary] = _link_blips(radar)
	assert_eq(marks.size(), 2, "Los dos portales de la sala del jugador y ninguno de otra")
	var colors: Array[Color] = [marks[0].color, marks[1].color]
	assert_has(colors, near.color)
	assert_has(colors, far.color)
	var clipped: int = 0
	for mark: Dictionary in marks:
		clipped += 1 if mark.clipped else 0
		assert_ne(mark.kind, Radar.Kind.PORTAL, "No se confunde con el portal de ascenso")
	assert_eq(clipped, 1, "El lejano (170 m) queda en el borde; el cercano, en su sitio")
	# Ronda 1: la sala 4 está cerrada y el enlace 4↔1 apagado no se dibuja.
	sandbox.start_round(1)
	await wait_physics_frames(2)
	_place(near.global_position + near.normal() * 10.0, 0.0, 0.0)
	marks = _link_blips(radar)
	assert_eq(marks.size(), 1)
	assert_eq(marks[0].color, near.color)


func test_audio_director_plays_link_sound_on_teleport() -> void:
	var audio: AudioDirector = add_child_autofree(AudioDirector.new())
	var before: int = audio.ui_voice_count() + audio.world_voice_count()
	_place(links.portal(1, 2).global_position, 0.0, 15.0)
	links.tick(STEP)
	assert_eq(audio.ui_voice_count() + audio.world_voice_count(), before + 1)


func _link_blips(radar: Radar) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for blip: Dictionary in radar.blips():
		if blip.kind == Radar.Kind.LINK:
			result.append(blip)
	return result


func _place(point: Vector3, height: float, speed: float) -> void:
	runner.global_position = point + Vector3.UP * maxf(height, 0.1)
	runner.velocity = -runner.global_basis.z * speed


func _length(route: PackedVector3Array) -> float:
	var total: float = 0.0
	for index: int in range(1, route.size()):
		total += route[index - 1].distance_to(route[index])
	return total


func _flat_gap(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Distancia mínima, en planta, de una ruta a un punto (muestreada cada medio metro).
func _clearance(route: PackedVector3Array, point: Vector3) -> float:
	var closest: float = INF
	for index: int in range(1, route.size()):
		var steps: int = maxi(1, ceili(route[index - 1].distance_to(route[index]) / 0.5))
		for step: int in range(steps + 1):
			var sample: Vector3 = route[index - 1].lerp(route[index], float(step) / steps)
			closest = minf(closest, _flat_gap(sample, point))
	return closest


func _passes(route: PackedVector3Array, point: Vector3) -> bool:
	for waypoint: Vector3 in route:
		if Vector2(waypoint.x - point.x, waypoint.z - point.z).length() < 1.5:
			return true
	return false
