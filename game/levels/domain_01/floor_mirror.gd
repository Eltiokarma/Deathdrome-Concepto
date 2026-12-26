class_name FloorMirror
extends Node
## Reflejo del piso mojado: una segunda cámara, reflejada bajo el suelo, dibuja la escena a
## media resolución y `domain_fine.gdshader` la lee en los charcos. Desde abajo el suelo no se
## ve (solo tiene cara de arriba), así que no hace falta recortar nada.

const SCALE: float = 0.5
## Más lejos el charco ya no deja ver qué refleja: no se dibuja dos veces.
const REACH_M: float = 110.0

## Partículas y cascos con detalle: el charco ondula y no los deja distinguir.
const HIDDEN: int = DomainLife.RENDER_LAYER | RunnerModel.DETAIL_LAYER

var _viewport := SubViewport.new()
var _camera := Camera3D.new()
var _materials: Array[ShaderMaterial] = []


static func attach(parent: Node, materials: Array[ShaderMaterial]) -> FloorMirror:
	var mirror := FloorMirror.new()
	mirror.name = "FloorMirror"
	mirror._materials = materials
	parent.add_child(mirror, false, Node.INTERNAL_MODE_BACK)
	return mirror


func _ready() -> void:
	process_priority = 1000
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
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
		return
	eye.cull_mask &= ~RunnerModel.MIRROR_LAYER
	var size := Vector2i(get_viewport().get_visible_rect().size * SCALE)
	if _viewport.size != size:
		_viewport.size = size
	_camera.fov = eye.fov
	_camera.keep_aspect = eye.keep_aspect
	_camera.near = eye.near
	_camera.far = minf(eye.far, REACH_M)
	_camera.cull_mask = (eye.cull_mask | RunnerModel.MIRROR_LAYER) & ~HIDDEN
	_camera.global_transform = mirrored(eye.global_transform)
	_camera.make_current()


## La cámara vista en el espejo del suelo. Un reflejo puro no es una rotación: se da vuelta el
## eje vertical y el shader lee la imagen de abajo hacia arriba.
static func mirrored(at: Transform3D) -> Transform3D:
	var flip := Vector3(1, -1, 1)
	var right: Vector3 = (at.basis.x * flip).normalized()
	var back: Vector3 = (at.basis.z * flip).normalized()
	return Transform3D(Basis(right, back.cross(right), back), at.origin * flip)
