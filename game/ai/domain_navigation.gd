class_name DomainNavigation
extends Node3D
## Malla de navegación del dominio, horneada en ejecución y solo a pedido (bake_from).
## La geometría fuente se arma a mano desde las colisiones del subárbol del greybox: cajas y
## cilindros de StaticBody3D y la forma de colisión de cada CSG raíz. Así no se lee nada del
## RenderingServer (Godot avisa con CSG) y no entran losas de compuerta, techos, pickups ni el
## Gate del portal (que no cuelga del greybox).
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
## Capas de navegación: la malla vive en la primera y cada enlace con bocas recibe una
## propia, para poder dejar un solo enlace fuera de la consulta de un solo viajero.
const MESH_LAYER := 1
const ALL_LAYERS := 0xFFFFFFFF
const LAYER_COUNT := 32
## Holgura alrededor del cilindro de una boca al vigilar que nadie la pise sin querer.
const MOUTH_MARGIN_M := 1.0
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
## Capa de navegación de cada enlace (RID → bit); ver set_link_mouths.
var _link_layers: Dictionary = {}
## Memoria de salto (instance_id del viajero → {link: RID, left: segundos}): quien acaba de
## saltar por un enlace no vuelve a contar con él hasta que caduca; ver remember_jump.
var _jumps: Dictionary = {}


func _enter_tree() -> void:
	add_to_group(GROUP)


func _exit_tree() -> void:
	_free_rids()


func _physics_process(delta: float) -> void:
	tick(delta)


## Caduca las memorias de salto.
func tick(delta: float) -> void:
	if _jumps.is_empty() or not is_finite(delta) or delta <= 0.0:
		return
	for id: int in _jumps.keys():
		_jumps[id].left -= delta
		if _jumps[id].left <= 0.0:
			_jumps.erase(id)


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
	NavigationServer3D.map_force_update(_map)
	bake_seconds = (Time.get_ticks_usec() - started) / 1_000_000.0


## Ruta sobre la malla (puntos en mundo); vacía si no hay malla o no hay camino. Si la ruta
## toma un portal de enlace, acaba dentro de su boca de entrada: el salto lo da el portal y,
## al otro lado, quien conduce pide una ruta nueva. Con `traveller`, la ruta no toma el enlace
## por el que ese viajero acaba de saltar (remember_jump).
func path(from: Vector3, to: Vector3, traveller: Object = null) -> PackedVector3Array:
	if not is_ready():
		return PackedVector3Array()
	var points: PackedVector3Array = _query_route(from, to, traveller)
	return _up_to_first_mouth(points) if _reaches(points, to) else PackedVector3Array()


## Metros que cuesta la ruta entre dos puntos; INF si no hay camino. Un enlace de navegación
## (portal entre salas) cuenta lo que cuesta cruzarlo, no la recta entre sus dos extremos:
## quien mida sumando los tramos de `path()` vería un salto de portal como 300 m de viaje.
## Con `traveller` se mide sin el enlace por el que ese viajero acaba de saltar: lo que dejó
## al otro lado le queda tan lejos como por el hub y no lo elige como destino.
func route_length(from: Vector3, to: Vector3, traveller: Object = null) -> float:
	if not is_ready():
		return INF
	var points: PackedVector3Array = _query_route(from, to, traveller)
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
## de la boca, y `path()` añade ese último tramo. El enlace pasa a su propia capa de
## navegación (la primera libre); sin capas libres se queda en la de la malla y no admite
## memoria de salto.
func set_link_mouths(link: RID, start_mouth: Vector3, end_mouth: Vector3) -> void:
	_link_mouths[link] = [start_mouth, end_mouth]
	if _link_layers.has(link):
		return
	var used: int = MESH_LAYER
	for layer: int in _link_layers.values():
		used |= layer
	for bit: int in range(LAYER_COUNT):
		if used & (1 << bit) == 0:
			_link_layers[link] = 1 << bit
			NavigationServer3D.link_set_navigation_layers(link, 1 << bit)
			return


func forget_link(link: RID) -> void:
	_link_mouths.erase(link)
	_link_layers.erase(link)
	for id: int in _jumps.keys():
		if _jumps[id].link == link:
			_jumps.erase(id)


## `traveller` acaba de saltar por `link`: durante `ai.link_memory_s` sus rutas y sus
## longitudes de ruta no cuentan con ese enlace (ni de ida ni de vuelta). Los demás viajeros
## y los demás enlaces no cambian. Un salto nuevo sustituye al anterior.
func remember_jump(traveller: Object, link: RID) -> void:
	if traveller == null or not _link_layers.has(link):
		return
	_jumps[traveller.get_instance_id()] = {
		"link": link, "left": Balance.get_f("ai.link_memory_s"),
	}


## Enlace que `traveller` tiene vedado por haber saltado hace poco; RID vacío si ninguno.
func remembered_link(traveller: Object) -> RID:
	if traveller == null or not is_instance_valid(traveller):
		return RID()
	var memory: Dictionary = _jumps.get(traveller.get_instance_id(), {})
	return memory.link if not memory.is_empty() else RID()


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
func _query_route(from: Vector3, to: Vector3, traveller: Object = null) -> PackedVector3Array:
	var avoided: int = _link_layers.get(remembered_link(traveller), 0)
	_query.navigation_layers = ALL_LAYERS & ~avoided
	_query.map = _map
	_query.start_position = from
	_query.target_position = to
	_query.metadata_flags = (NavigationPathQueryParameters3D.PATH_METADATA_INCLUDE_TYPES
			| NavigationPathQueryParameters3D.PATH_METADATA_INCLUDE_RIDS)
	NavigationServer3D.query_path(_query, _result)
	return _result.path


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
	_link_layers.clear()
	_jumps.clear()
	if _region.is_valid():
		NavigationServer3D.free_rid(_region)
		_region = RID()
	if _map.is_valid():
		NavigationServer3D.free_rid(_map)
		_map = RID()
	polygon_count = 0
