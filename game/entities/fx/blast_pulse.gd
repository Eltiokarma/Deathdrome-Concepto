class_name BlastPulse
extends Node3D
## Pulso visual original, sin colision ni temporizacion de dano. La pared llega justo a la
## altura y al radio que dañan: lo que se ve es lo que hay que saltar o esquivar.

const DURATION_S := 0.35
## Por debajo de este radio es la marca de un estado: sin chispas ni polvo.
const LOUD_RADIUS_M := 3.0

var _elapsed: float = 0.0
var _radius: float = 1.0
var _height: float = 1.0
var _wall: ShaderMaterial = FxKit.shaded(FxKit.WAVE)
var _floor: ShaderMaterial = FxKit.shaded(FxKit.SHOCK)
var _mesh: MeshInstance3D
var _ring: MeshInstance3D


func _ready() -> void:
	add_to_group("weapon_effects")
	process_mode = Node.PROCESS_MODE_PAUSABLE


func setup(radius: float, height: float, tint: Color) -> void:
	_radius = radius
	_height = height
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = 1.0
	cylinder.bottom_radius = 1.0
	cylinder.height = 1.0
	cylinder.radial_segments = 48
	cylinder.rings = 0
	cylinder.cap_top = false
	cylinder.cap_bottom = false
	_wall.set_shader_parameter(&"tone", tint)
	_wall.set_shader_parameter(&"puff", FxKit.cloud_noise())
	_floor.set_shader_parameter(&"tone", tint)
	_mesh = FxKit.drawn(cylinder, _wall, Vector3(0, height * 0.5, 0))
	add_child(_mesh)
	var plane := PlaneMesh.new()
	plane.size = Vector2(2, 2)
	_ring = FxKit.drawn(plane, _floor, Vector3(0, 0.06, 0))
	add_child(_ring)
	if radius >= LOUD_RADIUS_M:
		add_child(FxKit.embers(28, tint, DURATION_S * 0.9, radius * 1.6, true))
	_spread(0.01, 0.0)


func _process(delta: float) -> void:
	_elapsed += delta
	var weight: float = clampf(_elapsed / DURATION_S, 0.0, 1.0)
	if _mesh != null:
		_spread(maxf(0.01, _radius * weight), weight)
	if weight >= 1.0:
		queue_free()


func _spread(reach: float, weight: float) -> void:
	_mesh.scale = Vector3(reach, _height, reach)
	_ring.scale = Vector3(reach, 1.0, reach)
	_wall.set_shader_parameter(&"age", weight)
	_floor.set_shader_parameter(&"age", weight)
