class_name DomainVisibility
extends Node
## No dibuja lo que un muro del Dominio 1 ya tapa: pickups, torres, antigravedad, portales de
## enlace y rótulos de las salas donde no está la cámara. Solo cambia `layers`, nunca
## `visible`: el radar pregunta por la visibilidad de los pickups, y aquí nada es de juego.
##
## Por qué se puede: las cuatro salas tienen muros de `room_ceiling` y un deflector de suelo a
## techo tras su puerta, así que por las conexiones no se ve el interior de otra sala. Con la
## cámara más alta que los muros (espectador, vistas aéreas) se mira objeto por objeto si la
## línea pasa por encima. Fuera del nivel no se esconde nada.

## Grupo de los rótulos del nivel que solo se leen desde su propia zona.
const LABEL_GROUP := &"zone_label"
const PROP_GROUPS: Array[StringName] = [
	&"pickups", &"fusion_towers", &"antigrav_zones", &"zone_buttons", &"link_portals",
	LABEL_GROUP,
]
## Deflector de cada sala (primer bloque de su planta): semiancho, eje y cara del fondo.
const SHIELD_HALF_M := 9.0
const SHIELD_MID_M := 9.0
const SHIELD_END_M := 10.0
## Por debajo de la corona de los muros: con menos margen se asomaría lo que sobresale.
const LOW_MARGIN_M := 1.0
## Desde este ancho un objeto se prueba por sus esquinas y no solo por el centro.
const WIDE_M := 10.0
const MOVE_M := 0.25

var _greybox: PenalAltiplanoGreybox
## Por objeto: dibujos, sus capas, zona (0 = hub), puntos altos y si se está dibujando.
var _props: Array[Dictionary] = []
var _collected: bool = false
var _last := Vector3.INF


func _ready() -> void:
	_greybox = get_parent() as PenalAltiplanoGreybox
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Después de las cámaras del mismo fotograma.
	process_priority = 1000


func _process(_delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	if not _collected:
		collect()
	if camera.global_position.distance_squared_to(_last) > MOVE_M * MOVE_M:
		update_from(camera.global_position)


## Reúne los objetos una vez: ninguno se crea ni se muda durante la partida.
func collect() -> void:
	_collected = true
	_props.clear()
	var level: Node = _greybox.get_parent()
	for group: StringName in PROP_GROUPS:
		for node: Node in get_tree().get_nodes_in_group(group):
			if level.is_ancestor_of(node):
				_add(node as Node3D, _greybox.area_at((node as Node3D).global_position))
	var art: Node = _greybox.get_node_or_null("Art")
	if art == null:
		return
	for zone: Node in art.get_children():
		_add(zone as Node3D, -1)


func update_from(eye: Vector3) -> void:
	_last = eye
	var area: int = _greybox.area_at(eye)
	var low: bool = eye.y < _greybox.room_ceiling - LOW_MARGIN_M
	for prop: Dictionary in _props:
		_show(prop, _sees(eye, area, low, prop))


## Objetos dibujados o no, para pruebas y mediciones: nodo → si se dibuja.
func shown() -> Dictionary:
	var result: Dictionary = {}
	for prop: Dictionary in _props:
		result[prop.node] = prop.shown
	return result


func _sees(eye: Vector3, area: int, low: bool, prop: Dictionary) -> bool:
	if area < 0:
		return true
	if low:
		# Pasado el deflector de una sala, tampoco se ven el hub ni el resto del arte. Una
		# bóveda que pasa del muro solo tiene cara por dentro: desde otra sala se vería rota.
		var deep: bool = area > 0 and (
				eye.dot(_greybox.GATES[area]) > _greybox.corridor_end + SHIELD_END_M)
		if prop.room < 0:
			return not deep or prop.near[area]
		return not deep if prop.room == 0 else prop.room == area
	if prop.room < 0 or prop.room == area:
		return true
	for point: Vector3 in prop.points:
		if ((area == 0 or _clears(eye, point, area))
				and (prop.room == 0 or _clears(point, eye, prop.room))):
			return true
	return false


## Si la línea de `inside` (en la sala `gate`) a `outside` sale por encima del muro o por la
## puerta sin dar en el deflector.
func _clears(inside: Vector3, outside: Vector3, gate: int) -> bool:
	var a: Vector2 = _local(inside, gate)
	var b: Vector2 = _local(outside, gate)
	var size: float = 2.0 * _greybox.room_half
	# El ojo puede estar en la conexión, no en la sala: no hay muro que lo encierre.
	if a.y <= 0.0:
		return true
	var step: Vector2 = b - a
	var leave: float = 1.0
	if absf(b.x) > _greybox.room_half:
		leave = minf(leave, (signf(b.x) * _greybox.room_half - a.x) / step.x)
	if b.y < 0.0:
		leave = minf(leave, -a.y / step.y)
	elif b.y > size:
		leave = minf(leave, (size - a.y) / step.y)
	if lerpf(inside.y, outside.y, leave) >= _greybox.room_ceiling:
		return true
	var door: Vector2 = a + step * leave
	if door.y > 0.01 or absf(door.x) > _greybox.GATE_WIDTH / 2.0:
		return false
	return a.y <= SHIELD_END_M or absf(
			a.x + step.x * (SHIELD_MID_M - a.y) / step.y) > SHIELD_HALF_M


func _local(point: Vector3, gate: int) -> Vector2:
	var axis: Vector3 = _greybox.GATES[gate]
	return Vector2(point.dot(axis.cross(Vector3.UP)), point.dot(axis) - _greybox.corridor_end)


## `room` −1 es arte: `near` dice desde qué salas es propio (la sala y su conexión).
func _add(node: Node3D, room: int) -> void:
	var visuals: Array[Node] = node.find_children("*", "GeometryInstance3D", true, false)
	if node is GeometryInstance3D:
		visuals.append(node)
	if visuals.is_empty():
		return
	var layers: Array[int] = []
	var box := AABB(node.global_position, Vector3.ZERO)
	for index: int in visuals.size():
		var visual: GeometryInstance3D = visuals[index]
		var piece: AABB = visual.global_transform * visual.get_aabb()
		box = piece if index == 0 else box.merge(piece)
		layers.append(visual.layers)
	var top: float = box.end.y
	# La caja de un rótulo que gira hacia la cámara es un cubo del ancho del texto: sin tope
	# pasaría por encima del muro, y nada de lo que se juega llega al techo.
	var reach: float = minf(top, _greybox.room_ceiling - 0.5)
	var center := Vector3(box.get_center().x, reach, box.get_center().z)
	var points := PackedVector3Array([center])
	if maxf(box.size.x, box.size.z) > WIDE_M:
		for x: float in [box.position.x, box.end.x]:
			for z: float in [box.position.z, box.end.z]:
				points.append(Vector3(x, reach, z))
	var near: Dictionary = {}
	if room < 0:
		for gate: int in _greybox.GATES:
			# Un metro adentro de la conexión y de la sala: a quien toque, es de esa sala.
			var axis: Vector3 = _greybox.GATES[gate]
			near[gate] = (box.grow(1.0).has_point(axis * (_greybox.corridor_end - 5.0))
					or box.grow(1.0).has_point(axis * (_greybox.corridor_end + 5.0)))
	_props.append({
		"node": node, "room": room, "visuals": visuals, "layers": layers, "points": points,
		"near": near, "shown": true,
	})


func _show(prop: Dictionary, value: bool) -> void:
	if prop.shown == value:
		return
	prop.shown = value
	for index: int in prop.visuals.size():
		(prop.visuals[index] as VisualInstance3D).layers = prop.layers[index] if value else 0
