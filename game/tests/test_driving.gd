extends GutTest

const VEHICLE := preload("res://entities/runner/runner.tscn")
const ARENA := preload("res://levels/_test/test_arena.tscn")
var runner: Runner
var arena: Node3D


func before_each() -> void:
	arena = add_child_autofree(ARENA.instantiate())
	runner = VEHICLE.instantiate()
	runner.position = Vector3(-20, 0.05, 20)
	add_child_autofree(runner)
	runner.controller = null
	runner.set_physics_process(false)
	await _drive(InputFrame.new(), 12)


func test_acceleration_and_braking_respect_stats() -> void:
	var frame := InputFrame.new()
	frame.throttle = 1.0
	await _drive(frame, 115)
	assert_almost_eq(runner.velocity.length(), runner.stats.max_speed_mps, 1.5)
	frame.brake = 1.0
	await _drive(frame, 60)
	assert_lt(runner.velocity.length(), 0.1)


func test_jump_apex_and_cooldown() -> void:
	var origin: float = runner.position.y
	var frame := InputFrame.new()
	frame.jump = true
	await _drive(frame, 1)
	assert_gt(runner.motor.jump_cooldown, 1.1)
	frame.jump = false
	var peak: float = runner.position.y
	for i: int in 75:
		await _drive(frame, 1)
		peak = maxf(peak, runner.position.y)
	assert_almost_eq(peak - origin, 2.5, 0.1)
	assert_true(runner.is_on_floor())
	assert_almost_eq(runner.position.y, origin, 0.02)


func test_falls_faster_than_it_rises() -> void:
	var frame := InputFrame.new()
	frame.jump = true
	await _drive(frame, 1)
	frame.jump = false
	var up: int = 1
	while runner.velocity.y > 0.0 and up < 90:
		await _drive(frame, 1)
		up += 1
	var down: int = 0
	while not runner.is_on_floor() and down < 90:
		await _drive(frame, 1)
		down += 1
	assert_between(float(down) / up, 0.7, 0.95, "Sube en %d pasos y cae en %d" % [up, down])


func test_airborne_jump_does_not_double_jump() -> void:
	var frame := InputFrame.new()
	frame.jump = true
	await _drive(frame, 1)
	frame.jump = false
	await _drive(frame, 15)
	var before: float = runner.velocity.y
	frame.jump = true
	await _drive(frame, 1)
	assert_lt(runner.velocity.y, before)


func test_glide_slows_fall_and_lands_later() -> void:
	var origin: float = runner.position.y
	var frame := InputFrame.new()
	frame.jump = true
	frame.glide = true
	await _drive(frame, 1)
	frame.jump = false
	var slowest: float = 0.0
	for i: int in 90:
		await _drive(frame, 1)
		slowest = minf(slowest, runner.velocity.y)
	assert_true(runner.motor.gliding, "Sigue planeando a 1.5 s, el salto normal ya aterrizó")
	assert_gt(slowest, -Balance.get_f("movement.glide.max_fall_mps") - 0.05, "Caída limitada")
	assert_gt(runner.position.y, origin + 0.2)


func test_glide_runs_out_and_resets_on_landing() -> void:
	runner.reset_at(Vector3(-20, 20, 20))
	var frame := InputFrame.new()
	frame.glide = true
	await _drive(frame, 90)
	assert_almost_eq(runner.velocity.y, -Balance.get_f("movement.glide.max_fall_mps"), 0.1)
	await _drive(frame, 120)
	assert_false(runner.motor.gliding, "El planeo dura glide.max_s")
	assert_lt(runner.velocity.y, -5.0, "Después cae libre")
	frame.glide = false
	for i: int in 180:
		await _drive(frame, 1)
		if runner.is_on_floor():
			break
	await _drive(frame, 1)
	assert_almost_eq(runner.motor.glide_left, Balance.get_f("movement.glide.max_s"), 0.01)


func test_ramp_25_climbs_and_keeps_contact() -> void:
	runner.reset_at(Vector3(-2, 0.05, -8))
	await _drive(InputFrame.new(), 12)
	var frame := InputFrame.new()
	frame.throttle = 0.2
	var contact_frames: int = 0
	for i: int in 145:
		await _drive(frame, 1)
		if runner.is_on_floor():
			contact_frames += 1
	assert_gt(runner.position.y, 2.9)
	assert_gt(contact_frames, 130)


func test_slow_ledge_descent_does_not_fall_through_floor() -> void:
	runner.reset_at(Vector3(8, 3.05, -18), PI)
	await _drive(InputFrame.new(), 12)
	var frame := InputFrame.new()
	frame.throttle = 0.1
	var lowest: float = runner.position.y
	for i: int in 180:
		await _drive(frame, 1)
		lowest = minf(lowest, runner.position.y)
	assert_gt(lowest, -0.02)
	assert_true(runner.is_on_floor())
	assert_lt(runner.position.y, 0.05)


func test_ground_normal_falls_back_to_up_when_the_floor_gives_none() -> void:
	var ramp := Vector3(0.316228, 0.948683, 0.0)
	assert_eq(RunnerMotor.ground_normal(true, ramp), ramp, "En el suelo, la normal del suelo")
	assert_eq(RunnerMotor.ground_normal(false, ramp), Vector3.UP, "En el aire, la vertical")
	assert_eq(RunnerMotor.ground_normal(true, Vector3.ZERO), Vector3.UP,
			"Godot puede dar suelo sin normal un fotograma: slide() fallaba")


func test_wall_blocks_runner_at_high_speed() -> void:
	runner.reset_at(Vector3(-20, 0.05, -22))
	var frame := InputFrame.new()
	frame.throttle = 1.0
	await _drive(frame, 150)
	assert_gt(runner.position.z, -29.0)
	assert_true(runner.is_on_wall())


func test_runner_switch_applies_stats_and_resets_velocity() -> void:
	runner.setup(&"kuntur")
	assert_eq(runner.stats.max_speed_mps, 28.5)
	runner.velocity = Vector3(10, 0, 0)
	runner.setup(&"lloqlla")
	runner.reset_at(Vector3(-20, 0.05, 20))
	assert_eq(runner.stats.max_speed_mps, 21.0)
	assert_eq(runner.current_integrity, 260.0)
	assert_eq(runner.velocity, Vector3.ZERO)


func test_spring_arm_retracts_near_wall() -> void:
	runner.reset_at(Vector3(-20, 0.05, -28), PI)
	await _drive(InputFrame.new(), 30)
	var arm: SpringArm3D = runner.get_node("RunnerCamera/SpringArm3D")
	assert_lt(arm.get_hit_length(), arm.spring_length)
	var camera: Camera3D = arm.get_node("Camera3D")
	assert_gt(camera.global_position.z, -30.0)


func test_camera_rises_over_a_low_obstacle_behind() -> void:
	# Como el podio al aparecer en el hub: 1.5 m de alto, a 1.5 m de la cola del Runner.
	_add_block(Vector3(6, 1.5, 2), Vector3(-20, 0.75, 22.5))
	await _drive(InputFrame.new(), 60)
	var rig: RunnerCamera = runner.get_node("RunnerCamera")
	assert_almost_eq(rig.arm.get_hit_length(), rig.arm.spring_length, 0.05, "brazo completo")
	assert_almost_eq(rig.camera.global_position.y - runner.global_position.y, 2.4, 0.05)
	assert_lt(rig.camera.rotation.x, deg_to_rad(-20.0), "mira más abajo al subir")


func test_camera_lift_stops_under_a_low_ceiling() -> void:
	_add_block(Vector3(6, 1.5, 2), Vector3(-20, 0.75, 22.5))
	# Losa con 2.1 m libres debajo, como un túnel: la cámara no la atraviesa.
	_add_block(Vector3(8, 0.5, 8), Vector3(-20, 2.35, 21))
	await _drive(InputFrame.new(), 60)
	var rig: RunnerCamera = runner.get_node("RunnerCamera")
	assert_lt(rig.global_position.y + rig.arm.shape.radius, 2.1 + 0.01)
	assert_gt(rig.global_position.y - runner.global_position.y, 1.4, "sube lo que cabe")


func test_camera_stays_low_against_a_tall_wall() -> void:
	_add_block(Vector3(6, 6, 2), Vector3(-20, 3, 22.5))
	await _drive(InputFrame.new(), 60)
	var rig: RunnerCamera = runner.get_node("RunnerCamera")
	assert_lt(rig.arm.get_hit_length(), rig.arm.spring_length)
	assert_almost_eq(rig.camera.global_position.y - runner.global_position.y, 1.4, 0.05)


func _add_block(size: Vector3, center: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = center
	arena.add_child(body)


func _drive(frame: InputFrame, ticks: int) -> void:
	for i: int in ticks:
		runner.last_input = frame.sanitized()
		runner.motor.step(runner, runner.last_input, 1.0 / 60.0)
		await wait_physics_frames(1)


func test_camera_modes_and_close_offset() -> void:
	var rig: RunnerCamera = runner.get_node("RunnerCamera")
	var camera: Camera3D = rig.camera
	assert_eq(camera.fov, 60.0)
	assert_almost_eq(camera.global_position.y - runner.global_position.y, 1.4, 0.02)
	assert_almost_eq(rig.arm.spring_length, 3.6, 0.00001)
	rig.mode = 1
	rig._apply_mode()
	assert_eq(rig.arm.spring_length, 7.0)
	rig.mode = 2
	rig._apply_mode()
	assert_eq(rig.arm.spring_length, 0.0)
	assert_false(runner.model.visible)
	rig.mode = 0
	rig._apply_mode()
	assert_true(runner.model.visible)


func test_air_control_is_a_fifth_of_the_ground_control() -> void:
	var frame := InputFrame.new()
	frame.steering = 1.0
	var before: float = runner.rotation.y
	await _drive(frame, 6)
	var ground: float = wrapf(runner.rotation.y - before, -PI, PI)
	runner.reset_at(Vector3(-20, 12.0, 20))
	await _drive(InputFrame.new(), 2)
	assert_false(runner.is_on_floor())
	before = runner.rotation.y
	await _drive(frame, 6)
	var air: float = wrapf(runner.rotation.y - before, -PI, PI)
	assert_almost_eq(air / ground, 0.2, 0.01)


func test_wall_hit_costs_sixty_percent_once_per_contact() -> void:
	runner.reset_at(Vector3(-20, 0.05, -24))
	# De refilón: la pared se come la parte frontal y el golpe, el 60 % de lo que queda.
	runner.motor._wall_contact = false
	_add_block(Vector3(20, 6, 1), Vector3(-20, 3, -27))
	await wait_physics_frames(2)
	var along: float = 0.0
	for tick: int in 60:
		runner.velocity = Vector3(10.0, runner.velocity.y, -10.0)
		runner.last_input = InputFrame.new()
		runner.motor.step(runner, runner.last_input, 1.0 / 60.0)
		await wait_physics_frames(1)
		if runner.motor._wall_contact:
			along = absf(runner.velocity.x)
			break
	assert_true(runner.motor._wall_contact, "Llegó a la pared")
	assert_almost_eq(along, 10.0 * 0.4, 0.8)
