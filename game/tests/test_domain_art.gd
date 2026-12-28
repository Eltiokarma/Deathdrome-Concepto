extends GutTest
## PUR-072: el arte va encima del greybox sin tocar planta, colisión ni compuertas.

const SANDBOX := preload("res://levels/domain_01/penal_altiplano_sandbox.tscn")
const ZONES: Array[String] = ["hub", "corridor", "room1", "room2", "room3", "room4",
		"patio5", "patio6", "patio7", "patio8"]
## Todas las zonas llevan ya el material de alta calidad: curvas, biseles y rejas de verdad.
const MAX_TRIANGLES: int = 25000

var _level: Node
var _greybox: PenalAltiplanoGreybox


func before_all() -> void:
	_level = SANDBOX.instantiate()
	add_child(_level)
	_greybox = _level.get_node("Greybox")


func after_all() -> void:
	_level.free()


func test_the_layout_used_by_blender_matches_the_level() -> void:
	var path: String = ProjectSettings.globalize_path("res://") + "../art/domain_01/layout.json"
	assert_eq(FileAccess.get_file_as_string(path).strip_edges(),
			DomainLayoutExport.to_json().strip_edges(),
			"Corre tools/export_domain_layout.tscn y vuelve a hornear")


func test_every_zone_has_mesh_and_baked_light() -> void:
	for zone: String in ZONES:
		assert_true(ResourceLoader.exists(DomainArt.FOLDER + zone + ".glb"), zone)
		assert_true(ResourceLoader.exists(DomainArt.FOLDER + zone + "_light.png"), zone)
		assert_true(ResourceLoader.exists(DomainArt.FOLDER + zone + "_dir.webp"), zone)
	assert_eq(DomainArt.ATLAS.get_layers(), 64, "Atlas de 8 × 8 losetas")


## El shader deshace la orilla de la tierra: si el parche se mueve en Blender, tiene que enterarse.
func test_the_ragged_earth_matches_the_ground_the_sound_uses() -> void:
	for patio: int in DomainPatios.LAYOUTS:
		var mesh: MeshInstance3D = _greybox.get_node("Art/Patio%d" % patio).find_children(
				"*", "MeshInstance3D", true, false)[0]
		var area: Variant = (mesh.material_override as ShaderMaterial).get_shader_parameter(
				&"patch_area")
		var zone: String = "patio%d" % patio
		assert_eq(area != null, DomainArt.EARTH_PATCHES.has(zone), zone)
		if area == null:
			continue
		var patch: Rect2 = DomainPatios.EARTH[patio][0]
		var half: Vector2 = patch.size / 2.0
		var middle: Vector2 = patch.get_center()
		assert_eq(area, Vector4(middle.x, -middle.y, half.x, half.y), "Misma tierra que suena")


func test_art_is_placed_over_the_greybox() -> void:
	var art: Node = _greybox.get_node_or_null("Art")
	assert_not_null(art)
	assert_eq(art.get_child_count(), 13, "Hub, cuatro corredores, cuatro salas y cuatro patios")
	for mesh: MeshInstance3D in art.find_children("*", "MeshInstance3D", true, false):
		if mesh.layers in [DomainLife.RENDER_LAYER, FloorMirror.NEAR_LAYER]:
			continue  # rayos y agua (`DomainLife`) y copias del reflejo (`FloorMirror`)
		var bounds: AABB = mesh.get_aabb()
		assert_lt(bounds.size.y, 40.0, "%s: hasta el mástil de la sala 4" % mesh.get_path())
		assert_eq(mesh.layers, DomainArt.RENDER_LAYER)
	for patio: int in DomainPatios.LAYOUTS:
		var yard: Node3D = art.get_node("Patio%d" % patio)
		var corner: Vector2 = _greybox.room_point(DomainPatios.HALF, DomainPatios.SIZE, patio)
		assert_almost_eq(yard.transform * Vector3(DomainPatios.HALF, 0, -DomainPatios.SIZE),
				Vector3(corner.x, 0, corner.y), Vector3.ONE * 0.01, "Patio %d" % patio)
	for gate: int in _greybox.GATES:
		var axis: Vector3 = _greybox.GATES[gate]
		var room: Node3D = art.get_child(gate * 2)
		var far: Vector3 = room.transform * Vector3(0, 0, -216)
		assert_almost_eq(far, axis * (_greybox.corridor_end + 216.0), Vector3.ONE * 0.01)


func test_zones_stay_inside_their_triangle_budget() -> void:
	for zone: String in ZONES:
		var root: Node = load(DomainArt.FOLDER + zone + ".glb").instantiate()
		var triangles: int = 0
		for mesh: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
			triangles += mesh.mesh.get_faces().size() / 3
		assert_between(triangles, 100, MAX_TRIANGLES, zone)
		root.free()


func test_old_boxes_are_not_drawn_but_still_collide() -> void:
	var drawn: int = 0
	for prefix: String in DomainArt.HIDDEN_GROUPS:
		for child: Node in _greybox.get_children():
			if child.name.begins_with(prefix) and child is CSGShape3D:
				drawn += child.layers
				assert_true(child.visible, "%s sigue contando para la colisión" % child.name)
	assert_eq(drawn, 0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var space: PhysicsDirectSpaceState3D = _greybox.get_world_3d().direct_space_state
	var axis: Vector3 = _greybox.GATES[1]
	var from: Vector3 = axis * (_greybox.corridor_end + 60.0) + Vector3.UP * 2.0
	var ray := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 5.0, 1)
	var hit: Dictionary = space.intersect_ray(ray)
	assert_false(hit.is_empty())
	if not hit.is_empty():
		assert_almost_eq(hit.position.y, 0.0, 0.01)


func test_ceilings_of_the_art_hide_with_the_aerial_view() -> void:
	var ceilings: Array = get_tree().get_nodes_in_group(&"greybox_ceiling").filter(
			func(node: Node) -> bool: return _greybox.get_node("Art").is_ancestor_of(node))
	assert_gt(ceilings.size(), 5)
	_greybox.set_ceilings_visible(false)
	for node: Node3D in ceilings:
		assert_false(node.visible)
	_greybox.set_ceilings_visible(true)


func test_the_mirror_camera_looks_from_under_the_floor() -> void:
	var eye := Transform3D(Basis.from_euler(Vector3(-0.3, 0.8, 0)), Vector3(4, 3, 9))
	var under: Transform3D = FloorMirror.mirrored(eye)
	assert_almost_eq(under.origin, Vector3(4, -3, 9), Vector3.ONE * 0.001)
	assert_almost_eq(under.basis.z.y, -eye.basis.z.y, 0.001, "Mira hacia arriba")
	assert_almost_eq(under.basis.determinant(), 1.0, 0.001, "Es una rotación, no un espejo")


func test_floor_reflections_can_be_turned_off() -> void:
	var mirror: FloorMirror = null
	for node: Node in _greybox.get_node("Art").get_children(true):
		if node is FloorMirror:
			mirror = node
	assert_not_null(mirror)
	UserSettings._values[UserSettingsStore.REFLECTIONS] = false
	mirror._process(0.0)
	assert_eq(mirror._viewport.render_target_update_mode, SubViewport.UPDATE_DISABLED)
	UserSettings._values[UserSettingsStore.REFLECTIONS] = true


## «Texturas detalladas» elige la hoja: la liviana, a la mitad de lado y con las mismas capas.
func test_the_light_sheets_match_the_detailed_ones() -> void:
	for sheet: String in DomainArt.SHEETS:
		UserSettings._values[UserSettingsStore.DETAILED_TEXTURES] = true
		var full: TextureLayered = load(DomainArt.sheet_path(sheet))
		UserSettings._values[UserSettingsStore.DETAILED_TEXTURES] = false
		var small: TextureLayered = load(DomainArt.sheet_path(sheet))
		UserSettings._values[UserSettingsStore.DETAILED_TEXTURES] = true
		assert_eq(small.get_layers(), full.get_layers())
		assert_eq(small.get_width() * 2, full.get_width())
