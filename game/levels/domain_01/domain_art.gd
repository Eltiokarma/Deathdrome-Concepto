class_name DomainArt
extends Node3D
## Arte del Dominio 1 (PUR-072) sobre `PenalAltiplanoGreybox`. Las mallas y su luz horneada
## salen de Blender (`art/domain_01/build.py`), una por zona, con las cotas del nivel. La
## colisión, la navegación y las medidas siguen siendo las del greybox: aquí solo se dibuja.
## `--greybox` (o PURGA_GREYBOX=1) deja las cajas de antes.

const FOLDER := "res://levels/domain_01/art/"
const SURFACE := preload("res://levels/domain_01/art/domain_surface.gdshader")
const ATLAS := preload("res://levels/domain_01/art/atlas.png")
## Capa de dibujo propia: el sol de la escena no la alumbra, que su luz ya viene horneada.
const RENDER_LAYER: int = 2
const HIDDEN_GROUPS: Array[String] = ["Hub", "Podium", "Corridor", "Room", "Patio"]

## Escenas y luces ya leídas: sin esto, cada vez que se arma el nivel se releen del disco y
## tarda 0,35 s más.
static var _cache: Dictionary = {}


## Viste el nivel. Devuelve null si se pidió el greybox o la escala no es la oficial.
static func dress(greybox: PenalAltiplanoGreybox) -> DomainArt:
	if not wanted() or greybox.layout_scale != 6.0 or greybox.hub_scale != 3.0:
		return null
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
	art._add_smoke()
	_hide_boxes(greybox)
	return art


static func wanted() -> bool:
	return not (OS.has_environment("PURGA_GREYBOX")
			or "--greybox" in OS.get_cmdline_user_args())


func _place(zone: String, area: int, at: Transform3D) -> void:
	var path: String = FOLDER + zone + ".glb"
	if not ResourceLoader.exists(path):
		return
	var root: Node3D = (_loaded(path) as PackedScene).instantiate()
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


## Humo de la chimenea del patio 7: se ve moverse desde las salas 3 y 4.
func _add_smoke() -> void:
	var patio: Node3D = get_node_or_null("Patio7")
	if patio == null:
		return
	var smoke := CPUParticles3D.new()
	smoke.name = "Smoke"
	smoke.position = Vector3(0, 37.5, -64)
	smoke.amount = 14
	smoke.lifetime = 7.0
	smoke.preprocess = 7.0
	smoke.direction = Vector3(0.35, 1, 0)
	smoke.spread = 9.0
	smoke.gravity = Vector3(0.25, 0, 0)
	smoke.initial_velocity_min = 2.4
	smoke.initial_velocity_max = 3.2
	smoke.angle_max = 90.0
	var grow := Curve.new()
	grow.max_value = 4.0
	grow.add_point(Vector2(0, 1.0))
	grow.add_point(Vector2(1, 4.0))
	smoke.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.set_color(0, Color(0.42, 0.36, 0.33, 0.55))
	fade.set_color(1, Color(0.20, 0.25, 0.31, 0.0))
	smoke.color_ramp = fade
	var puff := QuadMesh.new()
	puff.size = Vector2(2.4, 2.4)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.vertex_color_use_as_albedo = true
	puff.material = material
	smoke.mesh = puff
	smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	smoke.visibility_aabb = AABB(Vector3(-8, -2, -8), Vector3(26, 32, 16))
	smoke.layers = RENDER_LAYER
	patio.add_child(smoke)


static func _loaded(path: String) -> Resource:
	if not _cache.has(path):
		_cache[path] = load(path)
	return _cache[path]


func _material(zone: String) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = SURFACE
	material.set_shader_parameter(&"atlas", ATLAS)
	material.set_shader_parameter(&"light_map", _loaded(FOLDER + zone + "_light.png"))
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
