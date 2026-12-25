class_name RunnerCamera
extends Node3D
## Seguimiento visual; SpringArm hace barrido contra mundo y barreras.

var mode: int = 0
var _yaw: float = 0.0
## Subida extra del brazo (m) cuando algo detrás del Runner lo acortaría.
var _lift: float = 0.0
@onready var runner: Runner = get_parent() as Runner
@onready var arm: SpringArm3D = $SpringArm3D
@onready var camera: Camera3D = $SpringArm3D/Camera3D


func _ready() -> void:
	if not runner.is_node_ready():
		await runner.ready
	top_level = true
	_yaw = runner.rotation.y
	arm.add_excluded_object(runner.get_rid())
	_apply_mode()
	add_child(ImpactFeedback.new())


func _physics_process(delta: float) -> void:
	if runner.last_input.cycle_camera:
		mode = (mode + 1) % 3
		_apply_mode()
	var target_yaw: float = runner.rotation.y + (PI if runner.last_input.look_back else 0.0)
	var weight: float = 1.0 - exp(-Balance.get_f("camera.turn_response") * delta)
	_yaw = lerp_angle(_yaw, target_yaw, weight)
	var base: Vector3 = runner.global_position + Vector3.UP * Balance.get_f(_key("height_m"))
	var rise: float = Balance.get_f("camera.blocked_lift_speed_mps") * delta
	_lift = move_toward(_lift, _lift_target(base), rise)
	global_position = base + Vector3.UP * _lift
	global_rotation = Vector3(0, _yaw, 0)
	# Al subir, la cámara mira más abajo para que el Runner no se salga del encuadre.
	var tilt: float = atan2(_lift, maxf(arm.spring_length, 0.01))
	camera.rotation.x = deg_to_rad(Balance.get_f(_key("pitch_deg"))) - tilt


## Con un obstáculo bajo detrás (un murete, el borde de una plataforma) el brazo se acorta y el
## Runner tapa la pantalla: la cámara sube para pasar por encima, hasta donde deje el techo. Se
## mide el brazo a su altura normal, no a la ya subida, para que la decisión no oscile. Contra
## un muro alto subir no gana distancia y se conserva el acortamiento de siempre.
func _lift_target(base: Vector3) -> float:
	if arm.spring_length <= 0.0:
		return 0.0
	var back: Vector3 = Basis(Vector3.UP, _yaw) * Vector3.BACK * arm.spring_length
	var blocked: float = _free_fraction(base, back)
	if blocked >= 1.0:
		return 0.0
	var lift: float = Balance.get_f("camera.blocked_lift_m")
	lift *= _free_fraction(base, Vector3.UP * lift)
	return lift if _free_fraction(base + Vector3.UP * lift, back) > blocked else 0.0


## Fracción de `motion` que la sonda de la cámara recorre sin tocar nada (1 = libre).
func _free_fraction(from: Vector3, motion: Vector3) -> float:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = arm.shape
	query.collision_mask = arm.collision_mask
	query.exclude = [runner.get_rid()]
	query.transform = Transform3D(Basis.IDENTITY, from)
	query.motion = motion
	return get_world_3d().direct_space_state.cast_motion(query)[0]


## Corte de cámara tras un teletransporte: sin esto el rumbo giraría suavizado desde el anterior
## y la subida por obstáculos del sitio viejo se arrastraría al nuevo.
func snap() -> void:
	_yaw = runner.rotation.y + (PI if runner.last_input.look_back else 0.0)
	_lift = 0.0
	camera.rotation.x = deg_to_rad(Balance.get_f(_key("pitch_deg")))
	global_position = runner.global_position + Vector3.UP * Balance.get_f(_key("height_m"))
	global_rotation = Vector3(0, _yaw, 0)
	reset_physics_interpolation()


func _key(field: String) -> String:
	return "camera.%s.%s" % [["near", "far", "cockpit"][mode], field]


func _apply_mode() -> void:
	arm.spring_length = Balance.get_f(_key("distance_m"))
	camera.fov = Balance.get_f("camera.fov_vertical_deg")
	camera.rotation.x = deg_to_rad(Balance.get_f(_key("pitch_deg")))
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	# Evita mirar desde dentro de la malla del propio vehículo.
	runner.model.visible = mode != 2
