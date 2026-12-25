extends GutTest
## Siluetas de los Runners: presupuesto, anclajes, cajas distintas y enganche en el Runner.

const VEHICLE := preload("res://entities/runner/runner.tscn")
const MIN_TRIANGLES := 600
const MAX_TRIANGLES := 1200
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
	var mesh: Mesh = (model.get_node(RunnerModel.MESH_NODE) as MeshInstance3D).mesh
	var body := mesh.surface_get_material(0) as StandardMaterial3D
	assert_eq(mesh.get_surface_count(), 1, "Un Runner es un solo dibujo, más el contorno")
	var palette: Image = body.albedo_texture.get_image()
	assert_eq(palette.get_pixel(RunnerMeshKit.Part.BODY, 0).to_html(), stats.color.to_html())
	assert_eq(palette.get_pixel(RunnerMeshKit.Part.DARK, 0).to_html(),
			RunnerModel.DARK_COLOR.to_html())
	var glow: Image = body.emission_texture.get_image()
	assert_eq(glow.get_pixel(RunnerMeshKit.Part.GLOW, 0).to_html(), stats.color.to_html())
	assert_eq(glow.get_pixel(RunnerMeshKit.Part.BODY, 0), Color.BLACK, "El casco no brilla")
	var outline := body.next_pass as ShaderMaterial
	assert_not_null(outline, "El contorno es una segunda pasada del material")
	assert_eq(outline.get_shader_parameter(&"outline_color"), stats.color)
	var grey: Node3D = autofree(RunnerModel.build_with_color(&"wikuna", Color.GRAY, true))
	var grey_mesh: Mesh = (grey.get_node(RunnerModel.MESH_NODE) as MeshInstance3D).mesh
	for surface: int in grey_mesh.get_surface_count():
		var material := grey_mesh.surface_get_material(surface) as StandardMaterial3D
		assert_eq(material.albedo_color, Color.GRAY)
		assert_null(material.next_pass)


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
