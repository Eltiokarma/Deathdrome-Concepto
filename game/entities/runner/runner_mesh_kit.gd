class_name RunnerMeshKit
extends RefCounted
## Acumula triángulos de primitivas (prismas, cajas, tubos, elipsoides) por material y los
## hornea en una sola malla. Todo se genera por código: no hay modelos importados.

## Superficies de la malla: color del Runner, tono sombreado, detalle oscuro y acento emisivo.
enum Part { BODY, SHADE, DARK, GLOW }

const PART_COUNT := 4
const WELD_PRECISION := 1000.0
## Arista viva → arista de chapa doblada: los cantos atrapan un filo de luz.
const BEVEL_M := 0.016
const SMOOTH_SIDES := 3
const MIN_ROUND_SIDES := 8
const WHEEL_SIDES := 32
const COARSE_SIDES := 10
const TREAD_BLOCKS := 16
const HUB_RADIUS_RATIO := 0.62
const HUB_OVERHANG := 0.02
## Extrusión vertical: el perfil (z, y) se extruye a lo ancho (x).
const FRAME_SIDE := Basis.IDENTITY
## Extrusión horizontal: el contorno (x, z) se extruye en altura (y).
const FRAME_PLATE := Basis(Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(1, 0, 0))

## Versión para lejos y para el reflejo: misma silueta, sin cantos ni tacos.
var coarse: bool = false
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
	var narrow: float = half[0]
	for width: float in half:
		narrow = minf(narrow, width)
	var bevel: float = minf(BEVEL_M, narrow * 0.35)
	var inner: PackedVector2Array = _inset(profile, bevel, facing)
	if coarse or inner.is_empty():
		inner = profile
		bevel = 0.0
	var near: PackedVector3Array = PackedVector3Array()
	var far: PackedVector3Array = PackedVector3Array()
	var near_cap := PackedVector3Array()
	var far_cap := PackedVector3Array()
	for index: int in count:
		var width: float = half[mini(index, half.size() - 1)]
		near.append(frame * Vector3(width - bevel, profile[index].y, profile[index].x))
		far.append(frame * Vector3(bevel - width, profile[index].y, profile[index].x))
		near_cap.append(frame * Vector3(width, inner[index].y, inner[index].x))
		far_cap.append(frame * Vector3(-width, inner[index].y, inner[index].x))
	var cap_hint: Vector3 = frame.basis * Vector3.RIGHT
	var indices: PackedInt32Array = Geometry2D.triangulate_polygon(inner)
	for index: int in range(0, indices.size(), 3):
		var i: int = indices[index]
		var j: int = indices[index + 1]
		var k: int = indices[index + 2]
		tri(part, near_cap[i], near_cap[j], near_cap[k], cap_hint)
		tri(part, far_cap[i], far_cap[j], far_cap[k], -cap_hint)
	for index: int in count:
		var next_index: int = (index + 1) % count
		var edge: Vector2 = profile[next_index] - profile[index]
		var out: Vector3 = frame.basis * (Vector3(0, -edge.x, edge.y) * facing)
		quad(part, near[index], near[next_index], far[next_index], far[index], out)
		if bevel > 0.0:
			var lean: Vector3 = out.normalized()
			quad(part, near[index], near[next_index], near_cap[next_index], near_cap[index],
					lean + cap_hint)
			quad(part, far[index], far[next_index], far_cap[next_index], far_cap[index],
					lean - cap_hint)


## Contorno metido `amount` hacia dentro, vértice a vértice. Vacío si la pieza es tan fina que
## se cruzaría consigo misma.
static func _inset(
	profile: PackedVector2Array, amount: float, facing: float
) -> PackedVector2Array:
	var result := PackedVector2Array()
	var count: int = profile.size()
	for index: int in count:
		var here: Vector2 = profile[index]
		var before: Vector2 = (here - profile[index - 1]).normalized()
		var after: Vector2 = (profile[(index + 1) % count] - here).normalized()
		var inward: Vector2 = (Vector2(-before.y, before.x) + Vector2(-after.y, after.x)) * facing
		var spread: float = maxf(1.0 + before.dot(after), 0.35)
		result.append(here + inward * amount / spread)
	for index: int in count:
		var next: int = (index + 1) % count
		if (profile[next] - profile[index]).dot(result[next] - result[index]) <= 0.0:
			return PackedVector2Array()
	return result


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
	var round_sides: int = sides * SMOOTH_SIDES if sides < WHEEL_SIDES else sides
	if coarse:
		sides = mini(sides, COARSE_SIDES)
	elif sides >= MIN_ROUND_SIDES:
		sides = mini(round_sides, WHEEL_SIDES)
	var lean: Vector3 = axis * (radius_from - radius_to) / maxf(from.distance_to(to), 0.001)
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
		var soft_a: Vector3 = (dir_a + lean).normalized()
		var soft_b: Vector3 = (dir_b + lean).normalized()
		_smooth_tri(part, [a0, b0, b1], [soft_a, soft_b, soft_b], out)
		_smooth_tri(part, [a0, b1, a1], [soft_a, soft_b, soft_a], out)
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


## Carrocería lisa por secciones a lo largo de z. Cada sección es
## [z, altura del centro, semiancho, semialto, cuadratura]: 2 es una elipse; 4, una caja
## redondeada. Las puntas quedan tapadas.
func loft(part: Part, sections: Array, sides: int = 28) -> void:
	if coarse:
		sides = COARSE_SIDES
	var rings: Array[PackedVector3Array] = []
	for section: Array in sections:
		var ring := PackedVector3Array()
		for index: int in sides:
			var turn: float = TAU * index / sides
			var power: float = 2.0 / float(section[4])
			var wide: float = signf(cos(turn)) * pow(absf(cos(turn)), power)
			var high: float = signf(sin(turn)) * pow(absf(sin(turn)), power)
			ring.append(Vector3(section[2] * wide, section[1] + section[3] * high, section[0]))
		rings.append(ring)
	var normals: Array[PackedVector3Array] = []
	for band: int in rings.size():
		var line := PackedVector3Array()
		var middle := Vector3(0, sections[band][1], sections[band][0])
		for index: int in sides:
			var around: Vector3 = (rings[band][(index + 1) % sides] - rings[band][index - 1])
			var along: Vector3 = (rings[mini(band + 1, rings.size() - 1)][index]
					- rings[maxi(band - 1, 0)][index])
			var normal: Vector3 = around.cross(along).normalized()
			line.append(normal if normal.dot(rings[band][index] - middle) >= 0.0 else -normal)
		normals.append(line)
	for band: int in rings.size() - 1:
		for index: int in sides:
			var next: int = (index + 1) % sides
			var a: PackedVector3Array = rings[band]
			var b: PackedVector3Array = rings[band + 1]
			var na: PackedVector3Array = normals[band]
			var nb: PackedVector3Array = normals[band + 1]
			var out: Vector3 = na[index] + na[next] + nb[index] + nb[next]
			_smooth_tri(part, [a[index], a[next], b[next]], [na[index], na[next], nb[next]], out)
			_smooth_tri(part, [a[index], b[next], b[index]], [na[index], nb[next], nb[index]], out)
	for end: int in [0, rings.size() - 1]:
		var hub := Vector3(0, sections[end][1], sections[end][0])
		var way: Vector3 = Vector3.FORWARD if end == 0 else Vector3.BACK
		for index: int in sides:
			tri(part, hub, rings[end][index], rings[end][(index + 1) % sides], way)


## Rueda con el eje a lo ancho: neumático de hombros redondos con tacos, aro de metal con
## rayos y tapa del color del Runner.
func wheel(center: Vector3, radius: float, width: float, _sides: int = 0) -> void:
	var tread: float = radius * 0.94
	var half: float = width * 0.5
	var hub: float = radius * HUB_RADIUS_RATIO
	if coarse:
		var side_face := Vector3(half + HUB_OVERHANG * 0.4, 0, 0)
		tube(Part.DARK, center - Vector3(half, 0, 0), center + Vector3(half, 0, 0), radius * 0.97,
				radius * 0.97, COARSE_SIDES)
		tube(Part.BODY, center - side_face, center + side_face, hub * 0.8, hub * 0.8,
				COARSE_SIDES)
		return
	var band := Vector3(half * 0.7, 0, 0)
	tube(Part.DARK, center - band, center + band, tread, tread, WHEEL_SIDES)
	for side: float in [-1.0, 1.0]:
		var edge := Vector3(half * side, 0, 0)
		tube(Part.DARK, center + band * side, center + edge, tread, radius * 0.8, WHEEL_SIDES)
		var face := Vector3((half + HUB_OVERHANG * 0.4) * side, 0, 0)
		tube(Part.SHADE, center + edge * 0.9, center + face, hub, hub * 0.94, WHEEL_SIDES)
		var cap := Vector3((half + HUB_OVERHANG) * side, 0, 0)
		tube(Part.BODY, center + edge, center + cap, hub * 0.42, hub * 0.3, 8)
		for spoke: int in 5:
			var turn: float = TAU * spoke / 5.0
			var out := Vector3(0, cos(turn), sin(turn)) * hub * 0.6
			box(Part.BODY, center + face + out, Vector3(0.012, hub * 0.7, hub * 0.2),
					Vector3(rad_to_deg(turn), 0, 0))
	for block: int in TREAD_BLOCKS:
		var turn: float = TAU * block / TREAD_BLOCKS
		var out := Vector3(0, cos(turn), sin(turn)) * (radius - radius * 0.05)
		box(Part.DARK, center + out, Vector3(width * 0.8, radius * 0.09, radius * 0.2),
				Vector3(rad_to_deg(turn), 0, 0))


func triangle_count() -> int:
	var total: int = 0
	for part: int in PART_COUNT:
		total += _verts[part].size() / 3
	return total


## Hornea todo en una sola superficie: un Runner es un dibujo (más el del contorno) y no uno
## por color. La coordenada U dice de qué pieza es cada vértice, para la paleta. El color de
## vértice guarda la normal soldada por posición, que usa el sombreador del contorno para
## inflar la malla sin abrir las aristas; su alfa a 0 deja el caucho y los vidrios sin contorno.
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
			colors.append(Color(smooth.x, smooth.y, smooth.z, 0.0 if part == Part.DARK else 1.0))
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


func _smooth_tri(
	part: Part, points: Array[Vector3], normals: Array[Vector3], hint: Vector3
) -> void:
	if _oriented_normal(points[0], points[1], points[2], hint) != Vector3.ZERO:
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
