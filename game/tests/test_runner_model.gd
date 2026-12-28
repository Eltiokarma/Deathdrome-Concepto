extends GutTest
## Siluetas de los Runners: presupuesto, anclajes, cajas distintas y enganche en el Runner.

const VEHICLE := preload("res://entities/runner/runner.tscn")
const MIN_TRIANGLES := 1500
const MAX_TRIANGLES := 16500
const MAX_FAR_TRIANGLES := 2600
## Huella de colisión del Runner (runner.tscn) y lo que puede sobresalir una pieza pequeña.
const HULL_SIZE := Vector3(1.0, 0.7, 2.2)
const OVERHANG := Vector3(0.4, 0.3, 0.3)
const MIN_SIZE_DIFFERENCE_M := 0.1
const GROUND_TOLERANCE_M := 0.03


func test_every_runner_builds_a_model_with_its_id() -> void:
	assert_eq(RunnerModel.ids().size(), 8)
	for id: StringName in Balance.runner_ids():
		assert_has(RunnerModel.ids(), id, "Falta la silueta de %s" % id)
		var model: Node3D = autofree(RunnerModel.build(id))
		assert_not_null(model)
		assert_eq(model.get_meta(&"runner_id"), id)
		assert_true(model.get_node(RunnerModel.MESH_NODE) is MeshInstance3D)


func test_triangle_budget() -> void:
	for id: StringName in RunnerModel.ids():
		var model: Node3D = autofree(RunnerModel.build(id))
		var triangles: int = RunnerModel.triangle_count(model)
		gut.p("%s: %d triángulos, caja %s" % [id, triangles, RunnerModel.bounds(model).size])
		assert_between(triangles, MIN_TRIANGLES, MAX_TRIANGLES, "Presupuesto de %s" % id)


func test_anchor_points_exist_inside_the_model() -> void:
	for id: StringName in RunnerModel.ids():
		var model: Node3D = autofree(RunnerModel.build(id))
		var box: AABB = RunnerModel.bounds(model).grow(0.3)
		for anchor: StringName in RunnerModel.ANCHORS:
			var marker := model.get_node_or_null(NodePath(anchor)) as Marker3D
			assert_not_null(marker, "%s sin anclaje %s" % [id, anchor])
			assert_true(box.has_point(marker.position), "%s.%s fuera del modelo" % [id, anchor])
		var muzzle: Vector3 = (model.get_node("Muzzle") as Marker3D).position
		var rear: Vector3 = (model.get_node("RearEmitter") as Marker3D).position
		assert_lt(muzzle.z, -0.9, "La boca del láser de %s va delante" % id)
		assert_gt(rear.z, 0.8, "El emisor de barrera de %s va detrás" % id)


func test_bounding_boxes_differ_between_runners() -> void:
	var sizes: Dictionary = {}
	for id: StringName in RunnerModel.ids():
		var model: Node3D = autofree(RunnerModel.build(id))
		sizes[id] = RunnerModel.bounds(model).size
	var ids: Array[StringName] = RunnerModel.ids()
	for first: int in ids.size():
		for second: int in range(first + 1, ids.size()):
			var gap: Vector3 = (sizes[ids[first]] as Vector3) - (sizes[ids[second]] as Vector3)
			var widest: float = maxf(absf(gap.x), maxf(absf(gap.y), absf(gap.z)))
			assert_gt(
				widest, MIN_SIZE_DIFFERENCE_M, "%s y %s miden lo mismo" % [ids[first], ids[second]]
			)


func test_models_rest_on_the_ground_and_fit_the_hull() -> void:
	for id: StringName in RunnerModel.ids():
		var box: AABB = RunnerModel.bounds(autofree(RunnerModel.build(id)))
		assert_almost_eq(box.position.y, 0.0, GROUND_TOLERANCE_M, "%s apoya en el suelo" % id)
		assert_almost_eq(box.get_center().x, 0.0, 0.01, "%s es simétrico" % id)
		assert_lt(box.size.x, HULL_SIZE.x + OVERHANG.x, "Ancho de %s" % id)
		assert_lt(box.end.y, HULL_SIZE.y + OVERHANG.y, "Alto de %s" % id)
		assert_lt(box.size.z, HULL_SIZE.z + OVERHANG.z, "Largo de %s" % id)


func test_color_comes_from_stats_and_monochrome_drops_it() -> void:
	var stats: RunnerStats = Balance.runner(&"wikuna")
	var model: Node3D = autofree(RunnerModel.build(&"wikuna"))
	var hull := model.get_node(RunnerModel.MESH_NODE) as MeshInstance3D
	var paint := hull.material_override as ShaderMaterial
	assert_eq(hull.mesh.get_surface_count(), 1, "Un Runner es un solo dibujo")
	assert_eq(paint.get_shader_parameter(&"body_color"), stats.color)
	assert_null(paint.next_pass, "El casco fino se dibuja una sola vez")
	var far := model.get_node(RunnerModel.FAR_NODE) as MeshInstance3D
	var outline := far.material_override.next_pass as ShaderMaterial
	assert_not_null(outline, "De lejos el contorno es una segunda pasada")
	var rim := model.get_node(RunnerModel.RIM_NODE) as MeshInstance3D
	assert_same(rim.material_override, outline, "De cerca lo dibuja el casco simple")
	assert_almost_eq((outline.get_shader_parameter(&"outline_color") as Color).h, stats.color.h,
			0.01, "El contorno guarda el tono del Runner")
	var pose := model.get_node(RunnerModel.POSE_NODE) as RunnerPose
	pose.set_floor(false)
	assert_lt(outline.get_shader_parameter(&"shade") as float, 0.6, "Oscuro sobre piso claro")
	pose.set_floor(true)
	assert_gt(outline.get_shader_parameter(&"shade") as float, 1.2, "Claro sobre piso oscuro")
	pose.set_light(DomainArt.RUNNER_LIGHT[2])
	assert_eq(paint.get_shader_parameter(&"key"), DomainArt.RUNNER_LIGHT[2][0], "De golpe")
	pose.set_light(DomainArt.RUNNER_LIGHT[8], true)
	assert_eq(paint.get_shader_parameter(&"key"), DomainArt.RUNNER_LIGHT[2][0], "Entra de a poco")
	assert_null(outline.get_shader_parameter(&"key"), "El contorno no se tiñe")
	var grey: Node3D = autofree(RunnerModel.build_with_color(&"wikuna", Color.GRAY, true))
	var plain := (grey.get_node(RunnerModel.MESH_NODE) as MeshInstance3D).material_override
	assert_eq((plain as StandardMaterial3D).albedo_color, Color.GRAY)
	assert_null(plain.next_pass)


func test_every_zone_lights_the_runners() -> void:
	for area: int in 9:
		assert_has(DomainArt.RUNNER_LIGHT, area)


func test_every_runner_has_its_own_paint() -> void:
	for id: StringName in RunnerModel.ids():
		var model: Node3D = autofree(RunnerModel.build(id))
		var paint := (model.get_node(RunnerModel.MESH_NODE) as MeshInstance3D).material_override
		for map: String in ["color_map", "surface_map", "normal_map"]:
			var image := (paint as ShaderMaterial).get_shader_parameter(map) as Texture2D
			assert_not_null(image, "%s sin %s" % [id, map])
			assert_string_contains(image.resource_path, String(id))
		assert_eq((paint as ShaderMaterial).get_shader_parameter(&"baked_color"),
				Balance.runner(id).color, "%s: cambió su color y falta hornearlo" % id)


func test_an_unknown_runner_borrows_a_shape() -> void:
	var model: Node3D = autofree(RunnerModel.build_with_color(&"nadie", Color.WHITE))
	assert_eq(model.get_meta(&"runner_id"), &"nadie")
	assert_not_null(model.get_node_or_null(RunnerModel.MESH_NODE))


func test_runner_wears_the_model_of_its_id_and_hides_it_on_death() -> void:
	var runner: Runner = VEHICLE.instantiate()
	runner.runner_id = &"supay"
	add_child_autofree(runner)
	runner.controller = null
	var visual: Node = runner.model.get_node(Runner.VISUAL_NODE)
	assert_eq(runner.model.name, &"Model")
	assert_eq(visual.get_meta(&"runner_id"), &"supay")
	assert_eq(visual.get_meta(&"color"), Balance.runner(&"supay").color)
	runner.setup(&"supay")
	assert_same(runner.model.get_node(Runner.VISUAL_NODE), visual, "Mismo id: no se reconstruye")
	runner.setup(&"kuntur")
	assert_eq(runner.model.get_child_count(), 1, "El modelo anterior se retira")
	assert_eq(runner.model.get_node(Runner.VISUAL_NODE).get_meta(&"runner_id"), &"kuntur")
	assert_true(runner.model.visible)
	var info := DamageInfo.new()
	info.amount = 9999.0
	info.direction = Vector3.RIGHT
	info.weapon_id = &"test"
	runner.health.apply(info)
	assert_true(runner.health.destroyed)
	await wait_physics_frames(2)
	assert_false(runner.model.visible, "Model se oculta al morir, con la silueta dentro")
	assert_false(runner.model.get_node(Runner.VISUAL_NODE).is_visible_in_tree())


## De lejos y en el reflejo se dibuja un casco simple: la misma caja, muchos menos triángulos.
func test_the_far_hull_keeps_the_shape_and_costs_little() -> void:
	for id: StringName in RunnerModel.ids():
		var model: Node3D = autofree(RunnerModel.build(id))
		var near := model.get_node(RunnerModel.MESH_NODE) as MeshInstance3D
		var far := model.get_node(RunnerModel.FAR_NODE) as MeshInstance3D
		@warning_ignore("integer_division")
		assert_lte(far.mesh.get_faces().size() / 3, MAX_FAR_TRIANGLES, "Casco simple de %s" % id)
		var gap: Vector3 = (near.mesh.get_aabb().size - far.mesh.get_aabb().size).abs()
		assert_lt(maxf(gap.x, maxf(gap.y, gap.z)), 0.08, "%s cambia de tamaño al alejarse" % id)
		assert_eq(near.visibility_range_end, far.visibility_range_begin, "Sin hueco ni doble")


func test_the_mirror_draws_only_the_simple_hull() -> void:
	var model: Node3D = autofree(RunnerModel.build(&"amaru"))
	var twin := model.get_node(RunnerModel.MIRROR_NODE) as MeshInstance3D
	assert_false(twin.visible, "Sin reflejo no se dibuja")
	assert_eq(twin.layers & FloorMirror.HIDDEN, 0)
	for hull: String in [
		RunnerModel.MESH_NODE, RunnerModel.FAR_NODE, RunnerModel.RIM_NODE, RunnerModel.SHADE_NODE
	]:
		assert_eq((model.get_node(hull) as MeshInstance3D).layers & ~FloorMirror.HIDDEN, 0)


## El fino pesa siete veces más: si vuelve a hacer sombra o contorno, se pasa el tope del nivel.
func test_only_the_simple_hull_casts_the_shadow() -> void:
	var model: Node3D = autofree(RunnerModel.build(&"supay"))
	var near := model.get_node(RunnerModel.MESH_NODE) as MeshInstance3D
	var shade := model.get_node(RunnerModel.SHADE_NODE) as MeshInstance3D
	assert_eq(near.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	assert_eq(shade.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
	assert_eq(shade.visibility_range_end, near.visibility_range_end)
