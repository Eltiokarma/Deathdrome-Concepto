extends GutTest
## Ruedas y suspensión del Runner: solo se ven, así que se prueban sin escena.

const VEHICLE := preload("res://entities/runner/runner.tscn")
const TICK := 1.0 / 60.0
const RADIUS := 0.25


func _pose() -> RunnerPose:
	var pose: RunnerPose = autofree(RunnerPose.new())
	pose.centers = PackedVector3Array([Vector3(0.4, RADIUS, -0.6), Vector3(0.4, RADIUS, 0.6)])
	pose.radii = PackedFloat32Array([RADIUS, RADIUS])
	pose.steers = PackedFloat32Array([0.3, 0.0])
	return pose


func test_wheels_roll_as_fast_as_the_ground_passes() -> void:
	var pose := _pose()
	pose.step(Vector3(0, 0, -5), 0.0, InputFrame.new(), true, TICK)
	var turned: float = wrapf(pose.wheel_pose(0).x, -PI, PI)
	assert_almost_eq(turned, -5.0 * TICK / RADIUS, 0.001, "Sin patinar: avance entre radio")
	pose = _pose()
	pose.step(Vector3(0, 0, 5), 0.0, InputFrame.new(), true, TICK)
	assert_gt(wrapf(pose.wheel_pose(0).x, -PI, PI), 0.0, "En reversa giran al revés")


func test_only_the_steering_wheels_turn() -> void:
	var pose := _pose()
	var frame := InputFrame.new()
	frame.steering = 1.0
	for tick: int in 60:
		pose.step(Vector3.ZERO, 0.0, frame, true, TICK)
	assert_almost_eq(absf(pose.wheel_pose(0).y), pose.steers[0], 0.01)
	assert_eq(pose.wheel_pose(1).y, 0.0)


func test_a_landing_sinks_the_hull_and_settles_soon() -> void:
	var pose := _pose()
	pose.step(Vector3(0, -6, 0), 0.0, InputFrame.new(), false, TICK)
	var lowest: float = 0.0
	for tick: int in 30:
		pose.step(Vector3.ZERO, 0.0, InputFrame.new(), true, TICK)
		lowest = minf(lowest, pose.heave)
	assert_lt(lowest, -0.02, "La caída se nota en el casco")
	assert_gte(lowest, RunnerPose.HEAVE_MIN_M, "Nunca se hunde en el piso")
	assert_almost_eq(pose.heave, 0.0, 0.005, "A medio segundo ya está quieto")


func test_the_lean_has_a_limit() -> void:
	var pose := _pose()
	var yaw: float = 0.0
	for tick: int in 60:
		yaw += 0.2
		pose.step(Basis(Vector3.UP, yaw) * Vector3(0, 0, -40), yaw, InputFrame.new(), true, TICK)
	assert_gt(absf(pose.roll), 0.02)
	assert_lte(absf(pose.roll), RunnerPose.ROLL_MAX_RAD)
	assert_lte(absf(pose.pitch), RunnerPose.PITCH_MAX_RAD)


func test_a_model_without_a_runner_stays_still() -> void:
	var model: Node3D = add_child_autofree(RunnerModel.build(&"puma"))
	assert_false(model.get_node(RunnerModel.POSE_NODE).is_physics_processing())
	var runner: Runner = VEHICLE.instantiate()
	add_child_autofree(runner)
	var visual: Node = runner.model.get_node(Runner.VISUAL_NODE)
	assert_true(visual.get_node(RunnerModel.POSE_NODE).is_physics_processing())
