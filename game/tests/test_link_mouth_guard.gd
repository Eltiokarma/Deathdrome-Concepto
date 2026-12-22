extends GutTest
## Vigilancia de bocas de los portales de enlace: un bot solo entra en una boca si la ruta que
## conduce acaba en ella (BotBrain._avoid_mouths, DomainNavigation.mouth_ahead). Física real a
## 60 Hz fijos (--fixed-fps). Las posiciones salen de los portales de la red, no de cotas
## fijas: los portales pueden moverse.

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
	bots = sandbox.add_bots(1)
	for bot: Runner in bots:
		bot.set_physics_process(false)
	navigation = sandbox.director.navigation
	links.sync_navigation()


func test_mouth_ahead_reports_lit_mouths_on_the_way_except_the_wanted_one() -> void:
	var portal: LinkPortal = links.portal(1, 2)
	var mouth: Vector3 = portal.global_position
	var from: Vector3 = portal.exit_point() + portal.normal() * 4.0
	var into: Vector3 = -portal.normal() * 10.0
	assert_eq(navigation.mouth_ahead(from, into), mouth, "Recto hacia la boca: la pisa")
	assert_eq(navigation.mouth_ahead(from, -into), Vector3.INF, "Alejándose, no")
	assert_eq(navigation.mouth_ahead(from, into * 0.2), Vector3.INF, "Si no llega, tampoco")
	assert_eq(navigation.mouth_ahead(from, into, mouth), Vector3.INF,
			"La boca a la que quiere entrar no cuenta")
	assert_eq(navigation.mouth_ahead(from, into, links.portal(2, 1).global_position), mouth,
			"Querer otra boca no excusa esta")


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


## La vigilancia no estorba al que sí quiere saltar: con una ruta que toma el enlace, el bot
## entra en la boca y aparece en la otra sala.
func test_real_bot_whose_route_takes_the_link_is_not_deflected_and_jumps() -> void:
	var bot: Runner = bots[0]
	var brain: BotBrain = bot.controller
	bot.controller = null
	bot.set_physics_process(true)
	links.set_physics_process(true)
	var entry: LinkPortal = links.portal(1, 2)
	var start: Vector3 = _near(1, 2)
	var toward: Vector3 = entry.global_position - start
	bot.reset_at(start + Vector3.UP * 0.1, atan2(-toward.x, -toward.z))
	await wait_physics_frames(2)
	var deflected: int = 0
	var began: int = Engine.get_physics_frames()
	while Engine.get_physics_frames() - began < 60 * 10 and links.teleports == 0:
		var input := InputFrame.new()
		brain._repath_left -= STEP
		brain._mouth_goal = Vector3.INF
		brain._drive(input, _near(2, 1))
		var steering: float = input.steering
		brain._avoid_mouths(input)
		if input.steering != steering:
			deflected += 1
		bot.input_frame = input
		await wait_physics_frames(1)
	assert_eq(brain._mouth_goal, entry.global_position, "La ruta acaba en la boca 1 → 2")
	assert_eq(deflected, 0, "La vigilancia no toca el volante")
	assert_eq(links.teleports, 1, "y el bot salta")
	assert_eq(greybox.area_at(bot.global_position), 2)


## Punto de la malla dentro de `room`, INSIDE_M por delante del portal que lleva a `target`.
func _near(room: int, target: int) -> Vector3:
	var portal: LinkPortal = links.portal(room, target)
	return navigation.closest_point(portal.exit_point() + portal.normal() * INSIDE_M)
