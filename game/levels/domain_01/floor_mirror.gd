class_name FloorMirror
extends Node
## Reflejo del piso mojado: una segunda cámara, reflejada bajo el suelo, dibuja la escena a
## media resolución y `domain_fine.gdshader` la lee en los charcos. Desde abajo el suelo no se
## ve (solo tiene cara de arriba), así que no hace falta recortar nada.

const SCALE: float = 0.5
## Más lejos el charco ya no deja ver qué refleja: no se dibuja dos veces.
const REACH_M: float = 95.0

## Partículas y cascos con detalle: el charco ondula y no los deja distinguir.
const HIDDEN: int = DomainArt.RENDER_LAYER | DomainLife.RENDER_LAYER | RunnerModel.DETAIL_LAYER

## Zonas del nivel que están cerca: solo esas se repiten. Las demás las tapan los muros y
## costaban lo mismo que verlas.
const NEAR_LAYER: int = 32
## Lo que solo existe en el reflejo.
const ONLY_MIRROR: int = NEAR_LAYER | RunnerModel.MIRROR_LAYER
const NEAR_M: float = 45.0

var _viewport := SubViewport.new()
var _camera := Camera3D.new()
## Copia de cada malla de zona, solo para el reflejo → su caja en el mundo. Lleva un material
## que no lee el reflejo: dibujar sobre la misma imagen que se lee falla en el navegador.
var _zones: Dictionary = {}
var _materials: Array[ShaderMaterial] = []


static func attach(parent: Node, materials: Array[ShaderMaterial]) -> FloorMirror:
	var mirror := FloorMirror.new()
	mirror.name = "FloorMirror"
	mirror._materials = materials
	for mesh: Node in parent.find_children("*", "MeshInstance3D", true, false):
		mirror._add_twin(mesh as MeshInstance3D)
	parent.add_child(mirror, false, Node.INTERNAL_MODE_BACK)
	return mirror


func _ready() -> void:
	process_priority = 1000
	# Hasta tener qué mirar no dibuja: vería el piso que lee su propia imagen.
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_viewport.audio_listener_enable_3d = false
	_viewport.add_child(_camera)
	add_child(_viewport)
	_viewport.world_3d = get_viewport().find_world_3d()
	var air := Environment.new()
	var world: World3D = _viewport.world_3d
	if world.environment != null:
		air = world.environment.duplicate()
	air.glow_enabled = false
	air.fog_enabled = false
	air.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	air.adjustment_enabled = false
	_camera.environment = air
	for material: ShaderMaterial in _materials:
		material.set_shader_parameter(&"mirror", _viewport.get_texture())


func _process(_delta: float) -> void:
	var eye: Camera3D = get_viewport().get_camera_3d()
	var on: bool = (eye != null and eye.global_position.y > 0.05
			and UserSettings.flag(UserSettingsStore.REFLECTIONS))
	_viewport.render_target_update_mode = (SubViewport.UPDATE_ALWAYS if on
			else SubViewport.UPDATE_DISABLED)
	for material: ShaderMaterial in _materials:
		material.set_shader_parameter(&"mirror_on", 1.0 if on else 0.0)
	get_tree().set_group(RunnerModel.MIRROR_GROUP, &"visible", on)
	if not on:
		for twin: MeshInstance3D in _zones:
			twin.visible = false
		return
	eye.cull_mask &= ~ONLY_MIRROR
	var size := Vector2i(get_viewport().get_visible_rect().size * SCALE)
	if _viewport.size != size:
		_viewport.size = size
	mark_near(eye.global_position)
	_camera.fov = eye.fov
	_camera.keep_aspect = eye.keep_aspect
	_camera.near = eye.near
	_camera.far = minf(eye.far, REACH_M)
	_camera.cull_mask = (eye.cull_mask | ONLY_MIRROR) & ~HIDDEN
	_camera.global_transform = mirrored(eye.global_transform)
	_camera.make_current()


func _add_twin(mesh: MeshInstance3D) -> void:
	var twin := MeshInstance3D.new()
	twin.mesh = mesh.mesh
	twin.transform = mesh.global_transform
	var dry: ShaderMaterial = mesh.material_override.duplicate()
	dry.set_shader_parameter(&"mirror_on", 0.0)
	twin.material_override = dry
	twin.layers = NEAR_LAYER
	twin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	twin.visible = false
	add_child(twin)
	_zones[twin] = twin.transform * twin.get_aabb()


## Enciende en el reflejo las zonas a menos de `NEAR_M` de la cámara.
func mark_near(eye: Vector3) -> void:
	for twin: MeshInstance3D in _zones:
		var box: AABB = _zones[twin]
		twin.visible = eye.distance_to(eye.clamp(box.position, box.end)) < NEAR_M


## La cámara vista en el espejo del suelo. Un reflejo puro no es una rotación: se da vuelta el
## eje vertical y el shader lee la imagen de abajo hacia arriba.
static func mirrored(at: Transform3D) -> Transform3D:
	var flip := Vector3(1, -1, 1)
	var right: Vector3 = (at.basis.x * flip).normalized()
	var back: Vector3 = (at.basis.z * flip).normalized()
	return Transform3D(Basis(right, back.cross(right), back), at.origin * flip)
