class_name AntigravZone
extends Node3D
## Sección antigravedad: caja apoyada en el suelo que, mientras está activa, multiplica la
## gravedad de los Runners que están dentro por `antigrav.gravity_mult`. No empuja: quien
## rueda sigue en el suelo y quien salta hace un supersalto. El motor consulta
## `gravity_scale_at` en cada paso, así que no guarda estado en el Runner: salir, apagarse,
## reaparecer dentro o liberar la sección devuelven la gravedad normal sin más.

## Violeta azulado: no coincide con ningún Runner, rampa ni portal de enlace. El pickup de
## escudo usa un violeta parecido, pero es un cubo pequeño que gira.
const COLOR := Color(0.56, 0.45, 1.0)
const MARK_ALPHA := 0.1
const EDGE_IDLE_ALPHA := 0.35
const EDGE_ACTIVE_ALPHA := 0.95
const VOLUME_ALPHA := 0.1
const EDGE_WIDTH_M := 0.35
const MARK_Y_M := 0.03
const VOLUME_LIFT_M := 0.08
## Tolerancia bajo la base: el origen del Runner oscila unos milímetros sobre el suelo.
const FLOOR_MARGIN_M := 0.5
const MOTE_SPEED_MPS := 2.4
const MOTES_PER_M2 := 0.12
const MOTES_MAX := 220

## Secciones en el árbol; `gravity_scale_at` solo mira las activas.
static var _zones: Array[AntigravZone] = []

## Ancho (X), alto (Y) y largo (Z) de la caja; el origen del nodo es el centro de la base.
@export var size := Vector3(12.0, 6.0, 12.0)
var active: bool = false
var time_left: float = 0.0
## Marca del suelo y sus cuatro filos en una malla por estado: un solo dibujo.
var _mark := MeshInstance3D.new()
var _mark_idle: ArrayMesh
var _mark_active: ArrayMesh
var _volume: MeshInstance3D
var _motes: CPUParticles3D


## Multiplicador de gravedad en un punto del mundo: el menor de las secciones activas que
## lo contienen (solapadas no se acumulan) o 1.0 fuera de todas.
static func gravity_scale_at(world_point: Vector3) -> float:
	var scale_value: float = 1.0
	for zone: AntigravZone in _zones:
		if zone.active and zone.contains(world_point):
			scale_value = minf(scale_value, Balance.get_f("antigrav.gravity_mult"))
	return scale_value


func _enter_tree() -> void:
	if self not in _zones:
		_zones.append(self)


func _exit_tree() -> void:
	_zones.erase(self)


func _ready() -> void:
	add_to_group("antigrav_zones")
	_build_visual()
	_update_visual()
	EventBus.round_intro_started.connect(_on_round_intro)


func _physics_process(delta: float) -> void:
	tick(delta)


## Avanza la cuenta atrás. Público para las pruebas.
func tick(delta: float) -> void:
	if not active or get_tree().paused or not is_finite(delta) or delta <= 0.0:
		return
	time_left = maxf(0.0, time_left - delta)
	if time_left == 0.0:
		deactivate()


func contains(world_point: Vector3) -> bool:
	var point: Vector3 = to_local(world_point)
	return (absf(point.x) <= size.x * 0.5 and absf(point.z) <= size.z * 0.5
			and point.y >= -FLOOR_MARGIN_M and point.y <= size.y)


## Enciende la sección `seconds` segundos; si ya estaba encendida, conserva el mayor plazo.
func activate(seconds: float, trigger: Runner = null) -> void:
	if not is_finite(seconds) or seconds <= 0.0:
		return
	var was_active: bool = active
	active = true
	time_left = maxf(time_left, seconds)
	_update_visual()
	if not was_active:
		EventBus.antigrav_started.emit(self, trigger, time_left)


func deactivate() -> void:
	if not active:
		return
	active = false
	time_left = 0.0
	_update_visual()
	EventBus.antigrav_ended.emit(self)


func _on_round_intro(_domain: int, _round: int, _quota: int) -> void:
	deactivate()


func _build_visual() -> void:
	_mark_idle = _mark_mesh(EDGE_IDLE_ALPHA)
	_mark_active = _mark_mesh(EDGE_ACTIVE_ALPHA)
	_mark.name = "Mark"
	_mark.position.y = MARK_Y_M
	add_child(_mark)
	var volume_material: StandardMaterial3D = _flat_material(VOLUME_ALPHA)
	volume_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	# Despegado del suelo: una cara coplanaria con el piso parpadea.
	_volume = _slab(size - Vector3(0, VOLUME_LIFT_M, 0), volume_material)
	_volume.name = "Volume"
	_volume.position.y = (size.y + VOLUME_LIFT_M) * 0.5
	_motes = CPUParticles3D.new()
	_motes.name = "Motes"
	_motes.amount = clampi(roundi(size.x * size.z * MOTES_PER_M2), 8, MOTES_MAX)
	_motes.lifetime = size.y / MOTE_SPEED_MPS
	_motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_motes.emission_box_extents = Vector3(size.x * 0.5, 0.05, size.z * 0.5)
	_motes.direction = Vector3.UP
	_motes.spread = 0.0
	_motes.gravity = Vector3.ZERO
	_motes.initial_velocity_min = MOTE_SPEED_MPS * 0.7
	_motes.initial_velocity_max = MOTE_SPEED_MPS
	var mote := BoxMesh.new()
	mote.size = Vector3(0.12, 0.5, 0.12)
	mote.material = _flat_material(0.8)
	_motes.mesh = mote
	_motes.position.y = 0.1
	add_child(_motes)


func _update_visual() -> void:
	if _volume == null:
		return
	_mark.mesh = _mark_active if active else _mark_idle
	_volume.visible = active
	_motes.emitting = active
	_motes.visible = active


func _mark_mesh(edge_alpha: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_box(tool, Vector3(size.x, 0.02, size.z), Vector3.ZERO, MARK_ALPHA)
	for side: float in [-1.0, 1.0]:
		_append_box(tool, Vector3(size.x, 0.04, EDGE_WIDTH_M),
				Vector3(0, 0, side * (size.z - EDGE_WIDTH_M) * 0.5), edge_alpha)
		_append_box(tool, Vector3(EDGE_WIDTH_M, 0.04, size.z),
				Vector3(side * (size.x - EDGE_WIDTH_M) * 0.5, 0, 0), edge_alpha)
	var material: StandardMaterial3D = _flat_material(1.0)
	material.vertex_color_use_as_albedo = true
	tool.set_material(material)
	return tool.commit()


## La opacidad va en el color de vértice; el tono, en el material.
func _append_box(tool: SurfaceTool, box_size: Vector3, center: Vector3, alpha: float) -> void:
	var box := BoxMesh.new()
	box.size = box_size
	var arrays: Array = box.get_mesh_arrays()
	tool.set_color(Color(1, 1, 1, alpha))
	for index: int in arrays[Mesh.ARRAY_INDEX]:
		tool.add_vertex(arrays[Mesh.ARRAY_VERTEX][index] + center)


func _flat_material(alpha: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(COLOR, alpha)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return material


func _slab(box_size: Vector3, material: StandardMaterial3D) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = box_size
	box.material = material
	mesh.mesh = box
	add_child(mesh)
	return mesh
