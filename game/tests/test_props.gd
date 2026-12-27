extends GutTest
## Modelos de cajas, torre y portales: silueta propia, presupuesto, una superficie y la misma
## colisión de siempre. El cartel del portal dice lo que le falta a quien mira.

const PICKUP := preload("res://entities/pickups/pickup.tscn")
const ROUND := preload("res://levels/_test/round_sandbox.tscn")
const PICKUP_TRIANGLES := 1000
const TOWER_TRIANGLES := 2000
const PORTAL_TRIANGLES := 4800


func test_every_weapon_and_defense_has_its_own_light_mesh() -> void:
	var seen: Dictionary = {}
	var ids: Array = Pickup.COLORS.keys() + [&"health_orb"]
	for id: StringName in ids:
		var pickup: Pickup = PICKUP.instantiate()
		if id == &"health_orb":
			pickup.kind = id
		else:
			pickup.weapon_id = id
		add_child_autofree(pickup)
		var visuals: Array[Node] = pickup.find_children("*", "GeometryInstance3D", true, false)
		assert_eq(visuals.size(), 1, "%s: un solo dibujo" % id)
		var visual: MeshInstance3D = visuals[0]
		assert_not_null(visual.mesh, "%s tiene modelo" % id)
		assert_false(seen.has(visual.mesh), "%s no repite la malla de otra" % id)
		seen[visual.mesh] = id
		_check_mesh(visual.mesh, PICKUP_TRIANGLES, id)
		var expected: Color = Pickup.COLORS.get(id, Pickup.ORB_COLOR)
		assert_eq(visual.material_override.get_shader_parameter(&"accent"), expected)
		var shape: CollisionShape3D = pickup.find_children("*", "CollisionShape3D", true, false)[0]
		assert_eq((shape.shape as SphereShape3D).radius, Pickup.RADIUS_M)
		# Ni con el vaivén toca el piso.
		assert_gt(visual.get_aabb().position.y + Pickup.FLOAT_Y_M, Pickup.BOB_HEIGHT_M - 0.01)


func test_same_weapon_shares_mesh_and_material() -> void:
	var a: Pickup = add_child_autofree(PICKUP.instantiate())
	var b: Pickup = add_child_autofree(PICKUP.instantiate())
	var first: MeshInstance3D = a.find_children("*", "MeshInstance3D", true, false)[0]
	var second: MeshInstance3D = b.find_children("*", "MeshInstance3D", true, false)[0]
	assert_same(first.mesh, second.mesh)
	assert_same(first.material_override, second.material_override)


func test_tower_changes_shape_and_keeps_its_collision() -> void:
	var tower := FusionTower.new()
	add_child_autofree(tower)
	var model: MeshInstance3D = tower.get_node("Model")
	var charged: Mesh = model.mesh
	assert_true(tower.trigger())
	var spent: Mesh = model.mesh
	assert_ne(spent, charged)
	tower.reset()
	assert_same(model.mesh, charged)
	for mesh: Mesh in [charged, spent]:
		_check_mesh(mesh, TOWER_TRIANGLES, "torre")
		var box: AABB = mesh.get_aabb()
		assert_almost_eq(box.position.y, 0.0, 0.01)
		assert_gt(box.end.y, FusionTower.BODY_HEIGHT_M)
	assert_lt(charged.get_aabb().size.x, 2.0 * FusionTower.BODY_RADIUS_M + 0.01)
	assert_gt(charged.get_aabb().end.y, spent.get_aabb().end.y + 0.5, "El remate se cae")
	var collider: CollisionShape3D = tower.get_node("CollisionShape3D")
	var shape: CylinderShape3D = collider.shape
	assert_almost_eq(shape.radius, 0.8, 0.0001)
	assert_almost_eq(shape.height, 1.6, 0.0001)
	assert_eq(collider.position, Vector3(0, 0.8, 0))


func test_link_ring_keeps_radius_and_color() -> void:
	var portal := LinkPortal.new()
	var other := LinkPortal.new()
	portal.color = Color(1.0, 0.2, 0.6)
	LinkPortal.link(portal, other)
	add_child_autofree(other)
	add_child_autofree(portal)
	var ring: MeshInstance3D = portal.get_node("Ring")
	_check_mesh(ring.mesh, PORTAL_TRIANGLES, "enlace")
	var radius: float = Balance.get_f("link_portals.radius_m")
	assert_almost_eq(ring.mesh.get_aabb().size.x * ring.scale.x * 0.5, radius, 0.12)
	assert_eq(ring.material_override.get_shader_parameter(&"accent"), portal.color)
	assert_true(portal.get_node("Veil").visible)
	assert_eq(portal.find_children("*", "CollisionShape3D", true, false).size(), 0)


func test_round_portal_sign_and_gate_follow_the_viewer() -> void:
	var scene: Node3D = add_child_autofree(ROUND.instantiate())
	var portal: RoundPortal = scene.portal
	var label: Label3D = portal.get_node("Label")
	var gate: MeshInstance3D = portal.get_node("Gate/Model")
	var beam: MeshInstance3D = portal.get_node("Beam")
	scene.round_manager.set_physics_process(false)
	scene.round_manager.tick(7.0)
	portal.set_physics_process(false)
	portal.tick(0.0)
	assert_eq(scene.round_manager.quota, 2)
	assert_eq(label.text, "FALTAN 2 BAJAS")
	assert_true(gate.visible)
	assert_false(beam.visible)
	_kill(scene)
	portal.tick(0.0)
	assert_eq(label.text, "FALTA 1 BAJA")
	_kill(scene)
	portal.tick(0.0)
	assert_eq(label.text, "PORTAL ABIERTO")
	assert_false(gate.visible)
	assert_true(beam.visible)
	var ring: MeshInstance3D = portal.get_node("Ring")
	assert_eq(ring.material_override.get_shader_parameter(&"accent"), scene.runner.stats.color)
	UserSettings.set_value(UserSettingsStore.LANGUAGE, "en")
	assert_eq(portal.label_text(), "PORTAL OPEN")
	UserSettings.reset()
	UserSettings.apply()
	UserSettings.save()
	portal._on_entered(scene.runner)
	portal.tick(0.0)
	assert_false(label.visible, "No estorba en la subida")
	assert_false(beam.visible)


func test_round_portal_budget_and_collision() -> void:
	var scene: Node3D = add_child_autofree(ROUND.instantiate())
	var portal: RoundPortal = scene.portal
	var ring: Mesh = portal.get_node("Ring").mesh
	var gate: Mesh = portal.get_node("Gate/Model").mesh
	var beam: Mesh = portal.get_node("Beam").mesh
	for mesh: Mesh in [ring, gate, beam]:
		_check_mesh(mesh, PORTAL_TRIANGLES, "portal")
	assert_lte(_triangles(ring) + _triangles(gate), PORTAL_TRIANGLES, "Cerrado")
	assert_lte(_triangles(ring) + _triangles(beam), PORTAL_TRIANGLES, "Abierto")
	var solid: CylinderShape3D = portal.get_node("Gate/Shape").shape
	var entry: CylinderShape3D = portal.get_node("Entry/Shape").shape
	assert_almost_eq(solid.radius, 5.0, 0.0001)
	assert_almost_eq(solid.height, 2.0, 0.0001)
	assert_almost_eq(entry.radius, 4.3, 0.0001)
	assert_almost_eq(gate.get_aabb().end.y, solid.height, 0.1, "La reja llena lo que choca")
	assert_almost_eq(gate.get_aabb().size.x * 0.5, solid.radius, 0.1)


## Solo un rótulo sobre el podio: antes «ÁREA 0» del nivel tapaba el del portal.
func test_nothing_else_is_written_over_the_podium() -> void:
	var level: Node3D = add_child_autofree(
			load("res://levels/domain_01/penal_altiplano_sandbox.tscn").instantiate())
	await wait_physics_frames(2)
	var center: Vector3 = level.portal.global_position
	for label: Label3D in level.find_children("*", "Label3D", true, false):
		if label != level.portal.get_node("Label") and label.is_visible_in_tree():
			var offset: Vector3 = label.global_position - center
			assert_gt(Vector2(offset.x, offset.z).length(), 6.0, label.text)


func _kill(scene: Node3D) -> void:
	var hit := DamageInfo.new()
	hit.type = Enums.DamageType.PURGE
	hit.source = scene.runner
	scene.target.health.apply(hit)
	scene.target.reset_at(Vector3(-17, 0.1, 0))


func _check_mesh(mesh: Mesh, limit: int, what: String) -> void:
	assert_eq(mesh.get_surface_count(), 1, "%s: una superficie" % what)
	assert_between(_triangles(mesh), 12, limit, what)


func _triangles(mesh: Mesh) -> int:
	return mesh.get_faces().size() / 3
