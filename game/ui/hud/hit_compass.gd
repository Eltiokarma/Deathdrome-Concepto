class_name HitCompass
extends Control
## Arco alrededor del centro que dice de dónde vino el golpe, respecto a donde mira la cámara:
## arriba = de frente, abajo = por la espalda. Perder tiene que enseñar qué hacer distinto.
## Solo escucha a EventBus; el centro de la pantalla queda libre.

const LIFETIME_S := 1.4
const RADIUS_FRAC := 0.24
const THICKNESS_PX := 9.0
const HALF_ARC := 0.24
const LIGHT_DAMAGE := 5.0
const HEAVY_DAMAGE := 60.0
## Golpes de la misma procedencia suman en un solo arco: el láser pega ocho veces por segundo.
const MERGE_ANGLE := 0.35
const TINT := Color(1.0, 0.27, 0.2)
const MAX_MARKS := 6

var player: Runner
## Cada marca: {from: Vector3, damage: float, left: float}.
var marks: Array[Dictionary] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	EventBus.runner_damaged.connect(_on_damaged)
	set_process(false)


func _process(delta: float) -> void:
	for mark: Dictionary in marks:
		mark.left -= delta
	marks = marks.filter(func(mark: Dictionary) -> bool: return mark.left > 0.0)
	set_process(not marks.is_empty())
	queue_redraw()


## Ángulo en pantalla (0 = arriba, positivo = derecha) de un punto del mundo visto desde `eye`.
static func bearing(eye: Transform3D, at: Vector3, from: Vector3) -> float:
	var offset: Vector3 = (from - at).slide(Vector3.UP)
	var ahead: Vector3 = (-eye.basis.z).slide(Vector3.UP)
	return -ahead.signed_angle_to(offset, Vector3.UP)


func _on_damaged(victim: Runner, info: DamageInfo, _remaining: float) -> void:
	if victim != player or player == null or info == null or info.amount <= 0.0:
		return
	var from: Vector3 = _origin(info)
	if from.is_equal_approx(player.global_position):
		return
	for mark: Dictionary in marks:
		var old: Vector3 = (mark.from - player.global_position).slide(Vector3.UP)
		if absf(old.angle_to((from - player.global_position).slide(Vector3.UP))) < MERGE_ANGLE:
			mark.damage += info.amount
			mark.left = LIFETIME_S
			mark.from = from
			return
	if marks.size() >= MAX_MARKS:
		marks.pop_front()
	marks.append({"from": from, "damage": info.amount, "left": LIFETIME_S})
	set_process(true)


## Quien disparó; si no hay nadie detrás (una torre), por donde entró el golpe.
func _origin(info: DamageInfo) -> Vector3:
	if is_instance_valid(info.source) and info.source != player:
		return (info.source as Node3D).global_position
	if not info.direction.is_zero_approx():
		return player.global_position - info.direction * 10.0
	return player.global_position


func _draw() -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null or player == null or not player.is_inside_tree():
		return
	var center: Vector2 = size * 0.5
	var radius: float = size.y * RADIUS_FRAC
	for mark: Dictionary in marks:
		var turn: float = bearing(camera.global_transform, player.global_position, mark.from)
		var power: float = clampf(inverse_lerp(LIGHT_DAMAGE, HEAVY_DAMAGE, mark.damage), 0.0, 1.0)
		var half: float = HALF_ARC * lerpf(0.7, 1.5, power)
		var alpha: float = clampf(mark.left / LIFETIME_S * 1.6, 0.0, 1.0)
		var from: float = turn - PI / 2.0 - half
		draw_arc(center, radius, from, from + half * 2.0, 24, Color(0, 0, 0, alpha * 0.45),
				THICKNESS_PX + 5.0, true)
		draw_arc(center, radius, from, from + half * 2.0, 24, Color(TINT, alpha),
				THICKNESS_PX * lerpf(0.7, 1.3, power), true)
