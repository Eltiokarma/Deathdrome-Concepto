class_name RunnerPose
extends Node
## Mueve ruedas y suspensión a partir de cómo se mueve el Runner. Solo es visual: no toca la
## colisión ni el manejo. Sin Runner encima (menú, lámina) el modelo queda quieto.

const STEER_RESPONSE := 11.0
## Resorte del casco: rebota 2,4 veces por segundo y se frena antes de la segunda.
const SPRING := 230.0
const DAMPING := 17.0
const HEAVE_PER_MPS := 0.16
const HEAVE_MIN_M := -0.05
const HEAVE_MAX_M := 0.035
const DROOP_M := 0.035
const PITCH_PER_MPS2 := 0.0022
const PITCH_MAX_RAD := 0.045
const ROLL_PER_MPS2 := 0.0021
const ROLL_MAX_RAD := 0.055
const LEAN_RESPONSE := 9.0
const WHEEL_TRAVEL_M := 0.05
const WHEEL_DROP_MPS := 0.5
const PROBE_TOP_M := 0.6
## Contorno que se separa del piso: oscuro sobre piso claro y claro sobre piso oscuro.
const OUTLINE_DARK := 0.45
const OUTLINE_LIGHT := 1.4
## Un Runner oscuro (Lloqlla) aclara más, hasta esta claridad.
const OUTLINE_MIN_LUMINANCE := 0.2
## La luz de la zona nueva entra en medio segundo.
const LIGHT_PER_S := 2.0

var materials: Array[ShaderMaterial] = []
var outline: ShaderMaterial
var radii := PackedFloat32Array()
## Cuánto gira cada rueda a tope de volante, en radianes: el modelo pone el tope que no rompe su
## chapa. Cero es una rueda fija.
var steers := PackedFloat32Array()
var centers := PackedVector3Array()
var heave: float = 0.0
var pitch: float = 0.0
var roll: float = 0.0

var _body: Runner
var _poses := PackedVector3Array()
var _heave_speed: float = 0.0
var _last_velocity := Vector3.ZERO
var _last_yaw: float = 0.0
var _steer: float = 0.0
var _probes: Array[Node] = []
var _light: Array = []
var _light_from: Array = []
var _light_blend: float = 1.0


func _ready() -> void:
	_poses.resize(centers.size())
	var node: Node = get_parent()
	while node != null and not node is Runner:
		node = node.get_parent()
	_body = node as Runner
	set_physics_process(_body != null)
	if _body != null:
		_probes = _body.get_node("GroundRays").get_children()
		_last_velocity = _body.velocity
		_last_yaw = _body.rotation.y
		EventBus.area_changed.connect(_on_area_changed)


func _physics_process(delta: float) -> void:
	step(_body.velocity, _body.rotation.y, _body.last_input, _body.is_on_floor(), delta)
	if _body.is_on_floor():
		_seat_wheels(delta)
	_apply()
	if _light_blend < 1.0:
		_blend_light(minf(_light_blend + delta * LIGHT_PER_S, 1.0))


## Ajusta el contorno al piso donde está el Runner.
func set_floor(dim: bool) -> void:
	var shade: float = OUTLINE_DARK
	if dim:
		var color: Color = outline.get_shader_parameter(&"outline_color")
		var luminance: float = color.srgb_to_linear().get_luminance()
		shade = maxf(OUTLINE_LIGHT, OUTLINE_MIN_LUMINANCE / maxf(luminance, 0.01))
	outline.set_shader_parameter(&"shade", shade)


## Luz de la zona: lámpara que manda y rebote, con su fuerza en el alfa. Sin `soft`, de golpe.
func set_light(light: Array, soft: bool = false) -> void:
	_light_from = _light if soft and not _light.is_empty() else light
	_light = light
	_blend_light(0.0 if soft else 1.0)


func _blend_light(weight: float) -> void:
	_light_blend = weight
	var names: Array[StringName] = [&"key", &"fill"]
	for index: int in names.size():
		var tone: Color = (_light_from[index] as Color).lerp(_light[index], weight)
		for material: ShaderMaterial in materials:
			if material != outline:
				material.set_shader_parameter(names[index], tone)


func _on_area_changed(runner: Runner, area: int) -> void:
	if runner == _body:
		set_floor(area in DomainArt.DIM_FLOORS)
		if DomainArt.RUNNER_LIGHT.has(area):
			set_light(DomainArt.RUNNER_LIGHT[area], true)


## Un paso de la pose. Aparte de `_physics_process` para poder probarlo sin escena.
func step(
	velocity: Vector3, yaw: float, frame: InputFrame, grounded: bool, delta: float
) -> void:
	_poses.resize(centers.size())
	var forward: Vector3 = Basis(Vector3.UP, yaw) * Vector3.FORWARD
	var speed: float = velocity.dot(forward)
	var change: Vector3 = velocity - _last_velocity
	var yaw_rate: float = wrapf(yaw - _last_yaw, -PI, PI) / delta
	_last_velocity = velocity
	_last_yaw = yaw
	_steer = lerpf(_steer, -frame.steering, 1.0 - exp(-STEER_RESPONSE * delta))
	for index: int in _poses.size():
		var pose: Vector3 = _poses[index]
		pose.x = fposmod(pose.x - speed * delta / radii[index], TAU)
		pose.y = _steer * steers[index]
		_poses[index] = pose
	# El golpe de la caída entra entero: es velocidad perdida, no una fuerza que se recorte.
	if grounded and change.y > 0.0:
		_heave_speed -= change.y * HEAVE_PER_MPS
	_heave_speed += (-SPRING * heave - DAMPING * _heave_speed) * delta
	heave += _heave_speed * delta
	if heave < HEAVE_MIN_M or heave > HEAVE_MAX_M:
		heave = clampf(heave, HEAVE_MIN_M, HEAVE_MAX_M)
		_heave_speed = 0.0
	var push: float = change.dot(forward) / delta if grounded else 0.0
	var side: float = speed * yaw_rate if grounded else 0.0
	var weight: float = 1.0 - exp(-LEAN_RESPONSE * delta)
	pitch = lerpf(pitch, clampf(push * PITCH_PER_MPS2, -PITCH_MAX_RAD, PITCH_MAX_RAD), weight)
	roll = lerpf(roll, clampf(-side * ROLL_PER_MPS2, -ROLL_MAX_RAD, ROLL_MAX_RAD), weight)
	if not grounded:
		_lift_wheels(PackedFloat32Array(), delta)


func wheel_pose(index: int) -> Vector3:
	return _poses[index]


## Cada rueda busca su suelo con la sonda más cercana: sube al instante y baja de a poco.
func _seat_wheels(delta: float) -> void:
	var lifts := PackedFloat32Array()
	var frame: Transform3D = _body.model.global_transform.affine_inverse()
	for center: Vector3 in centers:
		var best: RayCast3D = null
		for probe: RayCast3D in _probes:
			if probe.is_colliding() and (best == null or _gap(probe, center) < _gap(best, center)):
				best = probe
		lifts.append((frame * best.get_collision_point()).y if best != null else -DROOP_M)
	_lift_wheels(lifts, delta)


func _gap(probe: RayCast3D, center: Vector3) -> float:
	return Vector2(probe.position.x - center.x, probe.position.z - center.z).length_squared()


func _lift_wheels(lifts: PackedFloat32Array, delta: float) -> void:
	for index: int in _poses.size():
		var pose: Vector3 = _poses[index]
		var goal: float = lifts[index] if index < lifts.size() else -DROOP_M
		goal = clampf(goal, -DROOP_M, WHEEL_TRAVEL_M)
		pose.z = goal if goal > pose.z else move_toward(pose.z, goal, WHEEL_DROP_MPS * delta)
		_poses[index] = pose


func _apply() -> void:
	var brake: float = maxf(_body.last_input.brake, 0.0)
	for material: ShaderMaterial in materials:
		material.set_shader_parameter(&"wheel_pose", _poses)
		material.set_shader_parameter(&"body_pose", Vector3(heave, pitch, roll))
		material.set_shader_parameter(&"brake", brake)
