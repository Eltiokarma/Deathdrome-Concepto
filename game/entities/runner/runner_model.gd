class_name RunnerModel
extends RefCounted
## Construye por código la silueta de cada Runner (docs/03_RUNNERS.md §2 y §3).
## Solo es visual: no toca colisiones ni armas. El frente del vehículo mira a -Z.
##
## Uso: `RunnerModel.build(&"puma")` devuelve un Node3D listo para colgar de cualquier nodo
## (el Runner lo cuelga de `Model`; un menú puede colgarlo de su propia vista 3D).

const P := RunnerMeshKit.Part
const MESH_NODE := "Hull"
## Versión simple: la que se ve de lejos y la única que se repite en el reflejo del piso.
const FAR_NODE := "HullFar"
const MIRROR_NODE := "HullMirror"
## A esta distancia los tacos y los cantos ya no se distinguen.
const FAR_FROM_M := 16.0
## Lo que el reflejo no dibuja: el casco fino y el de lejos. Los dos van en esta capa.
const DETAIL_LAYER: int = 8
const MIRROR_LAYER: int = 16
const MIRROR_GROUP := &"runner_mirror_hull"
const ANCHORS: Array[StringName] = [
	&"Muzzle", &"RearEmitter", &"SecondaryMount", &"PilotEject", &"CameraTarget"
]
const IDS: Array[StringName] = [
	&"puma", &"kuntur", &"chikchi", &"lloqlla", &"illapa", &"wikuna", &"supay", &"amaru"
]
const FALLBACK_ID := &"amaru"
const DARK_COLOR := Color(0.07, 0.08, 0.1)
const HULL_SHADER := preload("res://entities/runner/runner_hull.gdshader")
const ROUGHNESS := 0.7
const OUTLINE_WIDTH_M := 0.007
## Desde esta distancia el contorno crece: de cerca es un filo y de lejos marca al rival.
const OUTLINE_KEEP_DISTANCE_M := 5.0
const OUTLINE_SHADER := """shader_type spatial;
render_mode unshaded, cull_front;
uniform vec4 outline_color : source_color = vec4(1.0);
uniform float width = 0.02;
uniform float keep_distance = 9.0;
void vertex() {
	vec3 smooth_normal = COLOR.rgb * 2.0 - 1.0;
	float distance_m = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	VERTEX += smooth_normal * COLOR.a * width * max(1.0, distance_m / keep_distance);
}
void fragment() {
	ALBEDO = outline_color.rgb;
}
"""

static var _outline_shader: Shader


## Modelo del Runner `id` con el color de sus stats (autoload Balance).
static func build(id: StringName) -> Node3D:
	var stats: RunnerStats = Balance.runner(id)
	if stats == null:
		return null
	return build_with_color(id, stats.color)


## Modelo sin depender de Balance. `monochrome` lo pinta entero de `color`, sin contorno
## ni emisión: es lo que usa la hoja de contactos para juzgar la silueta sin color.
static func build_with_color(id: StringName, color: Color, monochrome: bool = false) -> Node3D:
	var kit := RunnerMeshKit.new()
	_shape(kit, id if IDS.has(id) else FALLBACK_ID)
	var root := Node3D.new()
	root.name = "RunnerModel"
	root.set_meta(&"runner_id", id)
	root.set_meta(&"color", color)
	var hull := MeshInstance3D.new()
	hull.name = MESH_NODE
	hull.mesh = kit.bake(_material(color, monochrome))
	root.add_child(hull)
	if not monochrome:
		_add_coarse(root, hull, id)
		root.add_child(ContactShadow.new())
	for anchor: StringName in ANCHORS:
		var marker := Marker3D.new()
		marker.name = anchor
		marker.position = kit.anchors[anchor]
		root.add_child(marker)
	return root


## El casco fino hasta `FAR_FROM_M`; de ahí en adelante el simple. El del reflejo solo se
## enciende mientras `FloorMirror` lo pide.
static func _add_coarse(root: Node3D, hull: MeshInstance3D, id: StringName) -> void:
	var kit := RunnerMeshKit.new()
	kit.coarse = true
	_shape(kit, id if IDS.has(id) else FALLBACK_ID)
	var full: ShaderMaterial = hull.mesh.surface_get_material(0)
	hull.layers = DETAIL_LAYER
	hull.visibility_range_end = FAR_FROM_M
	var far := MeshInstance3D.new()
	far.name = FAR_NODE
	far.mesh = kit.bake(full)
	far.layers = DETAIL_LAYER
	far.visibility_range_begin = FAR_FROM_M
	root.add_child(far)
	var twin := MeshInstance3D.new()
	twin.name = MIRROR_NODE
	twin.mesh = far.mesh
	twin.material_override = full.duplicate()
	twin.material_override.next_pass = null
	twin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	twin.visible = false
	twin.add_to_group(MIRROR_GROUP)
	twin.layers = MIRROR_LAYER
	root.add_child(twin)


static func ids() -> Array[StringName]:
	return IDS.duplicate()


static func triangle_count(model: Node3D) -> int:
	var mesh: Mesh = (model.get_node(MESH_NODE) as MeshInstance3D).mesh
	@warning_ignore("integer_division")
	return mesh.get_faces().size() / 3


## Caja envolvente en el espacio del modelo (x ancho, y alto, z largo).
static func bounds(model: Node3D) -> AABB:
	return (model.get_node(MESH_NODE) as MeshInstance3D).mesh.get_aabb()


static func _shape(kit: RunnerMeshKit, id: StringName) -> void:
	match id:
		&"puma":
			_puma(kit)
		&"kuntur":
			_kuntur(kit)
		&"chikchi":
			_chikchi(kit)
		&"lloqlla":
			_lloqlla(kit)
		&"illapa":
			_illapa(kit)
		&"wikuna":
			_wikuna(kit)
		&"supay":
			_supay(kit)
		_:
			_amaru(kit)


## Un material para todo el casco: el sombreador distingue las piezas por la coordenada U
## (una por `Part`). El monocromo es un color liso.
static func _material(color: Color, monochrome: bool) -> Material:
	if monochrome:
		var plain := StandardMaterial3D.new()
		plain.roughness = ROUGHNESS
		plain.albedo_color = color
		return plain
	var material := ShaderMaterial.new()
	material.shader = HULL_SHADER
	material.set_shader_parameter(&"body_color", color)
	material.set_shader_parameter(&"dark_color", DARK_COLOR)
	material.next_pass = _outline_material(color)
	return material


static func _outline_material(color: Color) -> ShaderMaterial:
	if _outline_shader == null:
		_outline_shader = Shader.new()
		_outline_shader.code = OUTLINE_SHADER
	var material := ShaderMaterial.new()
	material.shader = _outline_shader
	material.set_shader_parameter(&"outline_color", color.darkened(0.25))
	material.set_shader_parameter(&"width", OUTLINE_WIDTH_M)
	material.set_shader_parameter(&"keep_distance", OUTLINE_KEEP_DISTANCE_M)
	return material


static func _profile(points: Array) -> PackedVector2Array:
	var result := PackedVector2Array()
	for index: int in range(0, points.size(), 2):
		result.append(Vector2(points[index], points[index + 1]))
	return result


static func _set_anchors(
	kit: RunnerMeshKit, muzzle: Vector3, rear: Vector3, mount: Vector3, pilot: Vector3
) -> void:
	kit.anchors = {
		&"Muzzle": muzzle,
		&"RearEmitter": rear,
		&"SecondaryMount": mount,
		&"PilotEject": pilot,
		&"CameraTarget": Vector3(0, pilot.y + 0.25, 0),
	}


## Repite `piece` a la derecha y espejada a la izquierda.
static func _mirrored(kit: RunnerMeshKit, piece: Callable) -> void:
	piece.call()
	kit.xf = Transform3D(Basis.from_scale(Vector3(-1, 1, 1)), Vector3.ZERO)
	piece.call()
	kit.xf = Transform3D.IDENTITY


## Puma: baja y alargada, morro en cuña.
static func _puma(kit: RunnerMeshKit) -> void:
	var body: PackedVector2Array = _profile(
		[-1.15, 0.14, -1.15, 0.2, -0.3, 0.4, 0.25, 0.5, 0.85, 0.48, 1.12, 0.34, 1.12, 0.14]
	)
	kit.extrude(P.BODY, body, PackedFloat32Array([0.24, 0.24, 0.38, 0.4, 0.4, 0.36, 0.36]))
	var canopy: PackedVector2Array = _profile([-0.22, 0.4, 0.2, 0.56, 0.58, 0.55, 0.74, 0.47])
	kit.slab(P.DARK, canopy, 0.25)
	kit.box(P.GLOW, Vector3(0, 0.18, -1.15), Vector3(0.42, 0.05, 0.04))
	kit.box(P.GLOW, Vector3(0, 0.4, 1.12), Vector3(0.6, 0.05, 0.04))
	_mirrored(
		kit,
		func() -> void:
			kit.box(P.SHADE, Vector3(0.42, 0.33, 0.7), Vector3(0.14, 0.3, 0.62))
			kit.box(P.SHADE, Vector3(0.4, 0.25, -0.62), Vector3(0.12, 0.2, 0.5))
			kit.box(P.SHADE, Vector3(0.3, 0.52, 0.98), Vector3(0.06, 0.1, 0.2), Vector3(-20, 0, 0))
			kit.box(P.DARK, Vector3(0.2, 0.18, 1.1), Vector3(0.03, 0.12, 0.16))
			kit.tube(P.DARK, Vector3(0.14, 0.3, 0.95), Vector3(0.14, 0.3, 1.16), 0.045, 0.055, 8)
			kit.wheel(Vector3(0.43, 0.2, -0.62), 0.2, 0.14, 18)
			kit.wheel(Vector3(0.44, 0.24, 0.7), 0.24, 0.16, 18)
	)
	_set_anchors(
		kit, Vector3(0, 0.2, -1.17), Vector3(0, 0.3, 1.14), Vector3(0, 0.56, 0.4),
		Vector3(0, 0.56, 0.2)
	)


## Kuntur: alas laterales, perfil plano.
static func _kuntur(kit: RunnerMeshKit) -> void:
	var body: PackedVector2Array = _profile(
		[-1.05, 0.18, -1.05, 0.24, -0.5, 0.36, 0.6, 0.38, 1.0, 0.32, 1.0, 0.18]
	)
	kit.extrude(P.BODY, body, PackedFloat32Array([0.08, 0.08, 0.22, 0.24, 0.18, 0.18]))
	var canopy: PackedVector2Array = _profile([-0.42, 0.35, -0.1, 0.42, 0.3, 0.42, 0.52, 0.37])
	kit.slab(P.DARK, canopy, 0.14)
	kit.wheel(Vector3(0, 0.17, -0.72), 0.17, 0.12, 16)
	kit.tube(P.DARK, Vector3(0, 0.21, -1.0), Vector3(0, 0.21, -1.2), 0.02, 0.0, 6)
	var canard: PackedVector2Array = _profile([0.08, -0.95, 0.3, -0.72, 0.3, -0.62, 0.1, -0.7])
	var wing: PackedVector2Array = _profile([0.18, -0.55, 0.64, 0.4, 0.64, 0.85, 0.18, 0.72])
	_mirrored(
		kit,
		func() -> void:
			kit.plate(P.BODY, wing, 0.3, 0.06)
			kit.box(P.SHADE, Vector3(0.64, 0.35, 0.64), Vector3(0.04, 0.18, 0.46))
			kit.box(P.GLOW, Vector3(0.67, 0.3, 0.64), Vector3(0.03, 0.05, 0.4))
			kit.plate(P.SHADE, canard, 0.26, 0.03)
			kit.box(P.SHADE, Vector3(0.4, 0.335, 0.2), Vector3(0.46, 0.012, 0.05), Vector3(0, -30, 0))
			kit.box(P.SHADE, Vector3(0.14, 0.44, 0.86), Vector3(0.03, 0.12, 0.26), Vector3(-25, 0, 0))
			kit.tube(P.SHADE, Vector3(0.42, 0.22, 0.1), Vector3(0.42, 0.22, 0.9), 0.07, 0.1, 10)
			kit.tube(P.GLOW, Vector3(0.42, 0.22, 0.9), Vector3(0.42, 0.22, 0.93), 0.07, 0.07, 10)
			kit.wheel(Vector3(0.42, 0.15, 0.5), 0.15, 0.1, 16)
	)
	_set_anchors(
		kit, Vector3(0, 0.22, -1.07), Vector3(0, 0.26, 1.02), Vector3(0, 0.42, 0.1),
		Vector3(0, 0.42, 0.0)
	)


## Chikchi: bloque angular sobre orugas, con torreta alta.
static func _chikchi(kit: RunnerMeshKit) -> void:
	var body: PackedVector2Array = _profile(
		[-0.95, 0.3, -0.72, 0.5, 0.7, 0.5, 0.95, 0.38, 0.95, 0.2, -0.85, 0.2]
	)
	kit.slab(P.BODY, body, 0.34)
	var turret: PackedVector2Array = _profile([-0.22, 0.5, -0.1, 0.78, 0.42, 0.78, 0.55, 0.5])
	kit.slab(P.SHADE, turret, 0.26)
	kit.box(P.BODY, Vector3(0, 0.83, 0.2), Vector3(0.3, 0.1, 0.3))
	kit.box(P.GLOW, Vector3(0, 0.7, -0.15), Vector3(0.3, 0.05, 0.04), Vector3(-23, 0, 0))
	kit.tube(P.DARK, Vector3(0, 0.64, -0.15), Vector3(0, 0.64, -0.98), 0.06, 0.06, 10)
	kit.tube(P.GLOW, Vector3(0, 0.64, -0.98), Vector3(0, 0.64, -1.03), 0.08, 0.08, 10)
	kit.box(P.GLOW, Vector3(0, 0.36, 0.95), Vector3(0.5, 0.05, 0.04))
	kit.tube(P.DARK, Vector3(0.15, 0.78, 0.4), Vector3(0.15, 0.96, 0.4), 0.012, 0.012, 4)
	var track: PackedVector2Array = _profile(
		[-0.95, 0.2, -0.8, 0.0, 0.8, 0.0, 0.95, 0.2, 0.8, 0.36, -0.8, 0.36]
	)
	_mirrored(
		kit,
		func() -> void:
			kit.slab(P.DARK, track, 0.09, Vector3(0.42, 0, 0))
			for z: float in [-0.66, -0.22, 0.22, 0.66]:
				kit.tube(P.BODY, Vector3(0.5, 0.17, z), Vector3(0.53, 0.17, z), 0.12, 0.12, 10)
			kit.box(P.SHADE, Vector3(0.42, 0.39, 0.0), Vector3(0.2, 0.05, 1.7))
			kit.tube(P.SHADE, Vector3(0.08, 0.5, 0.82), Vector3(0.3, 0.5, 0.82), 0.09, 0.09, 8)
	)
	_set_anchors(
		kit, Vector3(0, 0.64, -1.04), Vector3(0, 0.3, 0.97), Vector3(0, 0.88, 0.2),
		Vector3(0, 0.78, 0.2)
	)


## Lloqlla: ancha y pesada, con placas frontales.
static func _lloqlla(kit: RunnerMeshKit) -> void:
	var body: PackedVector2Array = _profile(
		[-0.8, 0.2, -0.8, 0.52, -0.2, 0.56, -0.08, 0.7, 0.72, 0.7, 0.9, 0.5, 0.9, 0.2]
	)
	kit.slab(P.BODY, body, 0.42)
	var blade: PackedVector2Array = _profile([-1.05, 0.06, -0.84, 0.06, -0.78, 0.64, -0.9, 0.64])
	kit.slab(P.SHADE, blade, 0.58)
	kit.box(P.BODY, Vector3(0, 0.2, -1.04), Vector3(1.0, 0.12, 0.05), Vector3(-12, 0, 0))
	kit.box(P.BODY, Vector3(0, 0.44, -0.97), Vector3(1.0, 0.12, 0.05), Vector3(-12, 0, 0))
	kit.box(P.DARK, Vector3(0, 0.24, 0.93), Vector3(0.9, 0.1, 0.08))
	kit.box(P.SHADE, Vector3(0, 0.72, 0.3), Vector3(0.6, 0.04, 0.5))
	kit.box(P.GLOW, Vector3(0, 0.63, -0.15), Vector3(0.62, 0.06, 0.05), Vector3(-40, 0, 0))
	kit.box(P.GLOW, Vector3(0, 0.44, 0.9), Vector3(0.56, 0.06, 0.04))
	_mirrored(
		kit,
		func() -> void:
			kit.box(P.SHADE, Vector3(0.46, 0.5, 0.05), Vector3(0.08, 0.26, 1.2))
			kit.tube(P.DARK, Vector3(0.28, 0.68, 0.62), Vector3(0.28, 0.84, 0.62), 0.05, 0.05, 8)
			kit.box(P.GLOW, Vector3(0.3, 0.5, -0.81), Vector3(0.12, 0.06, 0.04))
			kit.wheel(Vector3(0.47, 0.3, -0.42), 0.3, 0.22, 18)
			kit.wheel(Vector3(0.47, 0.3, 0.52), 0.3, 0.22, 18)
	)
	_set_anchors(
		kit, Vector3(0, 0.45, -1.05), Vector3(0, 0.32, 0.92), Vector3(0, 0.7, 0.3),
		Vector3(0, 0.7, 0.2)
	)


## Illapa: delgada, con una aleta vertical en zigzag.
static func _illapa(kit: RunnerMeshKit) -> void:
	var body: PackedVector2Array = _profile(
		[-1.1, 0.2, -1.1, 0.27, -0.3, 0.44, 0.5, 0.44, 0.95, 0.34, 0.95, 0.18, -0.3, 0.16]
	)
	kit.extrude(P.BODY, body, PackedFloat32Array([0.05, 0.05, 0.19, 0.19, 0.12, 0.12, 0.17]))
	var fin: PackedVector2Array = _profile(
		[0.0, 0.44, 0.5, 0.95, 0.74, 0.95, 0.56, 0.7, 0.86, 0.7, 0.92, 0.44]
	)
	kit.slab(P.BODY, fin, 0.03)
	kit.box(P.GLOW, Vector3(0, 0.95, 0.62), Vector3(0.09, 0.04, 0.26))
	kit.box(P.GLOW, Vector3(0, 0.3, 0.96), Vector3(0.2, 0.08, 0.03))
	var canopy: PackedVector2Array = _profile([-0.5, 0.4, -0.25, 0.5, 0.05, 0.5, 0.15, 0.43])
	kit.slab(P.DARK, canopy, 0.12)
	kit.wheel(Vector3(0, 0.22, -0.62), 0.22, 0.14, 22)
	kit.wheel(Vector3(0, 0.24, 0.66), 0.24, 0.16, 22)
	kit.tube(P.DARK, Vector3(0, 0.24, -1.08), Vector3(0, 0.24, -1.2), 0.03, 0.0, 6)
	var strake: PackedVector2Array = _profile([0.2, 0.3, 0.75, 0.3, 0.92, 0.52, 0.8, 0.52])
	_mirrored(
		kit,
		func() -> void:
			kit.box(P.SHADE, Vector3(0.21, 0.3, 0.3), Vector3(0.08, 0.14, 0.7))
			kit.slab(P.BODY, strake, 0.015, Vector3(0.24, 0, 0))
			kit.box(P.GLOW, Vector3(0.255, 0.32, 0.3), Vector3(0.012, 0.03, 0.6))
			kit.tube(P.DARK, Vector3(0.1, 0.26, 0.9), Vector3(0.1, 0.26, 1.0), 0.05, 0.06, 8)
			kit.tube(P.DARK, Vector3(0.21, 0.3, -0.05), Vector3(0.21, 0.3, -0.95), 0.035, 0.035, 10)
			kit.tube(P.GLOW, Vector3(0.21, 0.3, -0.95), Vector3(0.21, 0.3, -0.99), 0.05, 0.05, 10)
	)
	_set_anchors(
		kit, Vector3(0, 0.25, -1.12), Vector3(0, 0.26, 0.98), Vector3(0, 0.5, -0.1),
		Vector3(0, 0.5, -0.2)
	)


## Wik'uña: fina, con las cuatro ruedas expuestas al final de sus brazos.
static func _wikuna(kit: RunnerMeshKit) -> void:
	var body: PackedVector2Array = _profile(
		[-1.0, 0.24, -1.0, 0.3, -0.2, 0.42, 0.1, 0.5, 0.6, 0.5, 0.85, 0.4, 0.85, 0.22]
	)
	kit.extrude(P.BODY, body, PackedFloat32Array([0.06, 0.06, 0.17, 0.19, 0.19, 0.14, 0.14]))
	kit.box(P.SHADE, Vector3(0, 0.15, -0.96), Vector3(0.72, 0.03, 0.18))
	kit.box(P.GLOW, Vector3(0, 0.27, -1.0), Vector3(0.12, 0.06, 0.03))
	kit.box(P.GLOW, Vector3(0, 0.36, 0.85), Vector3(0.28, 0.06, 0.03))
	kit.box(P.DARK, Vector3(0, 0.46, -0.05), Vector3(0.26, 0.08, 0.34), Vector3(-14, 0, 0))
	kit.box(P.DARK, Vector3(0, 0.63, 0.3), Vector3(0.34, 0.04, 0.05))
	_mirrored(
		kit,
		func() -> void:
			kit.box(P.DARK, Vector3(0.15, 0.56, 0.3), Vector3(0.04, 0.16, 0.05))
			for z: float in [-0.6, 0.58]:
				kit.wheel(Vector3(0.48, 0.27, z), 0.27, 0.16, 14)
				kit.tube(P.DARK, Vector3(0.0, 0.27, z), Vector3(0.4, 0.27, z), 0.03, 0.03, 6)
				kit.tube(P.SHADE, Vector3(0.1, 0.4, z), Vector3(0.4, 0.3, z), 0.025, 0.025, 6)
	)
	_set_anchors(
		kit, Vector3(0, 0.27, -1.02), Vector3(0, 0.3, 0.87), Vector3(0, 0.5, 0.5),
		Vector3(0, 0.5, 0.1)
	)


## Supay: morro largo y dos cuernos frontales.
static func _supay(kit: RunnerMeshKit) -> void:
	var body: PackedVector2Array = _profile(
		[-1.2, 0.2, -1.2, 0.3, -0.1, 0.42, 0.1, 0.62, 0.75, 0.62, 1.0, 0.45, 1.0, 0.2]
	)
	kit.extrude(P.BODY, body, PackedFloat32Array([0.13, 0.13, 0.28, 0.32, 0.34, 0.34, 0.34]))
	var glass: PackedVector2Array = _profile([-0.08, 0.45, 0.12, 0.64, 0.4, 0.64, 0.4, 0.45])
	kit.slab(P.DARK, glass, 0.27)
	kit.tube(P.SHADE, Vector3(0, 0.6, 0.7), Vector3(0, 0.72, 1.12), 0.08, 0.0, 6)
	kit.box(P.GLOW, Vector3(0, 0.4, 1.0), Vector3(0.5, 0.06, 0.04))
	_mirrored(
		kit,
		func() -> void:
			kit.tube(P.BODY, Vector3(0.24, 0.4, -0.3), Vector3(0.42, 0.56, -0.7), 0.09, 0.07, 8)
			kit.tube(P.BODY, Vector3(0.42, 0.56, -0.7), Vector3(0.36, 0.76, -1.1), 0.07, 0.0, 8)
			kit.tube(P.SHADE, Vector3(0.07, 0.2, -1.16), Vector3(0.07, 0.1, -1.2), 0.03, 0.0, 4)
			kit.box(P.GLOW, Vector3(0.09, 0.3, -1.2), Vector3(0.07, 0.05, 0.04))
			kit.tube(P.DARK, Vector3(0.36, 0.3, 0.0), Vector3(0.4, 0.34, 0.3), 0.045, 0.045, 6)
			kit.wheel(Vector3(0.36, 0.2, -0.75), 0.2, 0.14, 18)
			kit.wheel(Vector3(0.38, 0.32, 0.6), 0.32, 0.2, 18)
	)
	_set_anchors(
		kit, Vector3(0, 0.26, -1.22), Vector3(0, 0.32, 1.02), Vector3(0, 0.64, 0.55),
		Vector3(0, 0.64, 0.3)
	)


## Amaru: serpiente blindada. Placas que se traslapan de la cabeza a la cola.
static func _amaru(kit: RunnerMeshKit) -> void:
	# Cabeza: hocico chato, ceño alto y quijada de fierro.
	kit.loft(P.BODY, [
		[-1.2, 0.35, 0.10, 0.05, 2.6], [-1.12, 0.37, 0.19, 0.09, 2.8],
		[-0.95, 0.42, 0.26, 0.14, 2.8], [-0.74, 0.47, 0.33, 0.19, 2.8],
		[-0.52, 0.48, 0.35, 0.21, 2.8], [-0.42, 0.48, 0.31, 0.19, 2.8]])
	kit.loft(P.SHADE, [
		[-1.14, 0.25, 0.10, 0.04, 3.0], [-0.95, 0.24, 0.20, 0.07, 3.0],
		[-0.6, 0.26, 0.27, 0.10, 3.0], [-0.4, 0.28, 0.24, 0.10, 3.0]])
	kit.loft(P.DARK, [
		[-0.92, 0.55, 0.05, 0.02, 2.4], [-0.78, 0.60, 0.15, 0.06, 2.4],
		[-0.6, 0.63, 0.18, 0.07, 2.4], [-0.44, 0.62, 0.13, 0.05, 2.4]])
	# Espinazo de fierro y cuatro placas, cada una más ancha atrás que la anterior delante.
	kit.loft(P.DARK, [
		[-0.5, 0.40, 0.25, 0.16, 2.4], [0.3, 0.38, 0.24, 0.15, 2.4],
		[0.8, 0.34, 0.18, 0.13, 2.4], [1.08, 0.32, 0.10, 0.09, 2.4]])
	var plates: Array[Vector4] = [  # z inicial, altura, semiancho, semialto
		Vector4(-0.40, 0.44, 0.37, 0.22), Vector4(-0.03, 0.42, 0.35, 0.21),
		Vector4(0.33, 0.39, 0.31, 0.19), Vector4(0.66, 0.36, 0.25, 0.16)]
	for index: int in plates.size():
		var plate: Vector4 = plates[index]
		var part: P = P.SHADE if index % 2 == 0 else P.BODY
		kit.loft(part, [
			[plate.x, plate.y, plate.z * 0.80, plate.w * 0.80, 3.0],
			[plate.x + 0.05, plate.y, plate.z * 0.90, plate.w * 0.90, 3.0],
			[plate.x + 0.26, plate.y, plate.z, plate.w, 3.0],
			[plate.x + 0.31, plate.y, plate.z * 0.97, plate.w * 0.97, 3.0]])
		var top: float = plate.y + plate.w
		kit.slab(P.BODY if part == P.SHADE else P.SHADE, _profile([
			plate.x + 0.06, top - 0.05, plate.x + 0.30, top + 0.09, plate.x + 0.33, top - 0.04]),
			0.022)
	# Cola: tobera y luz.
	kit.tube(P.SHADE, Vector3(0, 0.33, 0.96), Vector3(0, 0.33, 1.14), 0.14, 0.11, 12)
	kit.tube(P.GLOW, Vector3(0, 0.33, 1.13), Vector3(0, 0.33, 1.15), 0.085, 0.085, 12)
	_mirrored(
		kit,
		func() -> void:
			# Ojos rasgados bajo la ceja, colmillo, franja de luz y guardabarros.
			kit.box(P.GLOW, Vector3(0.235, 0.47, -0.93), Vector3(0.03, 0.035, 0.17),
					Vector3(12, 17, 0))
			kit.box(P.SHADE, Vector3(0.25, 0.505, -0.88), Vector3(0.07, 0.03, 0.30),
					Vector3(12, 17, 0))
			kit.tube(P.SHADE, Vector3(0.12, 0.31, -1.08), Vector3(0.13, 0.17, -1.13), 0.022, 0.0, 8)
			kit.box(P.GLOW, Vector3(0.345, 0.36, 0.0), Vector3(0.02, 0.018, 0.62), Vector3(0, 3, 0))
			for z: float in [-0.62, 0.02, 0.62]:
				kit.wheel(Vector3(0.345, 0.19, z), 0.19, 0.13)
				kit.tube(P.DARK, Vector3(0.1, 0.24, z), Vector3(0.3, 0.19, z), 0.035, 0.035, 8)
	)
	_set_anchors(
		kit, Vector3(0, 0.35, -1.2), Vector3(0, 0.33, 1.15), Vector3(0, 0.66, -0.2),
		Vector3(0, 0.68, -0.6)
	)
