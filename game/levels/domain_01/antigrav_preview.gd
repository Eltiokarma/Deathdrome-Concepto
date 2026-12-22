class_name AntigravPreview
extends Node
## `--antigrav-preview`: vista de revisión de una sección antigravedad. El Runner del jugador
## espera ante la sección A de la sala 2 (apagada), pisa la placa, hace el supersalto y frena
## sobre el mirador de +6 m. Cámara fija de lado; imprime cada hito con su tiempo.

const GATE := 2
const SECTION := "A"
const START := Vector2(54, 2)
const DECK_FACE_D := 50.0
const WAIT_S := 2.0
## Salta cuando el tramo por encima de +6 m (0.67…1.45 s tras saltar) cae sobre el mirador.
const JUMP_LEAD_S := 1.2
const CAMERA_SPOT := Vector2(64, 4)
const CAMERA_HEIGHT_M := 4.5
const CAMERA_TARGET := Vector3(55, 4.0, 50)
## En el aire la cámara acompaña al Runner: (derecha, arriba, atrás) y punto de mira por delante.
const CHASE_OFFSET := Vector3(6.0, 1.5, 9.0)
const CHASE_LEAD_M := 8.0
## Runner verde: contrasta con el violeta de la sección.
const PREVIEW_RUNNER := &"wikuna"

var _time: float = 0.0
var _jumped: bool = false
var _landed: bool = false
var _camera := Camera3D.new()
@onready var _greybox: PenalAltiplanoGreybox = get_parent().get_node("Greybox")
@onready var _runner: Runner = get_parent().get_node("Runner")
@onready var _zone: AntigravZone = _greybox.get_node("Antigrav/Zone%d%s" % [GATE, SECTION])


func _ready() -> void:
	var axis: Vector3 = _greybox.GATES[GATE]
	var start: Vector2 = _greybox.room_point(START.x, START.y, GATE)
	_runner.controller = null
	_runner.setup(PREVIEW_RUNNER)
	_runner.reset_at(Vector3(start.x, 0.1, start.y), atan2(-axis.x, -axis.z))
	var spot: Vector2 = _greybox.room_point(CAMERA_SPOT.x, CAMERA_SPOT.y, GATE)
	var target: Vector2 = _greybox.room_point(CAMERA_TARGET.x, CAMERA_TARGET.z, GATE)
	_camera.fov = 60.0
	add_child(_camera)
	_camera.look_at_from_position(Vector3(spot.x, CAMERA_HEIGHT_M, spot.y),
			Vector3(target.x, CAMERA_TARGET.y, target.y))
	EventBus.antigrav_started.connect(func(_zone_node: Node3D, _trigger: Runner,
			seconds: float) -> void: print("ANTIGRAV %.2f s: encendida %.0f s" % [_time, seconds]))


func _physics_process(delta: float) -> void:
	_camera.make_current()
	_time += delta
	var frame := InputFrame.new()
	if _time < WAIT_S:
		_runner.input_frame = frame
		return
	var axis: Vector3 = _greybox.GATES[GATE]
	var along: float = _runner.global_position.dot(axis) - _greybox.corridor_end
	var speed: float = _runner.velocity.dot(axis)
	frame.throttle = 1.0
	if not _jumped and _zone.active and along > DECK_FACE_D - JUMP_LEAD_S * speed:
		_jumped = true
		frame.jump = true
		print("ANTIGRAV %.2f s: salta en d=%.1f a %.1f m/s" % [_time, along, speed])
	elif _jumped:
		frame.throttle = 0.0
		frame.brake = 1.0 if _runner.is_on_floor() else 0.0
		if not _landed and _runner.is_on_floor():
			_landed = true
			print("ANTIGRAV %.2f s: aterriza en d=%.1f a %.2f m de altura" % [
				_time, along, _runner.global_position.y])
	_runner.input_frame = frame
	if _jumped:
		var here: Vector3 = _runner.global_position
		var side: Vector3 = axis.cross(Vector3.UP)
		_camera.look_at_from_position(here + side * CHASE_OFFSET.x + Vector3.UP * CHASE_OFFSET.y
				- axis * CHASE_OFFSET.z, here + axis * CHASE_LEAD_M)
