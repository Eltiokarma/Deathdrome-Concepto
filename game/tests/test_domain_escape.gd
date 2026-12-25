extends GutTest
## La Purga alcanza al que se queda, no al que huye: desde el rincón más hondo de cada sala y
## de cada patio, con las cuatro salas abiertas, un piloto que arranca parado
## a 10 s de la sirena llega al hub por delante del frente. Conduce con la física de verdad.

## En el piso del hub, al pie del podio (su centro no está en la malla).
const HUB_GOAL := Vector3(16, 0, 16)
const SANDBOX := preload("res://levels/domain_01/penal_altiplano_sandbox.tscn")
## Arranca con esto en el reloj: dos tercios del aviso (30 s) ya se perdieron.
const LATE_START_S := 10.0
## Segundos simulados como mucho por huida.
const LIMIT_S := 60.0
## [área, u, d]: los dos patios del fondo de la sala 4 son los que más rodeo tienen.
const STARTS := [
	[1, -100, 206], [2, 98, 204], [3, 60, 206], [4, -96, 206], [4, 96, 206], [4, -52, 160],
	[5, 58, 100], [6, 58, 122], [7, 56, 122], [8, 60, 80],
]

var _sandbox: Node3D
var _navigation: DomainNavigation


func before_all() -> void:
	_sandbox = SANDBOX.instantiate()
	add_child(_sandbox)
	await wait_physics_frames(3)
	_sandbox.add_bots(0)
	_navigation = _sandbox.director.navigation


func after_all() -> void:
	_sandbox.free()


func test_a_driver_outruns_the_purge(start: Array = use_parameters(STARTS)) -> void:
	var clock: RoundManager = _sandbox.clock
	var purge: DomainPurgeField = _sandbox.purge
	var runner: Runner = _sandbox.runner
	_sandbox.start_round(3)
	clock.tick(Balance.get_f("round.intro_s") + Balance.get_f("round.countdown_s") + 0.001)
	clock.tick(Balance.get_f("round.duration_s") - LATE_START_S)
	await wait_physics_frames(2)
	var at: Vector2 = _sandbox.greybox.room_point(start[1], start[2], start[0])
	# Hay rincones con tarima: se parte de lo que se pisa, no de dentro de ella.
	var query := PhysicsRayQueryParameters3D.create(
			Vector3(at.x, 9.0, at.y), Vector3(at.x, -1.0, at.y), 1)
	var floor_hit: Dictionary = runner.get_world_3d().direct_space_state.intersect_ray(query)
	var from: Vector3 = floor_hit.position + Vector3.UP * 0.1
	var axis: Vector3 = _sandbox.greybox.area_axis(start[0])
	# De espaldas a la salida: el peor caso.
	runner.reset_at(from, atan2(-axis.x, -axis.z))
	runner.controller = null
	runner.health.current = runner.health.maximum
	var route: Array = []
	for point: Vector3 in _navigation.path(from, HUB_GOAL):
		route.append(Vector2(point.x, point.z))
	_sandbox._route = route
	_sandbox._waypoint = 1
	var margin: float = INF
	var steps: int = 0
	while steps < int(LIMIT_S * Engine.physics_ticks_per_second):
		await wait_physics_frames(1)
		steps += 1
		var spot: Vector3 = runner.global_position
		if Vector2(spot.x, spot.z).length() < _sandbox.greybox.hub_radius - 4.0:
			break
		if runner.health.destroyed:
			break
		var area: int = _sandbox.greybox.area_at(spot)
		if area > 0 and clock.state == RoundManager.State.PURGE:
			margin = minf(margin, purge.front_along() - purge._along(spot, area))
	var seconds: float = steps / float(Engine.physics_ticks_per_second)
	gut.p("Área %d (%d, %d): al hub en %.1f s, frente a %.0f m como poco" % [
			start[0], start[1], start[2], seconds, margin])
	assert_false(runner.health.destroyed, "Área %d: la Purga lo alcanza" % start[0])
	assert_lt(seconds, LIMIT_S, "Área %d: llega al hub" % start[0])
