extends GutTest
## Vibración y sacudida: solo golpes, cortas y con su interruptor.

const RUNNER := preload("res://entities/runner/runner.tscn")

var _runner: Runner
var _feedback: ImpactFeedback
var _rumbles: Array = []


func before_each() -> void:
	_runner = add_child_autofree(RUNNER.instantiate())
	await wait_physics_frames(2)
	_runner.controller = _runner.get_node("PlayerInput")
	_feedback = _runner.get_node("RunnerCamera").find_children(
			"*", "ImpactFeedback", true, false)[0]
	_rumbles = []
	_feedback.rumble = func(weak: float, strong: float, seconds: float) -> void:
		_rumbles.append([weak, strong, seconds])


func after_each() -> void:
	UserSettings.reset()


func test_a_hard_hit_shakes_briefly_and_a_soft_one_does_not() -> void:
	_runner.motor.bumped.emit(4.0)
	assert_eq(_feedback.shake_left, 0.0, "Un roce no se siente")
	_runner.motor.bumped.emit(30.0)
	assert_eq(_rumbles.size(), 1)
	assert_between(_feedback.shake_left, 0.1, 0.5, "Menos de medio segundo")
	_feedback._process(1.0)
	var camera: Camera3D = _runner.get_node("RunnerCamera").camera
	assert_eq(Vector2(camera.h_offset, camera.v_offset), Vector2.ZERO, "y vuelve a su sitio")


func test_each_one_can_be_turned_off() -> void:
	UserSettings._values[UserSettingsStore.CAMERA_SHAKE] = false
	_feedback.hit(1.0)
	assert_eq(_feedback.shake_left, 0.0)
	assert_eq(_rumbles.size(), 1)
	UserSettings._values[UserSettingsStore.VIBRATION] = false
	_feedback.hit(1.0)
	assert_eq(_rumbles.size(), 1)


func test_only_the_driver_feels_it() -> void:
	_runner.controller = null
	_feedback.hit(1.0)
	assert_eq(_feedback.shake_left, 0.0)
	assert_eq(_rumbles.size(), 0)
