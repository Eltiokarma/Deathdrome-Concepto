class_name DomainArt
extends Node3D
## Arte del Dominio 1 (PUR-072) sobre `PenalAltiplanoGreybox`. Las mallas y su luz horneada
## salen de Blender (`art/domain_01/build.py`), una por zona, con las cotas del nivel. La
## colisión, la navegación y las medidas siguen siendo las del greybox: aquí solo se dibuja.
## `--greybox` (o PURGA_GREYBOX=1) deja las cajas de antes.

const FOLDER := "res://levels/domain_01/art/"
const SURFACE := preload("res://levels/domain_01/art/domain_surface.gdshader")
## Material de alta calidad: lo usa toda zona que traiga su mapa de dirección de luz.
const FINE := preload("res://levels/domain_01/art/domain_fine.gdshader")
const ATLAS := preload("res://levels/domain_01/art/atlas.png")
## Capa de dibujo propia: el sol de la escena no la alumbra, que su luz ya viene horneada.
const RENDER_LAYER: int = 2
const SHEETS: Array[String] = ["surface_color", "surface_detail"]
## Zonas de piso oscuro: ahí el contorno de los Runners va claro; en las demás, oscuro.
const DIM_FLOORS: Array[int] = [0, 6, 7, 8]
## Luz de los Runners por zona, que la del escenario está horneada y no los alcanza. Primero la
## lámpara que manda, después lo que rebota; el alfa es la fuerza (docs/09 §3.2).
const RUNNER_LIGHT: Dictionary = {
	0: [Color(0.85, 0.94, 1.00, 1.13), Color(0.55, 0.72, 0.98, 0.77)],
	1: [Color(1.00, 1.00, 0.96, 0.93), Color(0.80, 0.85, 0.86, 0.62)],
	2: [Color(1.00, 0.78, 0.52, 1.60), Color(0.92, 0.78, 0.56, 0.74)],
	3: [Color(1.00, 0.92, 0.80, 1.35), Color(0.84, 0.78, 0.78, 0.80)],
	4: [Color(0.74, 0.94, 1.00, 1.15), Color(0.46, 0.76, 0.76, 0.82)],
	5: [Color(0.96, 1.00, 1.00, 1.17), Color(0.70, 0.78, 0.82, 0.73)],
	6: [Color(0.64, 0.95, 1.00, 1.25), Color(0.36, 0.78, 0.96, 0.81)],
	7: [Color(1.00, 0.60, 0.32, 2.24), Color(1.00, 0.62, 0.44, 0.90)],
	8: [Color(0.95, 0.74, 1.00, 1.60), Color(0.70, 0.56, 1.00, 1.16)],
}
## Parches de tierra sobre losa, los de `patches` en art/domain_01/patios.py: centro y medio lado
## (m, hacia adentro es -z), capas (losa, tierra, raya) y tintes. El borde lo deshace el shader.
const EARTH_PATCHES: Dictionary = {
	"patio5": [Vector4(0, -64, 30, 36), Vector3(1, 20, 14), Vector2(1.05, 0.72)],
}
const HIDDEN_GROUPS: Array[String] = ["Hub", "Podium", "Corridor", "Room", "Patio"]

## Escenas y luces ya leídas: sin esto, cada vez que se arma el nivel se releen del disco y
## tarda 0,35 s más.
static var _cache: Dictionary = {}

var _wet: Array[ShaderMaterial] = []


## Viste el nivel. Devuelve null si se pidió el greybox o la escala no es la oficial.
static func dress(greybox: PenalAltiplanoGreybox) -> DomainArt:
	if not wanted() or greybox.layout_scale != 6.0 or greybox.hub_scale != 3.0:
		return null
	_forget_unused_sheets()
	var art := DomainArt.new()
	art.name = "Art"
	greybox.add_child(art)
	art._place("hub", 0, Transform3D.IDENTITY)
	for gate: int in greybox.GATES:
		var axis: Vector3 = greybox.GATES[gate]
		var turn := Basis(axis.cross(Vector3.UP), Vector3.UP, -axis)
		art._place("corridor", gate, Transform3D(turn, axis * greybox.hub_radius))
		art._place("room%d" % gate, gate, Transform3D(turn, axis * greybox.corridor_end))
	for patio: int in DomainPatios.LAYOUTS:
		var axis: Vector3 = greybox.area_axis(patio)
		var turn := Basis(axis.cross(Vector3.UP), Vector3.UP, -axis)
		var at: Vector2 = greybox.room_point(0, 0, patio)
		art._place("patio%d" % patio, patio, Transform3D(turn, Vector3(at.x, 0, at.y)))
	if not art._wet.is_empty():
		FloorMirror.attach(art, art._wet)
	DomainLife.attach(art, greybox)
	_hide_boxes(greybox)
	return art


static func wanted() -> bool:
	return not (OS.has_environment("PURGA_GREYBOX")
			or "--greybox" in OS.get_cmdline_user_args())


func _place(zone: String, area: int, at: Transform3D) -> void:
	var path: String = FOLDER + zone + ".glb"
	if not ResourceLoader.exists(path):
		return
	var root: Node3D = (loaded(path) as PackedScene).instantiate()
	root.name = zone.capitalize().replace(" ", "")
	root.transform = at
	root.set_meta(&"area", area)
	add_child(root, true)
	var material: ShaderMaterial = _material(zone)
	for mesh: Node in root.find_children("*", "MeshInstance3D"):
		mesh.material_override = material
		mesh.layers = RENDER_LAYER
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if mesh.name.begins_with("ceiling"):
			mesh.add_to_group(&"greybox_ceiling")


## Recurso del disco, leído una sola vez.
static func loaded(path: String) -> Resource:
	if not _cache.has(path):
		_cache[path] = load(path)
	return _cache[path]


## Hoja de materiales según el ajuste «Texturas detalladas». La versión de navegador no trae
## las grandes, y usa las livianas.
static func sheet_path(sheet: String) -> String:
	if has_detailed_sheets() and UserSettings.flag(UserSettingsStore.DETAILED_TEXTURES):
		return FOLDER + sheet + ".webp"
	return FOLDER + sheet + "_light.webp"


static func has_detailed_sheets() -> bool:
	return not OS.has_feature("light_textures")


## Suelta las hojas que el ajuste ya no pide: tener las dos en memoria sería peor que nada.
static func _forget_unused_sheets() -> void:
	for sheet: String in SHEETS:
		for path: String in [FOLDER + sheet + ".webp", FOLDER + sheet + "_light.webp"]:
			if path != sheet_path(sheet):
				_cache.erase(path)


func _material(zone: String) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	if ResourceLoader.exists(FOLDER + zone + "_dir.webp"):
		material.shader = FINE
		for sheet: String in SHEETS:
			material.set_shader_parameter(sheet, loaded(sheet_path(sheet)))
		material.set_shader_parameter(&"clouds", loaded(FOLDER + "clouds.webp"))
		material.set_shader_parameter(&"light_map", loaded(FOLDER + zone + "_light.png"))
		material.set_shader_parameter(&"light_direction", loaded(FOLDER + zone + "_dir.webp"))
		if EARTH_PATCHES.has(zone):
			material.set_shader_parameter(&"patch_area", EARTH_PATCHES[zone][0])
			material.set_shader_parameter(&"patch_layers", EARTH_PATCHES[zone][1])
			material.set_shader_parameter(&"patch_tints", EARTH_PATCHES[zone][2])
		_wet.append(material)
		return material
	material.shader = SURFACE
	material.set_shader_parameter(&"atlas", ATLAS)
	material.set_shader_parameter(&"light_map", loaded(FOLDER + zone + "_light.png"))
	return material


## Quita del dibujo las cajas vestidas sin tocar su visibilidad: con `layers = 0` no se pintan
## y siguen chocando. Los rótulos, las compuertas y lo que se mueve no cambian.
static func _hide_boxes(greybox: PenalAltiplanoGreybox) -> void:
	for child: Node in greybox.get_children():
		var dressed: bool = HIDDEN_GROUPS.any(
				func(prefix: String) -> bool: return child.name.begins_with(prefix))
		if not dressed or not ResourceLoader.exists(_file_of(child.name)):
			continue
		var nodes: Array[Node] = child.find_children("*", "GeometryInstance3D", true, false)
		nodes.append(child)
		for node: Node in nodes:
			if node is MeshInstance3D or node is CSGShape3D:
				(node as VisualInstance3D).layers = 0


static func _file_of(node_name: String) -> String:
	if node_name.begins_with("Room"):
		return FOLDER + "room%s.glb" % node_name.trim_prefix("Room")
	if node_name.begins_with("Patio"):
		return FOLDER + "patio%s.glb" % node_name.trim_prefix("Patio")
	return FOLDER + ("corridor.glb" if node_name.begins_with("Corridor") else "hub.glb")
