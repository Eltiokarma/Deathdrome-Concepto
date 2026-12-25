class_name RunnerMeshKit
extends RefCounted
## Acumula triángulos de primitivas (prismas, cajas, tubos, elipsoides) por material y los
## hornea en una sola malla. Todo se genera por código: no hay modelos importados.

## Superficies de la malla: color del Runner, tono sombreado, detalle oscuro y acento emisivo.
enum Part { BODY, SHADE, DARK, GLOW }

const PART_COUNT := 4
const WELD_PRECISION := 1000.0
const HUB_SIDES := 6
const HUB_RADIUS_RATIO := 0.45
const HUB_OVERHANG := 0.02
## Extrusión vertical: el perfil (z, y) se extruye a lo ancho (x).
const FRAME_SIDE := Basis.IDENTITY
## Extrusión horizontal: el contorno (x, z) se extruye en altura (y).
const FRAME_PLATE := Basis(Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(1, 0, 0))

## Transformación aplicada a todo lo que se añada (sirve para espejar piezas).
var xf := Transform3D.IDENTITY
## Posiciones de los puntos de anclaje; cada silueta ajusta las suyas.
var anchors: Dictionary = {}
var _verts: Array[PackedVector3Array] = []
var _normals: Array[PackedVector3Array] = []


func _init() -> void:
	for index: int in PART_COUNT:
		_verts.append(PackedVector3Array())
		_normals.append(PackedVector3Array())


## Triángulo de sombreado plano; `hint` apunta hacia fuera y decide el sentido de la cara.
func tri(part: Part, a: Vector3, b: Vector3, c: Vector3, hint: Vector3) -> void:
	var normal: Vector3 = _oriented_normal(a, b, c, hint)
	if normal == Vector3.ZERO:
		return
	_emit(part, [a, b, c], [normal, normal, normal], hint)


func quad(part: Part, a: Vector3, b: Vector3, c: Vector3, d: Vector3, hint: Vector3) -> void:
	tri(part, a, b, c, hint)
	tri(part, a, c, d, hint)


## Extruye un polígono 2D. `half` da el semiancho en cada vértice (permite afinar el morro).
func extrude(
	part: Part,
	profile: PackedVector2Array,
	half: PackedFloat32Array,
	frame: Transform3D = Transform3D.IDENTITY
) -> void:
	var count: int = profile.size()
	var area: float = 0.0
	for index: int in count:
		var next: Vector2 = profile[(index + 1) % count]
		area += profile[index].x * next.y - next.x * profile[index].y
	var facing: float = 1.0 if area > 0.0 else -1.0
	var near: PackedVector3Array = PackedVector3Array()
	var far: PackedVector3Array = PackedVector3Array()
	for index: int in count:
		var width: float = half[mini(index, half.size() - 1)]
		near.append(frame * Vector3(width, profile[index].y, profile[index].x))
		far.append(frame * Vector3(-width, profile[index].y, profile[index].x))
	var cap_hint: Vector3 = frame.basis * Vector3.RIGHT
	var indices: PackedInt32Array = Geometry2D.triangulate_polygon(profile)
	for index: int in range(0, indices.size(), 3):
		var i: int = indices[index]
		var j: int = indices[index + 1]
		var k: int = indices[index + 2]
		tri(part, near[i], near[j], near[k], cap_hint)
		tri(part, far[i], far[j], far[k], -cap_hint)
	for index: int in count:
		var next_index: int = (index + 1) % count
		var edge: Vector2 = profile[next_index] - profile[index]
		var out: Vector3 = frame.basis * (Vector3(0, -edge.x, edge.y) * facing)
		quad(part, near[index], near[next_index], far[next_index], far[index], out)


## Extrusión de semiancho constante.
func slab(
	part: Part, profile: PackedVector2Array, half_width: float, offset: Vector3 = Vector3.ZERO
) -> void:
	extrude(part, profile, PackedFloat32Array([half_width]), Transform3D(FRAME_SIDE, offset))


## Placa horizontal: contorno (x, z) con grosor, centrada en la altura `height`.
func plate(part: Part, outline: PackedVector2Array, height: float, thickness: float) -> void:
	var frame := Transform3D(FRAME_PLATE, Vector3(0, height, 0))
	extrude(part, outline, PackedFloat32Array([thickness * 0.5]), frame)


func box(part: Part, center: Vector3, size: Vector3, euler_deg: Vector3 = Vector3.ZERO) -> void:
	var euler := Vector3(
		deg_to_rad(euler_deg.x), deg_to_rad(euler_deg.y), deg_to_rad(euler_deg.z)
	)
	var frame := Transform3D(Basis.from_euler(euler), center)
	var h: Vector3 = size * 0.5
	var profile := PackedVector2Array(
		[Vector2(-h.z, -h.y), Vector2(h.z, -h.y), Vector2(h.z, h.y), Vector2(-h.z, h.y)]
	)
	extrude(part, profile, PackedFloat32Array([h.x]), frame)


## Tronco de cono entre dos puntos (cilindro si los radios coinciden, cono si uno es 0).
func tube(
	part: Part, from: Vector3, to: Vector3, radius_from: float, radius_to: float, sides: int
) -> void:
	var axis: Vector3 = (to - from).normalized()
	var side: Vector3 = axis.cross(Vector3.UP)
	if side.length() < 0.01:
		side = axis.cross(Vector3.RIGHT)
	side = side.normalized()
	var up: Vector3 = axis.cross(side).normalized()
	for index: int in sides:
		var angle_a: float = TAU * float(index) / float(sides)
		var angle_b: float = TAU * float(index + 1) / float(sides)
		var dir_a: Vector3 = side * cos(angle_a) + up * sin(angle_a)
		var dir_b: Vector3 = side * cos(angle_b) + up * sin(angle_b)
		var out: Vector3 = dir_a + dir_b
		var a0: Vector3 = from + dir_a * radius_from
		var b0: Vector3 = from + dir_b * radius_from
		var a1: Vector3 = to + dir_a * radius_to
		var b1: Vector3 = to + dir_b * radius_to
		quad(part, a0, b0, b1, a1, out)
		tri(part, from, a0, b0, -axis)
		tri(part, to, a1, b1, axis)


## Elipsoide de normales suaves con los polos sobre el eje longitudinal (z).
func blob(part: Part, center: Vector3, radii: Vector3, segments: int, bands: int) -> void:
	for band: int in bands:
		for segment: int in segments:
			var corners: Array[Vector3] = []
			for offset: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var polar: float = PI * float(band + offset.y) / float(bands)
				var around: float = TAU * float(segment + offset.x) / float(segments)
				var ring: float = sin(polar)
				corners.append(Vector3(ring * cos(around), ring * sin(around), -cos(polar)))
			_blob_tri(part, center, radii, [corners[0], corners[1], corners[2]])
			_blob_tri(part, center, radii, [corners[0], corners[2], corners[3]])


## Rueda con el eje a lo ancho: neumático oscuro y tapa del color del Runner.
func wheel(center: Vector3, radius: float, width: float, sides: int) -> void:
	var half := Vector3(width * 0.5, 0, 0)
	tube(Part.DARK, center - half, center + half, radius, radius, sides)
	var cap := Vector3(width * 0.5 + HUB_OVERHANG, 0, 0)
	var hub: float = radius * HUB_RADIUS_RATIO
	tube(Part.BODY, center - cap, center + cap, hub, hub, HUB_SIDES)


func triangle_count() -> int:
	var total: int = 0
	for part: int in PART_COUNT:
		total += _verts[part].size() / 3
	return total


## Hornea todo en una sola superficie: un Runner es un dibujo (más el del contorno) y no uno
## por color. La coordenada U dice de qué pieza es cada vértice, para la paleta. El color de
## vértice guarda la normal soldada por posición, que usa el sombreador del contorno para
## inflar la malla sin abrir las aristas.
func bake(material: Material) -> ArrayMesh:
	var welded: Dictionary = _welded_normals()
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	for part: int in PART_COUNT:
		verts.append_array(_verts[part])
		normals.append_array(_normals[part])
		for vertex: Vector3 in _verts[part]:
			var smooth: Vector3 = (welded[_weld_key(vertex)] as Vector3).normalized()
			smooth = smooth * 0.5 + Vector3.ONE * 0.5
			colors.append(Color(smooth.x, smooth.y, smooth.z))
			uvs.append(Vector2((part + 0.5) / PART_COUNT, 0.5))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, material)
	return mesh


func _blob_tri(part: Part, center: Vector3, radii: Vector3, unit: Array[Vector3]) -> void:
	var points: Array[Vector3] = []
	var normals: Array[Vector3] = []
	for direction: Vector3 in unit:
		points.append(center + direction * radii)
		normals.append((direction / radii).normalized())
	var hint: Vector3 = unit[0] + unit[1] + unit[2]
	if _oriented_normal(points[0], points[1], points[2], hint) == Vector3.ZERO:
		return
	_emit(part, points, normals, hint)


func _oriented_normal(a: Vector3, b: Vector3, c: Vector3, hint: Vector3) -> Vector3:
	var normal: Vector3 = (b - a).cross(c - a)
	if normal.length_squared() < 1e-12:
		return Vector3.ZERO
	normal = normal.normalized()
	return normal if normal.dot(hint) >= 0.0 else -normal


## Escribe el triángulo ya transformado, con el sentido horario que Godot toma como frontal.
func _emit(part: Part, points: Array, normals: Array, hint: Vector3) -> void:
	var a: Vector3 = xf * (points[0] as Vector3)
	var b: Vector3 = xf * (points[1] as Vector3)
	var c: Vector3 = xf * (points[2] as Vector3)
	var normal_basis: Basis = xf.basis.inverse().transposed()
	var flip: bool = (b - a).cross(c - a).dot(normal_basis * hint) >= 0.0
	var order := PackedInt32Array([0, 2, 1]) if flip else PackedInt32Array([0, 1, 2])
	var world := PackedVector3Array([a, b, c])
	for index: int in order:
		_verts[part].append(world[index])
		_normals[part].append((normal_basis * (normals[index] as Vector3)).normalized())


func _welded_normals() -> Dictionary:
	var seen: Dictionary = {}
	for part: int in PART_COUNT:
		for index: int in _verts[part].size():
			var key: Vector3i = _weld_key(_verts[part][index])
			var normal: Vector3 = _normals[part][index]
			var list: Array = seen.get_or_add(key, [])
			var repeated: bool = false
			for other: Vector3 in list:
				repeated = repeated or other.dot(normal) > 0.99
			if not repeated:
				list.append(normal)
	var welded: Dictionary = {}
	for key: Vector3i in seen:
		var total := Vector3.ZERO
		for normal: Vector3 in seen[key]:
			total += normal
		welded[key] = total if total.length() > 0.01 else (seen[key][0] as Vector3)
	return welded


func _weld_key(vertex: Vector3) -> Vector3i:
	return Vector3i((vertex * WELD_PRECISION).round())
