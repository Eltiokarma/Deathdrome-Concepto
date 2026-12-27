class_name DomainNavigation
extends Node3D
## Malla de navegación del dominio, horneada en ejecución y solo a pedido (bake_from).
## La geometría fuente se arma a mano desde las colisiones del subárbol del greybox: cajas y
## cilindros de StaticBody3D y la forma de colisión de cada CSG raíz. Así no se lee nada del
## RenderingServer (Godot avisa con CSG) y no entran losas de compuerta, techos, pickups ni el
## Gate del portal (que no cuelga del greybox).
##
## Puertas de los patios: van tapiadas en la malla y se cruzan por enlaces que solo están
## encendidos con el patio abierto; si no, la ruta más corta podía pasar por uno cerrado.
##
## Compuertas: se hornea una sola región con todas abiertas. Los bots solo deben elegir
## destinos dentro de áreas con `is_gate_open(gate)` verdadero (o el hub); una ruta hacia un
## área cerrada existe en la malla pero acaba contra la losa.

## Celda de 1 m: la cruz del Dominio 1 mide 1152 × 1152 m; con 0.5 m Godot interrumpe el
## horneado por tamaño (crash prevention) y por teselas tardaría más de 1 s. Con 1 m tarda
## unos 0.75 s y ~2500 polígonos.
const CELL_SIZE := 1.0
const CELL_HEIGHT := 0.25
## Moto de 1 × 2.2 m: radio 2 m (múltiplo de la celda) aleja las rutas de los marcos de
## compuerta (con 1 m la moto giraba pegada a la esquina y se enganchaba) y aún deja 4 m útiles
## en compuertas de 8 m.
## El podio no se recorre por la malla (ver _block_podium).
const AGENT_RADIUS := 2.0
const AGENT_HEIGHT := 1.5
const AGENT_MAX_CLIMB := 0.5
## Rampas de 18.4° y rampas de salto de 23°; los bloques bajos de 1.2 m no se escalan.
const AGENT_MAX_SLOPE_DEG := 30.0
## Franja horneada: deja fuera techos de sala (12 m) y topes de pilares.
const MIN_Y := -1.0
const MAX_Y := 8.5
## Grupo de las navegaciones horneadas: quien añade enlaces (portales) las busca por aquí.
const GROUP := &"domain_navigation"
## Alcance con el que un enlace se engancha a la malla. Sus extremos van delante de cada boca
## de portal, al borde del hueco que la malla deja alrededor (ver _block_link_mouths), y el
## horneado redondea ese borde a la celda.
const LINK_REACH_M := 3.0
## Holgura alrededor del cilindro de una boca al vigilar que nadie la pise sin querer.
const MOUTH_MARGIN_M := 1.0
## Enlaces por puerta de patio: repartidos en su ancho, para no pasar todos por el mismo punto.
const DOOR_LINKS := 4
## Del centro del muro a cada extremo del enlace: medio muro, el radio y una celda.
const DOOR_LINK_REACH_M := 3.5
const EXCLUDED_GROUPS: Array[StringName] = [&"greybox_gate", &"greybox_ceiling"]

var bake_seconds: float = 0.0
var polygon_count: int = 0
var _map := RID()
var _region := RID()
var _greybox: PenalAltiplanoGreybox
## Consulta reutilizada por path y route_length: pide de cada punto si es de un enlace y cuál.
var _query := NavigationPathQueryParameters3D.new()
var _result := NavigationPathQueryResult3D.new()
## Bocas de cada enlace (RID → [boca del inicio, boca del final]); ver set_link_mouths.
var _link_mouths: Dictionary = {}
## Por patio, sus enlaces de puerta y si están encendidos.
var _door_links: Dictionary = {}
var _doors_open: Dictionary = {}


func _enter_tree() -> void:
	add_to_group(GROUP)


func _exit_tree() -> void:
	_free_rids()


func is_ready() -> bool:
	return _map.is_valid() and polygon_count > 0


func get_map() -> RID:
	return _map


## Hornea de forma síncrona y deja el mapa propio actualizado para consultar rutas.
func bake_from(greybox: Node3D) -> void:
	var started: int = Time.get_ticks_usec()
	var source := NavigationMeshSourceGeometryData3D.new()
	_greybox = greybox as PenalAltiplanoGreybox
	_collect(greybox, source, global_transform.affine_inverse())
	if _greybox != null:
		_block_podium(source, global_transform.affine_inverse())
		_block_link_mouths(source, global_transform.affine_inverse())
	var mesh := NavigationMesh.new()
	mesh.cell_size = CELL_SIZE
	mesh.cell_height = CELL_HEIGHT
	mesh.agent_radius = AGENT_RADIUS
	mesh.agent_height = AGENT_HEIGHT
	mesh.agent_max_climb = AGENT_MAX_CLIMB
	mesh.agent_max_slope = AGENT_MAX_SLOPE_DEG
	mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	var reach: float = 2000.0
	mesh.filter_baking_aabb = AABB(Vector3(-reach, MIN_Y, -reach),
			Vector3(2.0 * reach, MAX_Y - MIN_Y, 2.0 * reach))
	NavigationServer3D.bake_from_source_geometry_data(mesh, source)
	if _greybox != null and _greybox.is_large():
		_drop_sealed_floors(mesh)
	_free_rids()
	polygon_count = mesh.get_polygon_count()
	_map = NavigationServer3D.map_create()
	# Sin iteraciones asíncronas map_force_update deja el mapa consultable en el acto.
	NavigationServer3D.map_set_use_async_iterations(_map, false)
	NavigationServer3D.map_set_cell_size(_map, CELL_SIZE)
	NavigationServer3D.map_set_cell_height(_map, CELL_HEIGHT)
	NavigationServer3D.map_set_link_connection_radius(_map, LINK_REACH_M)
	_region = NavigationServer3D.region_create()
	NavigationServer3D.region_set_use_async_iterations(_region, false)
	NavigationServer3D.region_set_map(_region, _map)
	NavigationServer3D.region_set_transform(_region, global_transform)
	NavigationServer3D.region_set_navigation_mesh(_region, mesh)
	NavigationServer3D.map_set_active(_map, true)
	if _greybox != null and _greybox.is_large():
		_link_doors()
	NavigationServer3D.map_force_update(_map)
	bake_seconds = (Time.get_ticks_usec() - started) / 1_000_000.0


## Ruta sobre la malla (puntos en mundo); vacía si no hay malla o no hay camino. Si la ruta
## toma un portal de enlace, acaba dentro de su boca de entrada: el salto lo da el portal y,
## al otro lado, quien conduce pide una ruta nueva.
func path(from: Vector3, to: Vector3) -> PackedVector3Array:
	if not is_ready():
		return PackedVector3Array()
	var points: PackedVector3Array = _query_route(from, to)
	return _up_to_first_mouth(points) if _reaches(points, to) else PackedVector3Array()


## Metros que cuesta la ruta entre dos puntos; INF si no hay camino. Un enlace de navegación
## (portal entre salas) cuenta lo que cuesta cruzarlo, no la recta entre sus dos extremos:
## quien mida sumando los tramos de `path()` vería un salto de portal como 300 m de viaje.
func route_length(from: Vector3, to: Vector3) -> float:
	if not is_ready():
		return INF
	var points: PackedVector3Array = _query_route(from, to)
	if not _reaches(points, to):
		return INF
	var types: PackedInt32Array = _result.path_types
	var total: float = 0.0
	for index: int in range(1, points.size()):
		var step: float = points[index - 1].distance_to(points[index])
		# El punto por el que se entra a un enlace lleva su tipo y su RID; el siguiente es
		# ya la otra boca. El coste del enlace es por metro de esa recta.
		if types[index - 1] == NavigationPathQueryResult3D.PATH_SEGMENT_TYPE_LINK:
			step *= NavigationServer3D.link_get_travel_cost(_result.path_rids[index - 1])
		total += step
	return total


func closest_point(point: Vector3) -> Vector3:
	if not is_ready():
		return point
	return NavigationServer3D.map_get_closest_point(_map, point)


## Bocas de un enlace de navegación: el centro de cada portal, que queda dentro del hueco de
## la malla. Para tomar el enlace no basta llegar a su extremo: hay que conducir hasta dentro
## de la boca, y `path()` añade ese último tramo.
func set_link_mouths(link: RID, start_mouth: Vector3, end_mouth: Vector3) -> void:
	_link_mouths[link] = [start_mouth, end_mouth]


func forget_link(link: RID) -> void:
	_link_mouths.erase(link)


## Boca de portal encendido que pisaría quien va de `from` a `from + travel` en línea recta
## (la primera que toca, con MOUTH_MARGIN_M de holgura); Vector3.INF si ninguna. `wanted` es
## la boca a la que sí quiere entrar (el final de su ruta) y no cuenta.
func mouth_ahead(from: Vector3, travel: Vector3, wanted: Vector3 = Vector3.INF) -> Vector3:
	var reach: float = Balance.get_f("link_portals.radius_m") + MOUTH_MARGIN_M
	var start := Vector2(from.x, from.z)
	var end := Vector2(from.x + travel.x, from.z + travel.z)
	var found := Vector3.INF
	var found_at: float = INF
	for link: RID in _link_mouths:
		if not NavigationServer3D.link_get_enabled(link):
			continue
		for mouth: Vector3 in _link_mouths[link]:
			var center := Vector2(mouth.x, mouth.z)
			if wanted != Vector3.INF and center.distance_to(Vector2(wanted.x, wanted.z)) < reach:
				continue
			var nearest: Vector2 = Geometry2D.get_closest_point_to_segment(center, start, end)
			if nearest.distance_to(center) < reach and nearest.distance_to(start) < found_at:
				found = mouth
				found_at = nearest.distance_to(start)
	return found


## Ruta cruda del servidor; deja en `_result` el tipo y el RID de cada punto.
func _query_route(from: Vector3, to: Vector3) -> PackedVector3Array:
	_sync_doors()
	# Un patio cerrado es una isla: pedirle una ruta al servidor da error, no un rodeo.
	if _greybox != null and _greybox.is_large():
		var areas: Array = [from, to].map(func(at: Vector3) -> int: return _greybox.area_at(at))
		if areas[0] != areas[1] and areas.any(func(area: int) -> bool: return (
				DomainPatios.is_patio(area) and not _greybox.is_gate_open(area))):
			return PackedVector3Array()
	_query.map = _map
	_query.start_position = from
	_query.target_position = to
	_query.metadata_flags = (NavigationPathQueryParameters3D.PATH_METADATA_INCLUDE_TYPES
			| NavigationPathQueryParameters3D.PATH_METADATA_INCLUDE_RIDS)
	NavigationServer3D.query_path(_query, _result)
	return _result.path


## Quita el suelo encerrado dentro de bloques y tarimas macizas. Quien roza un muro grueso
## tiene ese suelo tan cerca como el de fuera, y desde ahí no sale ninguna ruta.
func _drop_sealed_floors(mesh: NavigationMesh) -> void:
	var vertices: PackedVector3Array = mesh.get_vertices()
	var by_edge: Dictionary = {}
	for polygon: int in mesh.get_polygon_count():
		for edge: Vector2i in _edges(mesh.get_polygon(polygon)):
			by_edge.get_or_add(edge, []).append(polygon)
	var seeds: Array[Vector2] = [Vector2(0, _greybox.hub_radius - 2.0 * AGENT_RADIUS)]
	for patio: int in DomainPatios.LAYOUTS:
		var room: int = DomainPatios.rooms_of(patio)[0]
		var door: Array = DomainPatios.DOORS[room]
		var side: float = 1.0 if DomainPatios.beside(room, 1.0) == patio else -1.0
		seeds.append(_greybox.room_point(side * (_greybox.room_half + PenalAltiplanoGreybox.WALL
				+ 2.0 * AGENT_RADIUS), (door[0] + door[1]) / 2.0, room))
	var pending: Array[int] = []
	for seed_point: Vector2 in seeds:
		pending.append(_floor_under(mesh, vertices, seed_point))
	var kept: Dictionary = {}
	while not pending.is_empty():
		var polygon: int = pending.pop_back()
		if polygon < 0 or kept.has(polygon):
			continue
		kept[polygon] = mesh.get_polygon(polygon)
		for edge: Vector2i in _edges(kept[polygon]):
			pending.append_array(by_edge[edge])
	mesh.clear_polygons()
	for polygon: PackedInt32Array in kept.values():
		mesh.add_polygon(polygon)


func _edges(polygon: PackedInt32Array) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for index: int in polygon.size():
		var next: int = polygon[(index + 1) % polygon.size()]
		result.append(Vector2i(mini(polygon[index], next), maxi(polygon[index], next)))
	return result


## Polígono a ras de suelo que contiene el punto del plano; -1 si ninguno.
func _floor_under(mesh: NavigationMesh, vertices: PackedVector3Array, point: Vector2) -> int:
	for polygon: int in mesh.get_polygon_count():
		var outline := PackedVector2Array()
		var top: float = -INF
		for index: int in mesh.get_polygon(polygon):
			outline.append(Vector2(vertices[index].x, vertices[index].z))
			top = maxf(top, vertices[index].y)
		if top < 1.0 and Geometry2D.is_point_in_polygon(point, outline):
			return polygon
	return -1


func _link_doors() -> void:
	for patio: int in DomainPatios.LAYOUTS:
		_door_links[patio] = []
		_doors_open[patio] = _greybox.is_gate_open(patio)
		for room: int in DomainPatios.rooms_of(patio):
			var side: float = 1.0 if DomainPatios.beside(room, 1.0) == patio else -1.0
			var door: Array = DomainPatios.DOORS[room]
			var wall: float = _greybox.room_half + PenalAltiplanoGreybox.WALL / 2.0
			for index: int in DOOR_LINKS:
				var d: float = lerpf(door[0] + AGENT_RADIUS, door[1] - AGENT_RADIUS,
						index / float(DOOR_LINKS - 1))
				_door_links[patio].append(_make_door_link(
						_greybox.room_point(side * (wall - DOOR_LINK_REACH_M), d, room),
						_greybox.room_point(side * (wall + DOOR_LINK_REACH_M), d, room),
						_doors_open[patio]))


func _make_door_link(start: Vector2, end: Vector2, enabled: bool) -> RID:
	var link: RID = NavigationServer3D.link_create()
	NavigationServer3D.link_set_map(link, _map)
	NavigationServer3D.link_set_bidirectional(link, true)
	NavigationServer3D.link_set_start_position(link, _greybox.to_global(
			Vector3(start.x, 0, start.y)))
	NavigationServer3D.link_set_end_position(link, _greybox.to_global(Vector3(end.x, 0, end.y)))
	NavigationServer3D.link_set_enabled(link, enabled)
	return link


## Enciende o apaga los enlaces de cada patio si cambió desde la última consulta.
func _sync_doors() -> void:
	var changed: bool = false
	for patio: int in _door_links:
		var open: bool = _greybox.is_gate_open(patio)
		if open == _doors_open[patio]:
			continue
		_doors_open[patio] = open
		changed = true
		for link: RID in _door_links[patio]:
			NavigationServer3D.link_set_enabled(link, open)
	if changed:
		NavigationServer3D.map_force_update(_map)


## Corta la ruta en el primer enlace con bocas y la termina dentro de la boca por la que
## se entra (la más cercana al punto donde la ruta deja la malla).
func _up_to_first_mouth(points: PackedVector3Array) -> PackedVector3Array:
	var types: PackedInt32Array = _result.path_types
	for index: int in range(points.size() - 1):
		if types[index] != NavigationPathQueryResult3D.PATH_SEGMENT_TYPE_LINK:
			continue
		var mouths: Array = _link_mouths.get(_result.path_rids[index], [])
		if mouths.is_empty():
			continue
		var entry: Vector3 = points[index]
		var nearest: Vector3 = mouths[0]
		if entry.distance_squared_to(mouths[1]) < entry.distance_squared_to(nearest):
			nearest = mouths[1]
		var cut: PackedVector3Array = points.slice(0, index + 1)
		cut.append(nearest)
		return cut
	return points


## El servidor devuelve el tramo hasta el punto alcanzable más cercano: si acaba lejos del
## destino, el destino está en otra isla y no hay camino real.
func _reaches(points: PackedVector3Array, to: Vector3) -> bool:
	if points.is_empty():
		return false
	return points[points.size() - 1].distance_to(closest_point(to)) <= AGENT_RADIUS + CELL_SIZE


func _collect(
	node: Node, source: NavigationMeshSourceGeometryData3D, to_local: Transform3D,
) -> void:
	if node.name.begins_with("PatioGate"):
		_add_shape(node.get_node("Collision"), source, to_local)
		return
	for group: StringName in EXCLUDED_GROUPS:
		if node.is_in_group(group):
			return
	if node.name == &"Ground" and _greybox != null and node.get_parent() == _greybox \
			and _greybox.is_large():
		_add_ground(source, to_local * _greybox.global_transform)
		return
	if node is StaticBody3D:
		var body := node as StaticBody3D
		if body.collision_layer & 1:
			for child: Node in body.get_children():
				var holder := child as CollisionShape3D
				if holder != null and not holder.disabled:
					_add_shape(holder, source, to_local)
	elif node is CSGShape3D:
		var csg := node as CSGShape3D
		# Solo la raíz: sus hijos ya forman parte de la forma combinada.
		if csg.is_root_shape():
			if csg.use_collision:
				var shape: ConcavePolygonShape3D = csg.bake_collision_shape()
				if shape != null:
					source.add_faces(shape.get_faces(), to_local * csg.global_transform)
			return
	for child: Node in node.get_children():
		_collect(child, source, to_local)


func _add_shape(
	holder: CollisionShape3D, source: NavigationMeshSourceGeometryData3D, to_local: Transform3D,
) -> void:
	var mesh: Mesh = null
	if holder.shape is BoxShape3D:
		var box := BoxMesh.new()
		box.size = (holder.shape as BoxShape3D).size
		mesh = box
	elif holder.shape is CylinderShape3D:
		var data := holder.shape as CylinderShape3D
		var cylinder := CylinderMesh.new()
		cylinder.top_radius = data.radius
		cylinder.bottom_radius = data.radius
		cylinder.height = data.height
		cylinder.radial_segments = 16
		cylinder.rings = 0
		mesh = cylinder
	elif holder.shape is ConcavePolygonShape3D:
		source.add_faces((holder.shape as ConcavePolygonShape3D).get_faces(),
				to_local * holder.global_transform)
		return
	if mesh != null:
		source.add_faces(mesh.get_faces(), to_local * holder.global_transform)


## El suelo de colisión es una losa cuadrada que abarca la cruz entera: rasterizarla completa
## triplica el horneado y crea islas fuera de los muros. Se sustituye por su cara superior
## recortada al hub y a cada brazo (conexión + sala).
func _add_ground(source: NavigationMeshSourceGeometryData3D, to_local: Transform3D) -> void:
	var margin: float = PenalAltiplanoGreybox.WALL + 1.0
	var hub: float = _greybox.hub_radius + margin
	var rects: Array[Rect2] = [Rect2(-hub, -hub, 2.0 * hub, 2.0 * hub)]
	var half: float = _greybox.room_half + margin
	var far: float = _greybox.area_far_edge() + margin
	for gate: int in PenalAltiplanoGreybox.GATES:
		var axis: Vector3 = PenalAltiplanoGreybox.GATES[gate]
		var side := Vector3(absf(axis.z), 0, absf(axis.x))
		var a: Vector3 = axis * _greybox.hub_radius - side * half
		var b: Vector3 = axis * far + side * half
		rects.append(Rect2(Vector2(minf(a.x, b.x), minf(a.z, b.z)),
				Vector2(absf(b.x - a.x), absf(b.z - a.z))))
	for patio: int in DomainPatios.LAYOUTS:
		var low: Vector2 = _greybox.room_point(-DomainPatios.HALF - margin, -margin, patio)
		var high: Vector2 = _greybox.room_point(DomainPatios.HALF + margin,
				DomainPatios.SIZE + margin, patio)
		rects.append(Rect2(low, high - low).abs())
	var faces := PackedVector3Array()
	for rect: Rect2 in rects:
		var p0 := Vector3(rect.position.x, 0, rect.position.y)
		var p1 := Vector3(rect.end.x, 0, rect.position.y)
		var p2 := Vector3(rect.end.x, 0, rect.end.y)
		var p3 := Vector3(rect.position.x, 0, rect.end.y)
		faces.append_array([p0, p1, p2, p0, p2, p3])
	source.add_faces(faces, to_local)


## El podio y sus rampas quedan fuera de la malla: la compuerta del portal es sólida para quien
## no tiene cuota y cruzar el pie de una rampa de lado atasca la moto. Se sube al portal
## conduciendo en línea recta por una rampa (BotBrain, estado ESCAPAR). Bloques altos (hasta
## más allá de MAX_Y) para que no aparezca una superficie transitable encima.
func _block_podium(source: NavigationMeshSourceGeometryData3D, to_local: Transform3D) -> void:
	var height: float = MAX_Y - MIN_Y + 4.0
	var center := Transform3D(Basis.IDENTITY, Vector3(0, MIN_Y + height / 2.0, 0))
	_add_column(source, to_local, Vector3.ZERO, PenalAltiplanoGreybox.PODIUM_RADIUS)
	var run: float = PenalAltiplanoGreybox.PODIUM_RAMP_FOOT - PenalAltiplanoGreybox.PODIUM_RADIUS
	for gate: int in PenalAltiplanoGreybox.GATES:
		var axis: Vector3 = PenalAltiplanoGreybox.GATES[gate]
		var ramp := BoxMesh.new()
		var side := Vector3(absf(axis.z), 0, absf(axis.x))
		ramp.size = side * PenalAltiplanoGreybox.PODIUM_RAMP_WIDTH + Vector3(absf(axis.x),
				0, absf(axis.z)) * run + Vector3.UP * height
		var middle: Vector3 = axis * (PenalAltiplanoGreybox.PODIUM_RADIUS + run / 2.0)
		middle.y = center.origin.y
		source.add_faces(ramp.get_faces(), to_local * _greybox.global_transform
				* Transform3D(Basis.IDENTITY, middle))


## La boca de cada portal de enlace queda fuera de la malla, como si su cilindro de entrada
## fuera un pilar: las rutas pasan a AGENT_RADIUS de él y solo entra quien va a saltar
## (`path()` lleva hasta dentro). Con la boca transitable, un bot que iba por un arma del otro
## lado del aro lo cruzaba sin querer y tenía que volver: uno de cada tres saltos era eso.
func _block_link_mouths(
	source: NavigationMeshSourceGeometryData3D, to_local: Transform3D,
) -> void:
	if not _greybox.is_large():
		return
	var radius: float = Balance.get_f("link_portals.radius_m")
	for gate: int in PenalAltiplanoGreybox.LINK_PORTALS:
		var mouths: Dictionary = PenalAltiplanoGreybox.LINK_PORTALS[gate]
		for side: String in mouths:
			var flat: Vector2 = _greybox.room_point(mouths[side].x, mouths[side].y, gate)
			_add_column(source, to_local, Vector3(flat.x, 0.0, flat.y), radius)


## Columna sólida para el horneado, de MIN_Y hasta más allá de MAX_Y, con el pie en `base`
## (coordenadas del greybox).
func _add_column(
	source: NavigationMeshSourceGeometryData3D, to_local: Transform3D, base: Vector3,
	radius: float,
) -> void:
	var height: float = MAX_Y - MIN_Y + 4.0
	var column := CylinderMesh.new()
	column.top_radius = radius
	column.bottom_radius = radius
	column.height = height
	column.radial_segments = 16
	column.rings = 0
	var center := Transform3D(Basis.IDENTITY, Vector3(base.x, MIN_Y + height / 2.0, base.z))
	source.add_faces(column.get_faces(), to_local * _greybox.global_transform * center)


func _free_rids() -> void:
	_link_mouths.clear()
	for links: Array in _door_links.values():
		for link: RID in links:
			NavigationServer3D.free_rid(link)
	_door_links.clear()
	if _region.is_valid():
		NavigationServer3D.free_rid(_region)
		_region = RID()
	if _map.is_valid():
		NavigationServer3D.free_rid(_map)
		_map = RID()
	polygon_count = 0
