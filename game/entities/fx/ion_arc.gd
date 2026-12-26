class_name IonArc
extends Node3D
## Rayo quebrado del látigo iónico: solo visual, sin colisión ni daño. Se apaga solo.

const DURATION_S := 0.25
const SEGMENT_M := 2.5
const JITTER_M := 0.45
const WIDTH_M := 0.55

var _elapsed: float = 0.0
var _material: ShaderMaterial = FxKit.shaded(FxKit.BOLT)


func _ready() -> void:
	add_to_group("weapon_effects")
	process_mode = Node.PROCESS_MODE_PAUSABLE


## Agregar al árbol antes de llamar: traza tramos en zigzag entre los dos puntos. Es una sola
## malla: dos cintas cruzadas por tramo, para que se vea desde cualquier lado.
func setup(from: Vector3, to: Vector3, tint: Color) -> void:
	_material.set_shader_parameter(&"tone", tint)
	var count: int = maxi(1, ceili(from.distance_to(to) / SEGMENT_M))
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var previous: Vector3 = from
	for index: int in range(1, count + 1):
		var point: Vector3 = from.lerp(to, float(index) / count)
		if index < count:
			# Zigzag fijo (sin azar): alterna a un lado y a otro, y arriba y abajo.
			var side: float = JITTER_M if index % 2 == 0 else -JITTER_M
			point += Vector3(side, side * 0.5 * (1.0 if index % 3 == 0 else -1.0), 0.0)
		_add_segment(tool, previous, point, index)
		previous = point
	var bolt: MeshInstance3D = FxKit.drawn(tool.commit(), _material)
	add_child(bolt)
	bolt.global_transform = Transform3D.IDENTITY


func _process(delta: float) -> void:
	_elapsed += delta
	_material.set_shader_parameter(&"power", 1.0 - clampf(_elapsed / DURATION_S, 0.0, 1.0))
	if _elapsed >= DURATION_S:
		queue_free()


func _add_segment(tool: SurfaceTool, from: Vector3, to: Vector3, index: int) -> void:
	if from.is_equal_approx(to):
		return
	var heading: Vector3 = (to - from).normalized()
	var up: Vector3 = Vector3.UP if absf(heading.y) < 0.99 else Vector3.RIGHT
	var side: Vector3 = heading.cross(up).normalized()
	for across: Vector3 in [side, side.cross(heading)]:
		var half: Vector3 = across * WIDTH_M * 0.5
		var corners: Array[Vector3] = [from - half, to - half, to + half, from + half]
		var uvs: Array[Vector2] = [Vector2(index, 0), Vector2(index + 1, 0),
				Vector2(index + 1, 1), Vector2(index, 1)]
		for corner: int in [0, 1, 2, 0, 2, 3]:
			tool.set_uv(uvs[corner])
			tool.add_vertex(corners[corner])
