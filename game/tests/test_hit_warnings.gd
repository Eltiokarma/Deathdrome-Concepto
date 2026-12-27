extends GutTest
## Avisos que faltaban: la carga de la onda se ve además de oírse, y el arco del HUD dice de
## dónde vino un golpe.

const RUNNER := preload("res://entities/runner/runner.tscn")

var player: Runner
var rival: Runner


func before_each() -> void:
	player = _runner(Vector3.ZERO)
	rival = _runner(Vector3(12, 0, 0))


func _runner(at: Vector3) -> Runner:
	var runner: Runner = RUNNER.instantiate()
	add_child_autofree(runner)
	runner.global_position = at
	return runner


func _ring() -> ChargeRing:
	for node: Node in get_children():
		if node is ChargeRing and not node.is_queued_for_deletion():
			return node
	return null


func test_the_charge_is_drawn_and_goes_away_with_it() -> void:
	player.set_physics_process(true)
	player.health.in_safe_zone = false
	player.inventory.add(&"shockwave")
	player.secondary.tick(0.01, true)
	assert_true(player.secondary.is_charging())
	var ring: ChargeRing = _ring()
	assert_not_null(ring)
	var plane: PlaneMesh = (ring.get_child(0) as MeshInstance3D).mesh
	assert_almost_eq(plane.size.x * 0.5, Balance.get_f("weapons.shockwave.radius_m"), 0.001)
	player.secondary.reset()
	ring._process(0.0)
	assert_true(ring.is_queued_for_deletion())


## Regla de la guía: el aviso dura más que la escapatoria. Aquí, saltar la onda.
func test_there_is_time_to_jump_the_wave_after_seeing_it() -> void:
	var gravity: float = Balance.get_f("movement.gravity_mps2")
	var lift: float = sqrt(2.0 * gravity * Balance.get_f("movement.jump_apex_m"))
	var height: float = Balance.get_f("weapons.shockwave.height_m")
	var rise: float = (lift - sqrt(lift * lift - 2.0 * gravity * height)) / gravity
	assert_lt(rise + 0.25, Balance.get_f("weapons.shockwave.charge_s"), "0,25 s de reflejos")


func test_the_arc_points_to_where_the_hit_came_from() -> void:
	var eye := Transform3D(Basis.IDENTITY, Vector3(0, 3, 8))
	assert_almost_eq(HitCompass.bearing(eye, Vector3.ZERO, Vector3(0, 0, -9)), 0.0, 0.001)
	assert_almost_eq(HitCompass.bearing(eye, Vector3.ZERO, Vector3(9, 0, 0)), PI / 2.0, 0.001)
	assert_almost_eq(absf(HitCompass.bearing(eye, Vector3.ZERO, Vector3(0, 0, 9))), PI, 0.001)


func test_repeated_hits_share_one_arc() -> void:
	var compass := HitCompass.new()
	compass.player = player
	add_child_autofree(compass)
	for _shot: int in 5:
		EventBus.runner_damaged.emit(player, _hit(rival), 50.0)
	assert_eq(compass.marks.size(), 1)
	assert_almost_eq(float(compass.marks[0].damage), 20.0, 0.001)
	EventBus.runner_damaged.emit(rival, _hit(player), 50.0)
	assert_eq(compass.marks.size(), 1, "Lo ajeno no se marca")
	compass._process(HitCompass.LIFETIME_S + 0.1)
	assert_eq(compass.marks.size(), 0)


func _hit(source: Runner) -> DamageInfo:
	var info := DamageInfo.new()
	info.amount = 4.0
	info.source = source
	return info
