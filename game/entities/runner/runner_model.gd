class_name RunnerModel
extends RefCounted
## Viste a cada Runner con su modelo (docs/03_RUNNERS.md §2 y §3): malla, pintura, contorno,
## casco de lejos, reflejo y suspensión. Los modelos salen de `art/runners`.
## Solo es visual: no toca colisiones ni armas. El frente del vehículo mira a -Z.
##
## Uso: `RunnerModel.build(&"puma")` devuelve un Node3D listo para colgar de cualquier nodo
## (el Runner lo cuelga de `Model`; un menú puede colgarlo de su propia vista 3D).

const MESH_NODE := "Hull"
## Versión simple: la que se ve de lejos y la única que se repite en el reflejo del piso.
const FAR_NODE := "HullFar"
const MIRROR_NODE := "HullMirror"
## De cerca, el contorno y la sombra también salen del simple: el fino se dibuja una sola vez.
const RIM_NODE := "HullRim"
## Más cerca que esto el contorno no se nota, y el casco simple asomaría por los redondos.
const RIM_FROM_M := 4.0
const SHADE_NODE := "HullShade"
## A esta distancia los tubos y los cantos ya no se distinguen.
## El casco fino llega hasta aquí; el del reflejo solo se enciende si `FloorMirror` lo pide.
const FAR_FROM_M := 11.0
## Lo que el reflejo no dibuja: el casco fino y el de lejos. Los dos van en esta capa.
const DETAIL_LAYER: int = 8
const MIRROR_LAYER: int = 16
const MIRROR_GROUP := &"runner_mirror_hull"
const POSE_NODE := "Pose"
const MAX_WHEELS: int = 8
const ANCHORS: Array[StringName] = [
	&"Muzzle", &"RearEmitter", &"SecondaryMount", &"PilotEject", &"CameraTarget"
]
const IDS: Array[StringName] = [
	&"puma", &"kuntur", &"chikchi", &"lloqlla", &"illapa", &"wikuna", &"supay", &"amaru"
]
const FALLBACK_ID := &"amaru"
const MODELS := "res://entities/runner/models/"
const RIG := "res://entities/runner/models/runners_rig.json"
const OUTLINE_SHADER := preload("res://entities/runner/runner_outline.gdshader")
const HULL_SHADER := preload("res://entities/runner/runner_hull.gdshader")
const ROUGHNESS := 0.7
const OUTLINE_WIDTH_M := 0.011
## Desde esta distancia el contorno crece: de cerca es un filo y de lejos marca al rival.
const OUTLINE_KEEP_DISTANCE_M := 5.0


## Modelo del Runner `id` con el color de sus stats (autoload Balance).
static func build(id: StringName) -> Node3D:
	var stats: RunnerStats = Balance.runner(id)
	if stats == null:
		return null
	return build_with_color(id, stats.color)


## Modelo sin depender de Balance. `monochrome` lo pinta entero de `color`, sin contorno
## ni emisión: es lo que usa la hoja de contactos para juzgar la silueta sin color.
static func build_with_color(id: StringName, color: Color, monochrome: bool = false) -> Node3D:
	var shape: StringName = id if IDS.has(id) else FALLBACK_ID
	var root := Node3D.new()
	root.name = "RunnerModel"
	root.set_meta(&"runner_id", id)
	root.set_meta(&"color", color)
	var rig: Dictionary = (load(RIG) as JSON).data[String(shape)]
	var source: Node = (load(MODELS + "%s.glb" % shape) as PackedScene).instantiate()
	var near: Mesh = (source.get_node(MESH_NODE) as MeshInstance3D).mesh
	var far: Mesh = (source.get_node(FAR_NODE) as MeshInstance3D).mesh
	source.free()
	var hull := _hull(root, MESH_NODE, near)
	if monochrome:
		var plain := StandardMaterial3D.new()
		plain.roughness = ROUGHNESS
		plain.albedo_color = color
		hull.material_override = plain
	else:
		_dress(root, hull, far, shape, color, rig)
	for anchor: StringName in ANCHORS:
		var marker := Marker3D.new()
		marker.name = anchor
		var eject: Array = rig["anchors"]["PilotEject"]
		var at: Array = rig["anchors"].get(String(anchor), [0.0, eject[1] + 0.25, 0.0])
		marker.position = Vector3(at[0], at[1], at[2])
		root.add_child(marker)
	return root


static func _hull(root: Node3D, node_name: String, mesh: Mesh) -> MeshInstance3D:
	var hull := MeshInstance3D.new()
	hull.name = node_name
	hull.mesh = mesh
	root.add_child(hull)
	return hull


## Pintura, contorno, casco de lejos, reflejo, sombra de contacto y suspensión.
static func _dress(
	root: Node3D, hull: MeshInstance3D, far_mesh: Mesh, id: StringName, color: Color, rig: Dictionary
) -> void:
	var paint := ShaderMaterial.new()
	paint.shader = HULL_SHADER
	paint.set_shader_parameter(&"body_color", color)
	paint.set_shader_parameter(&"baked_color", Color(rig["paint"]))
	for map: String in ["color", "surface", "normal"]:
		paint.set_shader_parameter(map + "_map", load(MODELS + "%s_%s.webp" % [id, map]))
	var outline := ShaderMaterial.new()
	outline.shader = OUTLINE_SHADER
	outline.set_shader_parameter(&"outline_color", color.darkened(0.25))
	outline.set_shader_parameter(&"width", OUTLINE_WIDTH_M)
	outline.set_shader_parameter(&"keep_distance", OUTLINE_KEEP_DISTANCE_M)
	var pose := RunnerPose.new()
	pose.name = POSE_NODE
	var slots := PackedVector3Array()
	for wheel: Dictionary in rig["wheels"]:
		slots.append(Vector3(wheel["at"][0], wheel["at"][1], wheel["at"][2]))
		pose.radii.append(wheel["radius"])
		pose.steers.append(1 if wheel["steer"] else 0)
	pose.centers = slots.duplicate()
	slots.resize(MAX_WHEELS)
	var still := PackedVector3Array()
	still.resize(MAX_WHEELS)
	for material: ShaderMaterial in [paint, outline]:
		material.set_shader_parameter(&"wheel_at", slots)
		material.set_shader_parameter(&"wheel_pose", still)
	var lined: ShaderMaterial = paint.duplicate()
	lined.next_pass = outline
	pose.materials = [paint, outline, lined]
	pose.outline = outline
	hull.material_override = paint
	hull.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var rim := _hull(root, RIM_NODE, far_mesh)
	rim.material_override = outline
	rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var shade := _hull(root, SHADE_NODE, far_mesh)
	shade.material_override = paint
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	for part: MeshInstance3D in [hull, rim, shade]:
		part.layers = DETAIL_LAYER
		part.visibility_range_end = FAR_FROM_M
	rim.visibility_range_begin = RIM_FROM_M
	var far := _hull(root, FAR_NODE, far_mesh)
	far.material_override = lined
	far.layers = DETAIL_LAYER
	far.visibility_range_begin = FAR_FROM_M
	var twin := _hull(root, MIRROR_NODE, far_mesh)
	twin.material_override = paint
	twin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	twin.visible = false
	twin.add_to_group(MIRROR_GROUP)
	twin.layers = MIRROR_LAYER
	root.add_child(ContactShadow.new())
	root.add_child(pose)


static func ids() -> Array[StringName]:
	return IDS.duplicate()


static func triangle_count(model: Node3D) -> int:
	var mesh: Mesh = (model.get_node(MESH_NODE) as MeshInstance3D).mesh
	@warning_ignore("integer_division")
	return mesh.get_faces().size() / 3


## Caja envolvente en el espacio del modelo (x ancho, y alto, z largo).
static func bounds(model: Node3D) -> AABB:
	return (model.get_node(MESH_NODE) as MeshInstance3D).mesh.get_aabb()
