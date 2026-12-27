class_name ImpactFeedback
extends Node
## Golpes que siente quien maneja: vibración del mando y sacudida corta de la cámara. Es el
## único sitio que las manda. El motor andando no vibra (a los diez segundos ya no se siente):
## solo caídas, choques, daño y derrape. Cada una se apaga en Opciones.

const SHAKE_MAX_S := 0.35
const SHAKE_MAX_M := 0.16
const RUMBLE_MAX_S := 0.28
## Golpe (m/s) que apenas se nota y golpe a tope: el salto normal cae a 12 y no molesta.
const SOFT_HIT_MPS := 9.0
const HARD_HIT_MPS := 24.0
const HEAVY_DAMAGE := 60.0
const DRIFT_FROM_MPS := 5.0
const DRIFT_REFRESH_S := 0.05

## Quien manda la vibración: (suave, fuerte, segundos). Las pruebas lo cambian.
var rumble: Callable = _rumble_joypad
var shake_left: float = 0.0
var _shake: float = 0.0
var _drift_wait: float = 0.0
var _time: float = 0.0

@onready var _view: RunnerCamera = get_parent() as RunnerCamera


func _ready() -> void:
	var runner: Runner = _view.get_parent() as Runner
	runner.motor.bumped.connect(_on_bumped)
	EventBus.runner_damaged.connect(_on_damaged)


func hit(strength: float) -> void:
	strength = clampf(strength, 0.0, 1.0)
	if strength <= 0.0 or not _is_driven():
		return
	if UserSettings.flag(UserSettingsStore.CAMERA_SHAKE):
		shake_left = SHAKE_MAX_S
		_shake = maxf(_shake, strength * SHAKE_MAX_M)
	if UserSettings.flag(UserSettingsStore.VIBRATION):
		rumble.call(strength * 0.4, strength, lerpf(0.1, RUMBLE_MAX_S, strength))


func _process(delta: float) -> void:
	if shake_left <= 0.0:
		return
	_time += delta
	shake_left = maxf(0.0, shake_left - delta)
	var reach: float = _shake * pow(shake_left / SHAKE_MAX_S, 2.0)
	_view.camera.h_offset = reach * sin(_time * 71.0)
	_view.camera.v_offset = reach * sin(_time * 97.0 + 1.0)
	if shake_left <= 0.0:
		_shake = 0.0
		_view.camera.h_offset = 0.0
		_view.camera.v_offset = 0.0


func _physics_process(delta: float) -> void:
	_drift_wait -= delta
	if _drift_wait > 0.0 or not UserSettings.flag(UserSettingsStore.VIBRATION) or not _is_driven():
		return
	_drift_wait = DRIFT_REFRESH_S
	var runner: Runner = _view.runner
	var slide: float = absf(runner.velocity.dot(runner.global_basis.x))
	if runner.is_on_floor() and slide > DRIFT_FROM_MPS:
		rumble.call(clampf(slide / 40.0, 0.1, 0.4), 0.0, DRIFT_REFRESH_S * 2.0)


func _on_bumped(speed: float) -> void:
	hit(inverse_lerp(SOFT_HIT_MPS, HARD_HIT_MPS, speed))


func _on_damaged(victim: Runner, info: DamageInfo, _remaining: float) -> void:
	if victim == _view.runner and info != null:
		hit(info.amount / HEAVY_DAMAGE)


func _is_driven() -> bool:
	return _view.runner != null and _view.runner.controller is PlayerInput


func _rumble_joypad(weak: float, strong: float, seconds: float) -> void:
	for device: int in Input.get_connected_joypads():
		Input.start_joy_vibration(device, weak, strong, seconds)
