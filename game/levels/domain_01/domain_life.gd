class_name DomainLife
extends Node
## Lo que se mueve en el Dominio 1 y el color del aire de cada zona. Nada de esto choca ni
## cambia el juego: son partículas, rayos de luz y piezas que giran. Cada pieza cuelga de su
## zona, así que `DomainVisibility` la deja de dibujar junto con el resto.

const FOLDER := "res://levels/domain_01/art/"
const SHAFT := preload("res://levels/domain_01/art/light_shaft.gdshader")
const WHEEL := preload("res://levels/domain_01/art/flywheel.gdshader")
const CAUSTICS := preload("res://levels/domain_01/art/caustics.gdshader")
const ICHU := preload("res://levels/domain_01/art/ichu.gdshader")
const COUNTER := preload("res://levels/domain_01/art/counter.gdshader")
## Capa propia: el reflejo del piso no la repite y el sol de la escena no la alumbra.
const RENDER_LAYER: int = 4
const AIR_SPEED: float = 1.6
## Color del aire por zona (docs/09 §3.2): lo lejano se tiñe de lo que manda en cada una.
const AIR: Dictionary = {
	0: Color(0.060, 0.090, 0.130), 1: Color(0.125, 0.145, 0.155), 2: Color(0.150, 0.105, 0.055),
	3: Color(0.170, 0.145, 0.120), 4: Color(0.050, 0.085, 0.095), 5: Color(0.100, 0.135, 0.150),
	6: Color(0.045, 0.130, 0.160), 7: Color(0.165, 0.080, 0.045), 8: Color(0.140, 0.085, 0.160),
}

## Metros donde empieza la niebla y contraste, por zona. Separan las zonas en gris sin tocar la
## saturación ni la exposición, que sostienen los colores que avisan (docs/09 §3.2).
const HAZE: Dictionary = {
	0: Vector2(60, 1.05), 1: Vector2(60, 1.05), 2: Vector2(40, 1.10), 3: Vector2(90, 1.10),
	4: Vector2(40, 1.10), 5: Vector2(60, 1.02), 6: Vector2(40, 1.10), 7: Vector2(40, 1.10),
	8: Vector2(90, 1.02),
}
## Resplandor del horizonte en los patios: atardecer en los andenes, brasas en el horno,
## estadio en la cancha. Las demás zonas ven la noche tal cual.
const GLOW: Dictionary = {
	5: Color(0.05, 0.075, 0.085), 6: Color(0.0, 0.05, 0.07), 7: Color(0.20, 0.06, 0.015),
	8: Color(0.72, 0.25, 0.20),
}

var _glow := Color.BLACK
var _greybox: PenalAltiplanoGreybox
var _beam: Node3D


static func attach(art: Node3D, greybox: PenalAltiplanoGreybox) -> DomainLife:
	var life := DomainLife.new()
	life.name = "Life"
	life._greybox = greybox
	life._hub(art.get_node_or_null("Hub"))
	life._counting_room(art.get_node_or_null("Room1"))
	life._workshop(art.get_node_or_null("Room2"))
	life._gallery(art.get_node_or_null("Room3"))
	life._watchtower(art.get_node_or_null("Room4"))
	life._field(art.get_node_or_null("Patio5"))
	life._cistern(art.get_node_or_null("Patio6"))
	life._terraces(art.get_node_or_null("Patio8"))
	life._kiln(art.get_node_or_null("Patio7"))
	art.add_child(life, false, Node.INTERNAL_MODE_BACK)
	return life


func _process(delta: float) -> void:
	if _beam != null:
		_beam.rotate_y(delta * 0.22)
	blend_air(minf(delta * AIR_SPEED, 1.0))


## Lleva la niebla y el horizonte hacia los de la zona de la cámara; con 1.0, de golpe.
func blend_air(weight: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	var world: World3D = get_viewport().find_world_3d()
	if camera == null or world == null or world.environment == null:
		return
	var area: int = _greybox.area_at(camera.global_position)
	if AIR.has(area):
		var air: Environment = world.environment
		air.fog_light_color = air.fog_light_color.lerp(AIR[area], weight)
		air.fog_depth_begin = lerpf(air.fog_depth_begin, HAZE[area].x, weight)
		air.adjustment_contrast = lerpf(air.adjustment_contrast, HAZE[area].y, weight)
	var glow: Color = _glow.lerp(GLOW.get(area, Color.BLACK), weight)
	if world.environment.sky != null and not glow.is_equal_approx(_glow):
		_glow = glow
		(world.environment.sky.sky_material as ShaderMaterial).set_shader_parameter(
				&"afterglow", Vector3(glow.r, glow.g, glow.b))


# --- Zonas ------------------------------------------------------------------------------------
## Un rayo que cae derecho por el óculo, con polvo adentro.
func _hub(zone: Node3D) -> void:
	if zone == null:
		return
	zone.add_child(_shaft(_cone(5.2, 7.6, 17.5), Vector3(0, 9.6, 0), Color(0.72, 0.87, 1.0), 0.20))
	var dust: CPUParticles3D = _drift(90, Vector3(5.5, 7.5, 5.5), Color(0.8, 0.92, 1.0, 0.75))
	dust.position = Vector3(0, 9, 0)
	zone.add_child(dust)


## El panel sigue contando, por sus dos caras.
func _counting_room(zone: Node3D) -> void:
	if zone == null:
		return
	var material := ShaderMaterial.new()
	material.shader = COUNTER
	material.set_shader_parameter(&"surface_color", DomainArt.loaded(
			DomainArt.sheet_path("surface_color")))
	for side: int in [-1, 1]:
		var face := QuadMesh.new()
		face.size = Vector2(9.6, 2.1)
		face.material = material
		var at := Vector3(0, 10.45, -(114.0 + side * 1.14))
		zone.add_child(_drawn(face, Transform3D(
				Basis(Vector3.UP, PI if side > 0 else 0.0), at), "Counter"))


## Volantes de los telares: ocho en una sola llamada.
func _workshop(zone: Node3D) -> void:
	if zone == null:
		return
	var wheels := MultiMesh.new()
	wheels.transform_format = MultiMesh.TRANSFORM_3D
	wheels.use_custom_data = true
	wheels.mesh = _wheel_mesh()
	wheels.instance_count = 8
	var index: int = 0
	for x: float in [-36.0, 36.0]:
		for d: float in [26.0, 194.0]:
			for side: int in [-1, 1]:
				wheels.set_instance_transform(index, Transform3D(
						Basis(Vector3.UP, PI / 2.0 * side), Vector3(x + side * 3.2, 3.0, -d)))
				wheels.set_instance_custom_data(index, Color(1.6 + 0.25 * (index % 3), 0, 0))
				index += 1
	var material := ShaderMaterial.new()
	material.shader = WHEEL
	var node := MultiMeshInstance3D.new()
	node.name = "Flywheels"
	node.multimesh = wheels
	node.material_override = material
	zone.add_child(_quiet(node))


## Cortina de luz de la rendija y el polvo que cae por ella.
func _gallery(zone: Node3D) -> void:
	if zone == null:
		return
	for x: float in [-2.2, 2.2]:
		var plane: ArrayMesh = _curtain(212.0, 21.0, 3.4 * signf(x))
		zone.add_child(_shaft(plane, Vector3(x, 1.5, -108), Color(1.0, 0.86, 0.68), 0.085, 0.05))
	var dust: CPUParticles3D = _drift(150, Vector3(4, 9, 95), Color(1.0, 0.9, 0.72, 0.8))
	dust.position = Vector3(0, 11, -108)
	dust.gravity = Vector3(0, -0.06, 0)
	zone.add_child(dust)


## El foco de la torre barre los cuatro patios.
func _watchtower(zone: Node3D) -> void:
	if zone == null:
		return
	_beam = Node3D.new()
	_beam.name = "Searchlight"
	_beam.position = Vector3(0, 30, -108)
	zone.add_child(_beam)
	var tilt := Node3D.new()
	tilt.rotation = Vector3(-0.42, 0, 0)
	_beam.add_child(tilt)
	var cone: MeshInstance3D = _shaft(_cone(1.2, 8.5, 62.0), Vector3(0, 0, -38),
			Color(1.0, 0.82, 0.52), 0.16, 0.0)
	cone.rotation.x = PI / 2.0
	tilt.add_child(cone)
	var light := SpotLight3D.new()
	light.position = Vector3(0, 0, -8)
	light.light_color = Color(1.0, 0.82, 0.55)
	light.light_energy = 9.0
	light.spot_range = 105.0
	light.spot_angle = 9.0
	light.spot_attenuation = 0.35
	light.light_cull_mask = DomainArt.RENDER_LAYER | 1
	tilt.add_child(light)


## Bichos dando vueltas en los focos de la cancha.
func _field(zone: Node3D) -> void:
	if zone == null:
		return
	for at: Vector3 in [Vector3(47, 28, -93), Vector3(-30, 22, -93), Vector3(-39, 25, -35)]:
		var bugs: CPUParticles3D = _drift(34, Vector3(4, 2.2, 4), Color(1.0, 0.98, 0.86))
		bugs.name = "Bugs"
		bugs.position = at
		bugs.lifetime = 3.0
		bugs.preprocess = 3.0
		bugs.initial_velocity_max = 2.6
		bugs.orbit_velocity_min = 0.0
		bugs.mesh = FxKit.speck(0.11, null, true)
		zone.add_child(bugs)


## El agua tiembla en el estanque y en el vientre del tanque, y gotea.
func _cistern(zone: Node3D) -> void:
	if zone == null:
		return
	for plane: Array in [[0.05, 31.6, 0.55], [10.5, 20.0, 0.32]]:
		var material := ShaderMaterial.new()
		material.shader = CAUSTICS
		material.set_shader_parameter(&"strength", plane[2])
		var water := PlaneMesh.new()
		water.size = Vector2(plane[1], plane[1])
		water.material = material
		zone.add_child(_drawn(water, Transform3D(Basis.IDENTITY, Vector3(0, plane[0], -64)),
				"Caustics"))
	var drops := CPUParticles3D.new()
	drops.name = "Drips"
	drops.position = Vector3(0, 10.4, -64)
	drops.amount = 26
	drops.lifetime = 1.45
	drops.preprocess = 1.45
	drops.randomness = 1.0
	drops.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	drops.emission_box_extents = Vector3(9, 0.1, 9)
	drops.spread = 0.0
	drops.initial_velocity_max = 0.0
	drops.gravity = Vector3(0, -9.8, 0)
	drops.color = Color(0.55, 0.85, 1.0, 0.8)
	var drop: QuadMesh = FxKit.speck(0.07, null, true)
	drop.size = Vector2(0.05, 0.45)
	(drop.material as StandardMaterial3D).billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	drops.mesh = drop
	drops.visibility_aabb = AABB(Vector3(-10, -11, -10), Vector3(20, 12, 20))
	zone.add_child(_quiet(drops))


## Ichu al pie de los muros, en la orilla de cada terraza y suelto por la tierra.
func _terraces(zone: Node3D) -> void:
	if zone == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	var spots: Array[Transform3D] = []
	# [x0, x1, d0, d1, altura, matas]
	for strip: Array in [[-63.4, -61.8, 24, 100, 0.0, 90], [-42, -16, 126.0, 127.4, 0.0, 40],
			[62.0, 63.4, 26, 84, 0.0, 60], [-12, 40, 84.2, 85.4, 0.0, 70],
			[-13.4, -12.4, 88, 104, 3.0, 26], [-8, 19, 126.0, 127.4, 3.0, 40],
			[20, 40, 102.4, 103.4, 3.0, 30], [24, 63, 126.4, 127.4, 6.0, 50],
			[-30, -14, 52.1, 52.9, 1.2, 34], [6, 22, 40.1, 40.9, 1.2, 34],
			[30, 46, 56.1, 56.9, 1.2, 34], [-43, -15, 42, 126, 0.0, 130],
			[-13, 62, 42, 74, 0.0, 130]]:
		for _index: int in strip[5]:
			var turn := Basis(Vector3.UP, rng.randf() * TAU).scaled(
					Vector3.ONE * rng.randf_range(0.6, 1.15))
			spots.append(Transform3D(turn, Vector3(rng.randf_range(strip[0], strip[1]), strip[4],
					-rng.randf_range(strip[2], strip[3]))))
	var tufts := MultiMesh.new()
	tufts.transform_format = MultiMesh.TRANSFORM_3D
	tufts.use_custom_data = true
	tufts.mesh = _tuft_mesh(rng)
	tufts.instance_count = spots.size()
	for index: int in spots.size():
		tufts.set_instance_transform(index, spots[index])
		tufts.set_instance_custom_data(index, Color(rng.randf(), 0, 0))
	var material := ShaderMaterial.new()
	material.shader = ICHU
	var node := MultiMeshInstance3D.new()
	node.name = "Ichu"
	node.multimesh = tufts
	node.material_override = material
	zone.add_child(_quiet(node))


## Humo de la chimenea del patio 7, que se ve desde las salas 3 y 4, y chispas de las bocas.
func _kiln(zone: Node3D) -> void:
	if zone == null:
		return
	zone.add_child(_smoke())
	for at: Vector3 in [Vector3(0, 36.8, -64), Vector3(0, 3.5, -56), Vector3(0, 3.5, -72),
			Vector3(-8, 3.5, -64), Vector3(8, 3.5, -64)]:
		zone.add_child(_sparks(at))


# --- Piezas -----------------------------------------------------------------------------------
static func _quiet(node: GeometryInstance3D) -> GeometryInstance3D:
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.layers = RENDER_LAYER
	return node


static func _drawn(mesh: Mesh, at: Transform3D, title: String) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = title
	node.mesh = mesh
	node.transform = at
	return _quiet(node)


static func _shaft(mesh: Mesh, at: Vector3, tone: Color, strength: float,
		reach: float = 0.35) -> MeshInstance3D:
	var material := ShaderMaterial.new()
	material.shader = SHAFT
	material.set_shader_parameter(&"tone", tone)
	material.set_shader_parameter(&"strength", strength)
	material.set_shader_parameter(&"reach", reach)
	material.set_shader_parameter(&"clouds", DomainArt.loaded(FOLDER + "clouds.webp"))
	var node: MeshInstance3D = _drawn(mesh, Transform3D(Basis.IDENTITY, at), "LightShaft")
	node.material_override = material
	return node


## Tronco de cono sin tapas; `UV.y` va de 0 (arriba) a 1 (abajo).
static func _cone(top: float, bottom: float, height: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index: int in 33:
		var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * index / 32.0)
		for low: int in 2:
			tool.set_normal(way)
			tool.set_uv(Vector2(index / 32.0, low))
			tool.add_vertex(way * (bottom if low else top)
					+ Vector3.UP * height * (0.5 - low))
	for index: int in 32:
		for step: int in [0, 1, 2, 2, 1, 3]:
			tool.add_index(index * 2 + step)
	return tool.commit()


## Lámina de luz a lo largo de la nave, que se abre `lean` metros hacia abajo.
static func _curtain(length: float, height: float, lean: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for corner: Array in [[-1, 1], [1, 1], [-1, 0], [1, 0]]:
		tool.set_normal(Vector3.RIGHT)
		tool.set_uv(Vector2(corner[0], 1.0 - corner[1]))
		tool.add_vertex(Vector3(lean * (1 - corner[1]), height * corner[1], corner[0] * length / 2.0))
	for index: int in [0, 1, 2, 2, 1, 3]:
		tool.add_index(index)
	return tool.commit()


## Volante de fierro: aro grueso, cubo y seis rayos, de cara a +Z.
static func _wheel_mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	var rim := TorusMesh.new()
	rim.inner_radius = 1.62
	rim.outer_radius = 2.0
	rim.rings = 28
	rim.ring_segments = 8
	tool.append_from(rim, 0, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3.ZERO))
	var hub := CylinderMesh.new()
	hub.top_radius = 0.34
	hub.bottom_radius = 0.42
	hub.height = 0.5
	hub.radial_segments = 14
	hub.rings = 1
	tool.append_from(hub, 0, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3.ZERO))
	var spoke := BoxMesh.new()
	spoke.size = Vector3(0.17, 1.45, 0.12)
	for index: int in 6:
		var turn := Basis(Vector3.BACK, TAU * index / 6.0)
		tool.append_from(spoke, 0, Transform3D(turn, turn.y * 1.0))
	return tool.commit()


## Mata de dieciocho hojas; `UV.y` es 0 en la raíz y 1 en la punta.
static func _tuft_mesh(rng: RandomNumberGenerator) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for _blade: int in 18:
		var way := Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU)
		var wide: Vector3 = way.cross(Vector3.UP) * 0.026
		var root: Vector3 = way * rng.randf_range(0.0, 0.12)
		var tip: Vector3 = root + way * rng.randf_range(0.15, 0.6) + (
				Vector3.UP * rng.randf_range(0.55, 1.0))
		for corner: Vector3 in [root - wide, root + wide, tip]:
			tool.set_normal(Vector3.UP)
			tool.set_uv(Vector2(0, 1.0 if corner == tip else 0.0))
			tool.add_vertex(corner)
	return tool.commit()


## Motas que flotan dentro de una caja de medio lado `half`.
static func _drift(amount: int, half: Vector3, tone: Color) -> CPUParticles3D:
	var dust := CPUParticles3D.new()
	dust.name = "Dust"
	dust.amount = amount
	dust.lifetime = 14.0
	dust.preprocess = 14.0
	dust.randomness = 1.0
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = half
	dust.direction = Vector3(0.6, 0.2, 0.4)
	dust.spread = 180.0
	dust.gravity = Vector3(0, -0.02, 0)
	dust.initial_velocity_min = 0.05
	dust.initial_velocity_max = 0.28
	dust.scale_amount_min = 0.4
	dust.color_ramp = _fade(Color(tone, 0.0), tone, Color(tone, 0.0))
	dust.mesh = FxKit.speck(0.055, null, true)
	dust.visibility_aabb = AABB(-half * 1.3, half * 2.6)
	return _quiet(dust)


static func _smoke() -> CPUParticles3D:
	var smoke := CPUParticles3D.new()
	smoke.name = "Smoke"
	smoke.position = Vector3(0, 37.5, -64)
	smoke.amount = 40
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
	grow.add_point(Vector2(1, 3.4))
	smoke.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.set_color(0, Color(0.50, 0.38, 0.30, 0.34))
	fade.set_color(1, Color(0.20, 0.25, 0.31, 0.0))
	smoke.color_ramp = fade
	smoke.mesh = FxKit.speck(4.4, FxKit.puff(), false)
	smoke.visibility_aabb = AABB(Vector3(-8, -2, -8), Vector3(26, 32, 16))
	return _quiet(smoke)


static func _sparks(at: Vector3) -> CPUParticles3D:
	var sparks := CPUParticles3D.new()
	sparks.position = at
	sparks.amount = 26
	sparks.lifetime = 2.6
	sparks.preprocess = 2.6
	sparks.randomness = 0.8
	sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	sparks.emission_sphere_radius = 1.6
	sparks.direction = Vector3.UP
	sparks.spread = 35.0
	sparks.gravity = Vector3(0.6, 1.2, 0.3)
	sparks.initial_velocity_min = 0.8
	sparks.initial_velocity_max = 3.4
	sparks.scale_amount_min = 0.4
	var fade := Gradient.new()
	fade.set_color(0, Color(3.2, 1.5, 0.45, 1.0))
	fade.set_color(1, Color(1.6, 0.25, 0.05, 0.0))
	sparks.color_ramp = fade
	sparks.mesh = FxKit.speck(0.09, null, true)
	return _quiet(sparks)


static func _fade(from: Color, middle: Color, to: Color) -> Gradient:
	var fade := Gradient.new()
	fade.set_color(0, from)
	fade.set_color(1, to)
	fade.add_point(0.5, middle)
	return fade
