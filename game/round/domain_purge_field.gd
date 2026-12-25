class_name DomainPurgeField
extends PurgeField
## PUR-034 en un dominio con salas: un frente por área, desde el muro de fondo de la sala
## hasta el umbral del hub, y después el cierre radial del hub (lógica heredada).
## Las áreas con compuerta cerrada son letales desde el inicio: no hay refugios.
## El nivel (`layout_path`) debe ofrecer `area_at`, `area_far_edge`, `is_gate_open`,
## `hub_radius`, `room_half` y `GATES`.

@export var layout_path: NodePath
## Metros recorridos por los frentes desde el comienzo de la Purga.
var travel: float = 0.0
var _fronts: Dictionary = {}
## Por patio, los dos brazos de la escuadra: uno por cada sala que une.
var _patio_fronts: Dictionary = {}
@onready var layout: Node = get_node(layout_path)


func _ready() -> void:
	super._ready()
	for gate: int in layout.GATES:
		_fronts[gate] = _make_front("Front%d" % gate)
	for patio: int in DomainPatios.LAYOUTS:
		_patio_fronts[patio] = [_make_front("Front%dA" % patio), _make_front("Front%dB" % patio)]


func _make_front(id: String) -> MeshInstance3D:
	var front := MeshInstance3D.new()
	front.name = id
	var box := BoxMesh.new()
	box.size = Vector3(1, 1, 1)
	front.mesh = box
	front.material_override = $Wall.material_override
	front.visible = false
	add_child(front)
	return front


func reset() -> void:
	super.reset()
	hub_radius = layout.hub_radius if layout != null else hub_radius
	radius = hub_radius
	travel = 0.0
	for front: Node in find_children("Front*", "MeshInstance3D", false, false):
		(front as MeshInstance3D).visible = false


## Distancia al centro del hub a la que está el frente de cada sala.
func front_along() -> float:
	return maxf(layout.hub_radius, layout.area_far_edge() - travel)


func max_travel() -> float:
	return layout.area_far_edge() - layout.hub_radius


func contains(point: Vector3) -> bool:
	if radius <= 0.0:
		return true
	var area: int = layout.area_at(point, 0.0)
	if area < 0:
		return true
	if area == 0:
		return Vector2(point.x, point.z).length() >= radius
	if not layout.is_gate_open(area):
		return true
	return _along(point, area) >= front_along()


## Distancia de un punto a lo largo de su área. En un patio manda el eje de la sala más
## lejano: su frente es una escuadra que llega a cada puerta a la vez que el de esa sala.
func _along(point: Vector3, area: int) -> float:
	if not DomainPatios.is_patio(area):
		return point.dot(layout.GATES[area])
	var far: float = -INF
	for room: int in DomainPatios.rooms_of(area):
		far = maxf(far, point.dot(layout.GATES[room]))
	return far


func _advance(delta: float, speed: float) -> void:
	var remaining: float = delta
	if travel < max_travel():
		var used: float = minf(remaining, (max_travel() - travel) / speed)
		travel = minf(max_travel(), travel + speed * used)
		remaining -= used
	if remaining > 0.0:
		radius = maxf(0.0, radius - remaining * hub_radius / Balance.get_f("purge.hub_close_s"))
	_update_fronts()


func _update_fronts() -> void:
	var along: float = front_along()
	for gate: int in _fronts:
		var front: MeshInstance3D = _fronts[gate]
		var axis: Vector3 = layout.GATES[gate]
		front.visible = travel < max_travel() and layout.is_gate_open(gate)
		var width: float = 2.0 * layout.room_half
		front.position = axis * along + Vector3.UP * visual_height * 0.5
		front.scale = Vector3(width, visual_height, 0.5)
		if absf(axis.x) > 0.5:
			front.scale = Vector3(0.5, visual_height, width)
	for patio: int in _patio_fronts:
		_update_patio_front(patio, along)


## Brazos a la vista de los frentes de los patios, como pares [desde, hasta]: para el radar.
func patio_lines() -> Array:
	var result: Array = []
	for pair: Array in _patio_fronts.values():
		for front: MeshInstance3D in pair:
			if front.visible:
				var along := Vector3(front.scale.x, 0, 0)
				if front.scale.z > front.scale.x:
					along = Vector3(0, 0, front.scale.z)
				result.append([front.position - along * 0.5, front.position + along * 0.5])
	return result


func _update_patio_front(patio: int, along: float) -> void:
	var near: float = DomainPatios.near(layout)
	var reach: float = along - near
	var showing: bool = (travel < max_travel() and layout.is_gate_open(patio)
			and reach > 0.0 and reach < DomainPatios.SIZE)
	var rooms: Array[int] = DomainPatios.rooms_of(patio)
	for index: int in 2:
		var front: MeshInstance3D = _patio_fronts[patio][index]
		front.visible = showing
		if not showing:
			continue
		var axis: Vector3 = layout.GATES[rooms[index]]
		var across: Vector3 = layout.GATES[rooms[1 - index]]
		front.position = (axis * along + across * (near + reach * 0.5)
				+ Vector3.UP * visual_height * 0.5)
		front.scale = Vector3(0.5, visual_height, reach) if absf(axis.x) > 0.5 else Vector3(
				reach, visual_height, 0.5)
