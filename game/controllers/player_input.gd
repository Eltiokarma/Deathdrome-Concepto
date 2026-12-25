class_name PlayerInput
extends RunnerController
## InputMap combina teclado/mando sin cambiar el contrato del Runner.

## Una tecla es todo o nada: la dirección tarda esto en llegar al tope.
const STEER_RAMP_S := 0.17
## Curva de la palanca: cerca del centro corrige fino y al tope gira todo.
const STEER_CURVE := 1.5

var _steering: float = 0.0


## Dirección suavizada. Al soltar o cambiar de lado vuelve al centro el doble de rápido.
func shape_steering(raw: float, delta: float) -> float:
	var wanted: float = signf(raw) * pow(absf(raw), STEER_CURVE)
	var rate: float = delta / STEER_RAMP_S
	if absf(wanted) < absf(_steering) or wanted * _steering < 0.0:
		rate *= 2.0
	_steering = move_toward(_steering, wanted, rate)
	return _steering


func sample() -> InputFrame:
	var frame := InputFrame.new()
	frame.throttle = Input.get_action_strength("accelerate")
	frame.brake = Input.get_action_strength("brake")
	frame.steering = shape_steering(Input.get_axis("steer_left", "steer_right"),
			get_physics_process_delta_time())
	frame.jump = Input.is_action_just_pressed("jump")
	frame.glide = Input.is_action_pressed("jump")
	frame.laser = Input.is_action_pressed("laser")
	frame.secondary = Input.is_action_just_pressed("secondary")
	frame.barrier = Input.is_action_pressed("barrier")
	frame.cycle_secondary = int(Input.is_action_just_pressed("next_secondary")) - int(
		Input.is_action_just_pressed("previous_secondary")
	)
	frame.cycle_camera = Input.is_action_just_pressed("cycle_camera")
	frame.look_back = Input.is_action_pressed("look_back")
	frame.radar = Input.is_action_pressed("radar")
	frame.pause = Input.is_action_just_pressed("pause")
	return frame
