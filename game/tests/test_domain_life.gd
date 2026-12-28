extends GutTest
## Lo que se mueve en el Dominio 1 es solo dibujo: no choca y no se repite en el reflejo.

const SANDBOX := preload("res://levels/domain_01/penal_altiplano_sandbox.tscn")
## Lo propio de cada zona (docs/09 §3.2).
const SIGNATURES: Dictionary = {
	"Room1": "Counter", "Room2": "Flywheels", "Room4": "Searchlight", "Patio5": "Bugs",
	"Patio6": "Caustics", "Patio8": "Ichu",
}

var _level: Node
var _greybox: PenalAltiplanoGreybox
var _art: Node3D
var _life: DomainLife


func before_all() -> void:
	_level = SANDBOX.instantiate()
	add_child(_level)
	_greybox = _level.get_node("Greybox")
	_art = _greybox.get_node("Art")
	for node: Node in _art.get_children(true):
		if node is DomainLife:
			_life = node


func after_all() -> void:
	_level.free()


func test_every_zone_has_its_own_moving_piece() -> void:
	assert_not_null(_life)
	for zone: String in SIGNATURES:
		assert_not_null(_art.get_node(zone).find_child(SIGNATURES[zone] + "*", true, false), zone)


func test_nothing_that_moves_can_be_hit() -> void:
	assert_eq(_art.find_children("*", "CollisionObject3D", true, false).size(), 0)


func test_moving_pieces_stay_out_of_the_floor_reflection() -> void:
	var ichu: GeometryInstance3D = _art.get_node("Patio8").find_child("Ichu", true, false)
	assert_eq(ichu.layers, DomainLife.RENDER_LAYER)
	assert_ne(DomainLife.RENDER_LAYER, DomainArt.RENDER_LAYER)


func test_the_air_takes_the_colour_of_the_zone() -> void:
	for area: int in range(9):
		assert_true(DomainLife.AIR.has(area), "Zona %d" % area)
		assert_between(DomainLife.HAZE[area].x, 40.0, 90.0, "La pelea cercana queda sin niebla")
		assert_between(DomainLife.HAZE[area].y, 1.0, 1.101, "Los colores que avisan no cambian")
	var camera := Camera3D.new()
	add_child_autofree(camera)
	camera.make_current()
	var spot: Vector2 = _greybox.room_point(0.0, 64.0, 7)
	camera.global_position = Vector3(spot.x, 3, spot.y)
	assert_eq(_greybox.area_at(camera.global_position), 7)
	var world: Environment = get_viewport().find_world_3d().environment
	world.adjustment_contrast = 1.0
	_life._process(1.0 / 60.0)
	assert_lt(world.adjustment_contrast, 1.01, "Al cruzar cambia de a poco")
	for _step: int in 40:
		_life._process(0.2)
	assert_almost_eq(world.fog_depth_begin, DomainLife.HAZE[7].x, 0.5)
	assert_almost_eq(world.adjustment_contrast, DomainLife.HAZE[7].y, 0.005)
	var air: Color = world.fog_light_color
	assert_almost_eq(air.r, DomainLife.AIR[7].r, 0.01)
	assert_almost_eq(air.b, DomainLife.AIR[7].b, 0.01)


## El charco solo repite lo que está cerca: las zonas detrás de los muros costaban igual.
func test_the_floor_reflects_only_nearby_zones() -> void:
	var mirror: FloorMirror
	for child: Node in _art.get_children(true):
		if child is FloorMirror:
			mirror = child
	assert_not_null(mirror)
	mirror.mark_near(Vector3(0, 2, 0))
	var near: Array[MeshInstance3D] = []
	for mesh: MeshInstance3D in mirror._zones:
		assert_eq(mesh.layers, FloorMirror.NEAR_LAYER)
		var dry: ShaderMaterial = mesh.material_override
		assert_null(dry.get_shader_parameter(&"mirror"), "No se lee a sí mismo")
		if mesh.visible:
			near.append(mesh)
	assert_gt(near.size(), 0)
	assert_lt(near.size(), mirror._zones.size())
	for mesh: MeshInstance3D in near:
		assert_lt(Vector2(mesh.position.x, mesh.position.z).length(), 70.0, "Solo hub y corredores")
