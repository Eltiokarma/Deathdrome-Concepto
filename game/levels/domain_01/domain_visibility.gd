class_name DomainVisibility
extends Node
## No dibuja lo que un muro del Dominio 1 ya tapa: pickups, torres, antigravedad, portales de
## enlace y rótulos de las salas donde no está la cámara. Solo cambia `layers`, nunca
## `visible`: el radar pregunta por la visibilidad de los pickups, y aquí nada es de juego.
##
## Por qué se puede: salas y patios tienen muros de `room_ceiling` y un deflector de suelo a
## techo tras cada puerta. Un área solo se ve desde otra por sus puertas o, con la cámara más
## alta que los muros (espectador, vistas aéreas), por encima: se mira objeto por objeto si la
## línea sale de un área y entra en la otra por un hueco. Fuera del nivel no se esconde nada.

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
const DOOR_MARGIN_M := 3.0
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
		_add(zone as Node3D, -1, zone.get_meta(&"area"))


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
	if low and not _may_see_low(eye, area, prop):
		return false
	if prop.room < 0 or prop.room == area or low and prop.room == 0:
		return true
	for point: Vector3 in prop.points:
		if ((area == 0 or _clears(eye, point, area))
				and (prop.room == 0 or _clears(point, eye, prop.room))):
			return true
	return false


## Con la cámara bajo la corona de los muros: si el área del objeto puede asomar desde esta.
func _may_see_low(eye: Vector3, area: int, prop: Dictionary) -> bool:
	# Pasado el deflector de una sala, tampoco se ven el hub ni el resto del arte. Una
	# bóveda que pasa del muro solo tiene cara por dentro: desde otra sala se vería rota.
	var deep: bool = DomainPatios.is_patio(area) or area > 0 and (
			eye.dot(_greybox.GATES[area]) > _greybox.corridor_end + SHIELD_END_M)
	if prop.room < 0:
		return not deep or _touch(area, prop.near)
	if prop.room == 0:
		return not deep
	return area != 0 and _touch(area, prop.room)


## Si dos áreas son la misma, comparten una puerta o están a los dos lados de un patio.
static func _touch(a: int, b: int) -> bool:
	if a == b:
		return true
	if not DomainPatios.is_patio(a) and not DomainPatios.is_patio(b):
		return a * b != 0 and (a - b) % 2 != 0
	if not DomainPatios.is_patio(a):
		return a in DomainPatios.rooms_of(b)
	return DomainPatios.rooms_of(a).any(func(room: int) -> bool: return (
			room == b or DomainPatios.is_patio(b) and room in DomainPatios.rooms_of(b)))


## Si la línea de `inside` (en el área `gate`) a `outside` sale por encima del muro o por una
## puerta sin dar en el deflector.
func _clears(inside: Vector3, outside: Vector3, gate: int) -> bool:
	if DomainPatios.is_patio(gate):
		return _clears_patio(inside, outside, gate)
	var a: Vector2 = _local(inside, gate)
	var b: Vector2 = _local(outside, gate)
	var size: float = 2.0 * _greybox.room_half
	var step: Vector2 = b - a
	if a.y <= 0.0 and (inside.y >= _greybox.GATE_HEIGHT or b.y <= 0.0
			or absf(a.x + step.x * (SHIELD_MID_M - a.y) / step.y) < SHIELD_HALF_M):
		return inside.y >= _greybox.GATE_HEIGHT or b.y <= 0.0 and _leaves_by_hub(a, b)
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
	if absf(door.x) > _greybox.room_half - 0.01:
		return _in_door(door.y, DomainPatios.DOORS[gate]) and _greybox.is_gate_open(
				DomainPatios.beside(gate, door.x))
	if door.y > 0.01 or absf(door.x) > _greybox.GATE_WIDTH / 2.0:
		return false
	return a.y <= SHIELD_END_M or absf(
			a.x + step.x * (SHIELD_MID_M - a.y) / step.y) > SHIELD_HALF_M


## Desde una conexión (`a`) hacia atrás solo se sale por la boca del hub.
func _leaves_by_hub(a: Vector2, b: Vector2) -> bool:
	var mouth: float = _greybox.hub_radius - _greybox.corridor_end
	var at: float = b.x if b.y >= mouth else a.x + (b.x - a.x) * (mouth - a.y) / (b.y - a.y)
	return absf(at) < _greybox.GATE_WIDTH / 2.0


## Lo mismo en un patio, por el muro (más allá de su grueso) o por una de sus dos puertas.
func _clears_patio(inside: Vector3, outside: Vector3, patio: int) -> bool:
	var axis: Vector3 = _greybox.area_axis(patio)
	var origin: float = DomainPatios.near(_greybox)
	var a := Vector2(inside.dot(axis.cross(Vector3.UP)), inside.dot(axis)) - Vector2.ONE * origin
	var b := Vector2(outside.dot(axis.cross(Vector3.UP)), outside.dot(axis)) - (
			Vector2.ONE * origin)
	var step: Vector2 = b - a
	var leave: float = 1.0
	var side: int = -1
	for index: int in 2:
		var bound: float = 0.0 if b[index] < 0.0 else DomainPatios.SIZE
		if b[index] >= 0.0 and b[index] <= DomainPatios.SIZE:
			continue
		var at: float = clampf((bound - a[index]) / step[index], 0.0, 1.0)
		if at <= leave:
			leave = at
			side = index if bound == 0.0 else 2
	if side < 0 or lerpf(inside.y, outside.y, leave) >= _greybox.room_ceiling:
		return true
	if side == 2 or not _greybox.is_gate_open(patio):
		return false
	var doors: Array = DomainPatios.doors(_greybox, patio)
	var door: Vector2 = a + step * leave
	return _in_door(door.y, doors[0]) if side == 0 else (
			_in_door(door.x - DomainPatios.HALF, doors[1]))


## El muro tiene un metro de grueso: el margen cubre a quien lo cruza en diagonal.
static func _in_door(at: float, door: Array) -> bool:
	return at > door[0] - DOOR_MARGIN_M and at < door[1] + DOOR_MARGIN_M


func _local(point: Vector3, gate: int) -> Vector2:
	var axis: Vector3 = _greybox.GATES[gate]
	return Vector2(point.dot(axis.cross(Vector3.UP)), point.dot(axis) - _greybox.corridor_end)


## `room` −1 es arte de la zona `near`.
func _add(node: Node3D, room: int, near: int = 0) -> void:
	var visuals: Array[Node] = node.find_children("*", "GeometryInstance3D", true, false)
	if node is GeometryInstance3D:
		visuals.append(node)
	if visuals.is_empty():
		return
	var layers: Array[int] = []
	var box := AABB(node.global_position, Vector3.ZERO)
	var measured: bool = false
	for visual: GeometryInstance3D in visuals:
		layers.append(visual.layers)
		# Un rótulo que solo se lee de cerca no decide si el objeto se ve desde otra sala.
		if visual is Label3D and visual.visibility_range_end > 0.0 and (
				visual.visibility_range_end <= FusionTower.LABEL_RANGE_M):
			continue
		var piece: AABB = visual.global_transform * visual.get_aabb()
		box = box.merge(piece) if measured else piece
		measured = true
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
