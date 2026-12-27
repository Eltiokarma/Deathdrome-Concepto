extends GutTest
## Malla de navegación horneada en ejecución sobre el greybox del Dominio 1 (PUR-050).

const SANDBOX := preload("res://levels/domain_01/penal_altiplano_sandbox.tscn")
const Layout := preload("res://levels/domain_01/penal_altiplano_greybox.gd")
const BAKE_LIMIT_S := 2.0
## Fin de ruta aceptado alrededor del destino: radio del agente y una celda.
const ARRIVE_M := DomainNavigation.AGENT_RADIUS + DomainNavigation.CELL_SIZE + 0.5

var sandbox: Node3D
var greybox: PenalAltiplanoGreybox
var navigation: DomainNavigation


func before_each() -> void:
	sandbox = add_child_autofree(SANDBOX.instantiate())
	greybox = sandbox.get_node("Greybox")
	navigation = DomainNavigation.new()
	sandbox.add_child(navigation)
	await wait_physics_frames(2)


func test_not_baked_until_requested() -> void:
	assert_false(navigation.is_ready(), "El sandbox no hornea por su cuenta")
	assert_true(navigation.path(Vector3.ZERO, Vector3(0, 0, -100)).is_empty())


func test_route_length_is_the_length_of_the_path_and_infinite_without_one() -> void:
	var from := Vector3(0, 0, -100)
	var center: Vector2 = greybox.room_point(30, 40, 2)
	var to := Vector3(center.x, 0, center.y)
	assert_eq(navigation.route_length(from, to), INF, "Sin malla no hay ruta que medir")
	navigation.bake_from(greybox)
	var route: PackedVector3Array = navigation.path(from, to)
	assert_false(route.is_empty())
	var walked: float = 0.0
	for index: int in range(1, route.size()):
		walked += route[index - 1].distance_to(route[index])
	assert_almost_eq(navigation.route_length(from, to), walked, 0.01)
	assert_gt(walked, from.distance_to(to), "De la conexión norte a la sala 2 se rodea por el hub")


func test_bake_is_fast_and_produces_polygons() -> void:
	navigation.bake_from(greybox)
	gut.p("Horneado: %.3f s, %d polígonos" % [navigation.bake_seconds, navigation.polygon_count])
	assert_true(navigation.is_ready())
	assert_lt(navigation.bake_seconds, BAKE_LIMIT_S, "Horneado síncrono en menos de 2 s")
	assert_gt(navigation.polygon_count, 100)


func test_routes_from_spawn_to_every_room_stay_under_ceilings() -> void:
	navigation.bake_from(greybox)
	var spawn: Vector3 = Layout.spawn_transforms()[0].position
	for gate: int in Layout.GATES:
		var center: Vector2 = greybox.room_point(0, 40, gate)
		var target := Vector3(center.x, 0, center.y)
		var route: PackedVector3Array = navigation.path(spawn, target)
		assert_false(route.is_empty(), "Ruta del hub a la sala %d" % gate)
		if route.is_empty():
			continue
		assert_lt(route[route.size() - 1].distance_to(target), ARRIVE_M,
				"La ruta llega a la sala %d" % gate)
		for point: Vector3 in route:
			assert_lt(point.y, DomainNavigation.MAX_Y, "Sala %d: sin pasar por techos" % gate)


func test_every_room_has_a_reachable_pickup() -> void:
	navigation.bake_from(greybox)
	var spawn: Vector3 = Layout.spawn_transforms()[3].position
	var reached: Dictionary = {}
	var missing: Array[String] = []
	for node: Node in get_tree().get_nodes_in_group(&"design_reserve"):
		var pickup := node as Pickup
		if pickup == null or not sandbox.is_ancestor_of(pickup):
			continue
		var gate: int = 1 if not pickup.name.begins_with("S") else String(pickup.name)[1].to_int()
		var target: Vector3 = pickup.global_position
		var route: PackedVector3Array = navigation.path(spawn, target)
		var ok: bool = not route.is_empty() and Vector2(route[-1].x, route[-1].z).distance_to(
				Vector2(target.x, target.z)) < ARRIVE_M and absf(route[-1].y - target.y) < 1.0
		if ok:
			reached[gate] = true
		else:
			missing.append(String(pickup.name))
	if not missing.is_empty():
		gut.p("Reservas sin ruta: %s" % ", ".join(missing))
	for gate: int in Layout.GATES:
		assert_true(reached.has(gate), "Sala %d: al menos un pickup alcanzable" % gate)


## Entre dos salas vecinas se va por el patio si está abierto, y nunca por uno cerrado.
func test_routes_cross_a_patio_only_while_it_is_open() -> void:
	navigation.bake_from(greybox)
	for patio: int in DomainPatios.LAYOUTS:
		var rooms: Array[int] = DomainPatios.rooms_of(patio)
		var a: Vector2 = greybox.room_point(90, 28, rooms[0])
		var b: Vector2 = greybox.room_point(-90, 28, rooms[1])
		var from := Vector3(a.x, 0, a.y)
		var to := Vector3(b.x, 0, b.y)
		var short: float = navigation.route_length(from, to)
		assert_between(short, 100.0, 320.0, "Patio %d" % patio)
		assert_true(_crosses(navigation.path(from, to), patio))
		greybox.set_gate_open(rooms[1], false)
		assert_gt(navigation.route_length(from, to), short + 100.0, "Patio %d cerrado" % patio)
		assert_false(_crosses(navigation.path(from, to), patio))
		var inside: Vector2 = greybox.room_point(-20, 88, patio)
		assert_eq(navigation.route_length(from, Vector3(inside.x, 0, inside.y)), INF,
				"Un patio cerrado no es destino")
		greybox.set_gate_open(rooms[1], true)
		assert_almost_eq(navigation.route_length(from, to), short, 1.0, "Y vuelve a abrirse")


func _crosses(path: PackedVector3Array, patio: int) -> bool:
	return Array(path).any(func(point: Vector3) -> bool: return greybox.area_at(point) == patio)


func test_closed_gate_slab_is_not_baked_in() -> void:
	# Una sola región con todas las compuertas abiertas: cerrar una no cambia la malla, la
	# elección de destino (solo áreas abiertas) es responsabilidad del bot.
	greybox.set_gate_open(3, false)
	navigation.bake_from(greybox)
	var axis: Vector3 = Layout.GATES[3]
	var beyond: Vector3 = axis * (greybox.hub_radius + 10.0)
	assert_false(navigation.path(Vector3.ZERO + axis * 20.0, beyond).is_empty())


func test_rebake_replaces_previous_map() -> void:
	navigation.bake_from(greybox)
	var first: RID = navigation.get_map()
	navigation.bake_from(greybox)
	assert_ne(navigation.get_map(), first)
	assert_true(navigation.is_ready())


func test_floor_sealed_inside_solid_blocks_is_not_navigable() -> void:
	navigation.bake_from(greybox)
	for gate: int in greybox.GATES:
		greybox.set_gate_open(gate, true)
	# Dentro de la plataforma de la sala 1 y de la terraza alta del patio 8.
	var platform: Vector2 = greybox.room_point(0, 114, 1)
	for inside: Vector3 in [Vector3(platform.x, 0.5, platform.y), Vector3(-224.5, 0.5, -197.5)]:
		assert_gt(navigation.closest_point(inside).distance_to(inside), 2.0)
		assert_lt(navigation.route_length(inside, Vector3(0, 0, -100)), INF,
				"Pegado a un bloque macizo sigue habiendo ruta de salida")
