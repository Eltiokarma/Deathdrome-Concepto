extends GutTest
## Lo que se deja de dibujar por sala: solo lo que tapa un muro, y sin tocar `visible`.

const DOMAIN := preload("res://levels/domain_01/penal_altiplano_sandbox.tscn")
const SEED: int = 7
const EYES: int = 260

var sandbox: Node3D
var greybox: PenalAltiplanoGreybox
var visibility: DomainVisibility


func before_each() -> void:
	sandbox = DOMAIN.instantiate()
	add_child_autofree(sandbox)
	greybox = sandbox.get_node("Greybox")
	visibility = greybox.get_node("Visibility")
	visibility.set_process(false)
	await wait_physics_frames(3)
	visibility.collect()


func test_each_room_draws_its_own_things_and_not_the_others() -> void:
	for gate: int in greybox.GATES:
		visibility.update_from(_room_point(20.0, 40.0, 1.6, gate))
		var own: int = 0
		for node: Node3D in _props():
			var area: int = greybox.area_at(node.global_position)
			var here: bool = area == gate
			own += int(here)
			if here or area == 0 or (area - gate) % 2 == 0 and not DomainPatios.is_patio(area):
				assert_eq(visibility.shown()[node], here, "%s desde la sala %d" % [node.name, gate])
		assert_gt(own, 20)
		for tower: Node3D in get_tree().get_nodes_in_group("fusion_towers"):
			if greybox.area_at(tower.global_position) == gate:
				assert_true(visibility.shown()[tower], "Las torres se ven siempre en su sala")


func test_hub_and_corridor_views() -> void:
	visibility.update_from(Vector3(0, 1.6, -20))
	for node: Node3D in _props():
		assert_eq(visibility.shown()[node], greybox.area_at(node.global_position) == 0)
	visibility.update_from(Vector3(0, 1.6, -greybox.corridor_end + 20.0))
	for node: Node3D in _props():
		assert_eq(visibility.shown()[node], greybox.area_at(node.global_position) in [0, 1],
				"%s: desde la conexión se ven las dos puntas" % node.name)
	for zone: Node3D in greybox.get_node("Art").get_children():
		assert_true(visibility.shown()[zone], "El arte de las salas asoma por las compuertas")


func test_outside_and_from_above_everything_is_drawn() -> void:
	for eye: Vector3 in [Vector3(300, 2, 300), Vector3(0, 400, 0)]:
		visibility.update_from(eye)
		for node: Node3D in visibility.shown():
			assert_true(visibility.shown()[node], "%s desde %s" % [node.name, eye])


func test_the_radar_still_finds_pickups_of_other_rooms() -> void:
	visibility.update_from(_room_point(20.0, 40.0, 1.6, 1))
	for pickup: Pickup in get_tree().get_nodes_in_group("pickups"):
		assert_true(pickup.is_visible_in_tree(), "Solo cambian las capas, no `visible`")


func test_layers_come_back() -> void:
	var pickup: Pickup = greybox.get_node("DesignReserves/S2-M1")
	var mesh: MeshInstance3D = pickup.find_children("*", "MeshInstance3D", true, false)[0]
	visibility.update_from(_room_point(20.0, 40.0, 1.6, 1))
	assert_eq(mesh.layers, 0)
	visibility.update_from(_room_point(20.0, 40.0, 1.6, 2))
	assert_eq(mesh.layers, 1)


## Contra la colisión del nivel, sin techos (así mira el espectador): si no se dibuja, un rayo
## de la cámara a su punto más alto tiene que dar antes en un muro.
func test_nothing_hidden_has_a_clear_line_to_the_camera() -> void:
	for ceiling: Node in get_tree().get_nodes_in_group(&"greybox_ceiling"):
		if ceiling is CSGShape3D:
			ceiling.use_collision = false
		elif ceiling is CollisionObject3D:
			ceiling.collision_layer = 0
	await wait_physics_frames(3)
	var random := RandomNumberGenerator.new()
	random.seed = SEED
	var space: PhysicsDirectSpaceState3D = greybox.get_world_3d().direct_space_state
	var hidden: int = 0
	var leaks: Array[String] = []
	for index: int in EYES:
		var eye: Vector3 = _random_eye(random, index)
		visibility.update_from(eye)
		for prop: Dictionary in visibility._props:
			if prop.shown or prop.room < 0:
				continue
			hidden += 1
			for point: Vector3 in prop.points:
				var ray := PhysicsRayQueryParameters3D.create(eye, point, 1)
				if space.intersect_ray(ray).is_empty():
					leaks.append("%s desde %s" % [prop.node.name, eye])
	assert_gt(hidden, 5000)
	assert_eq(leaks, [] as Array[String])


func test_small_labels_fade_by_distance_and_solids_do_not() -> void:
	for group: String in ["fusion_towers", "zone_buttons", "pickups"]:
		for node: Node in get_tree().get_nodes_in_group(group):
			for visual: Node in node.find_children("*", "GeometryInstance3D", true, false):
				assert_eq(visual.visibility_range_end > 0.0, visual is Label3D, "%s" % node.name)
	var tower: Node = greybox.get_node("DesignReserves/T1")
	assert_eq(tower.find_children("*", "Label3D", true, false).size(), 1, "Sin el rótulo «T1»")


func test_marks_and_portals_are_a_single_draw() -> void:
	for zone: AntigravZone in get_tree().get_nodes_in_group("antigrav_zones"):
		var mark: MeshInstance3D = zone.get_node("Mark")
		assert_eq(mark.mesh.get_surface_count(), 1)
		var idle: Mesh = mark.mesh
		zone.activate(1.0)
		assert_ne(mark.mesh, idle, "Encendida cambia de brillo")
		zone.deactivate()
		assert_same(mark.mesh, idle)
	for portal: LinkPortal in get_tree().get_nodes_in_group("link_portals"):
		assert_eq((portal.get_node("Ring") as MeshInstance3D).mesh.get_surface_count(), 1)


## Los objetos de juego y rótulos, sin el arte.
func _props() -> Array:
	return visibility._props.filter(func(prop: Dictionary) -> bool: return prop.room >= 0).map(
			func(prop: Dictionary) -> Node3D: return prop.node)


func _room_point(u: float, d: float, height: float, gate: int) -> Vector3:
	var flat: Vector2 = greybox.room_point(u, d, gate)
	return Vector3(flat.x, height, flat.y)


## Hub, conexiones y salas por turno; una de cada tres, más alta que los muros.
func _random_eye(random: RandomNumberGenerator, index: int) -> Vector3:
	var height: float = random.randf_range(12.0, 40.0) if index % 3 == 0 else (
			random.randf_range(0.8, 11.5))
	var gate: int = random.randi_range(1, 4)
	match index % 5:
		0:
			var turn: float = random.randf() * TAU
			var radius: float = random.randf() * (greybox.hub_radius - 1.0)
			return Vector3(cos(turn) * radius, height, sin(turn) * radius)
		1:
			var flat: Vector2 = greybox.corridor_point(gate, random.randf_range(-3.9, 3.9),
					random.randf_range(1.0, greybox.corridor_end - greybox.hub_radius))
			return Vector3(flat.x, height, flat.y)
		2:
			return _room_point(random.randf_range(-12.0, 12.0), random.randf_range(0.5, 14.0),
					height, gate)
		3:
			return _room_point(random.randf_range(-63.0, 63.0), random.randf_range(1.0, 127.0),
					height, gate + 4)
	return _room_point(random.randf_range(-107.0, 107.0), random.randf_range(1.0, 215.0),
			height, gate)
