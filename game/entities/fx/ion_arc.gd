class_name IonArc
extends Node3D
## Rayo quebrado del látigo iónico: solo visual, sin colisión ni daño. Se apaga solo.

const DURATION_S := 0.25
const SEGMENT_M := 2.5
const JITTER_M := 0.45
const WIDTH_M := 0.12

var _elapsed: float = 0.0
var _material := StandardMaterial3D.new()


func _ready() -> void:
	add_to_group("weapon_effects")
	process_mode = Node.PROCESS_MODE_PAUSABLE


## Agregar al árbol antes de llamar: traza tramos en zigzag entre los dos puntos.
func setup(from: Vector3, to: Vector3, tint: Color) -> void:
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.albedo_color = tint
	var count: int = maxi(1, ceili(from.distance_to(to) / SEGMENT_M))
	var previous: Vector3 = from
	for index: int in range(1, count + 1):
		var point: Vector3 = from.lerp(to, float(index) / count)
		if index < count:
			# Zigzag fijo (sin azar): alterna a un lado y a otro, y arriba y abajo.
			var side: float = JITTER_M if index % 2 == 0 else -JITTER_M
			point += Vector3(side, side * 0.5 * (1.0 if index % 3 == 0 else -1.0), 0.0)
		_add_segment(previous, point)
		previous = point


func _process(delta: float) -> void:
	_elapsed += delta
	_material.albedo_color.a = 1.0 - clampf(_elapsed / DURATION_S, 0.0, 1.0)
	if _elapsed >= DURATION_S:
		queue_free()


func _add_segment(from: Vector3, to: Vector3) -> void:
	if from.is_equal_approx(to):
		return
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(WIDTH_M, WIDTH_M, from.distance_to(to))
	mesh.mesh = box
	mesh.material_override = _material
	add_child(mesh)
	mesh.global_position = (from + to) * 0.5
	var heading: Vector3 = (to - from).normalized()
	mesh.look_at(to, Vector3.UP if absf(heading.y) < 0.99 else Vector3.RIGHT)
