class_name FxKit
extends RefCounted
## Piezas comunes de los efectos: humo, chispas y materiales. Todo es dibujo: nada de aquí
## choca, hace daño ni mide tiempo de juego.

const WAVE := preload("res://entities/fx/blast_wave.gdshader")
const SHOCK := preload("res://entities/fx/shock_ring.gdshader")
const FIREBALL := preload("res://entities/fx/fireball.gdshader")
const FLAME := preload("res://entities/fx/flame.gdshader")
const PLASMA := preload("res://entities/fx/plasma.gdshader")
const BOLT := preload("res://entities/fx/bolt.gdshader")
const VEIL := preload("res://entities/fx/veil.gdshader")
const WALL := preload("res://entities/fx/energy_wall.gdshader")
const SMOKE := preload("res://entities/fx/smoke.gdshader")
const CHARGE := preload("res://entities/fx/charge_ring.gdshader")
const PUFF_PX: int = 128

static var _puff: Texture2D
static var _cloud: Texture2D


static func shaded(shader: Shader, values: Dictionary = {}) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = shader
	for key: StringName in values:
		material.set_shader_parameter(key, values[key])
	return material


static func drawn(mesh: Mesh, material: Material, at: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position = at
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


## Mota que mira siempre a la cámara. Con `add` suma luz; sin él, tapa (humo).
static func speck(size: float, texture: Texture2D, add: bool) -> QuadMesh:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = (BaseMaterial3D.BLEND_MODE_ADD if add else BaseMaterial3D.BLEND_MODE_MIX)
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.vertex_color_use_as_albedo = true
	material.albedo_texture = texture
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	quad.material = material
	return quad


## Chispas que saltan y caen. `once` = un solo golpe, para explosiones.
static func embers(count: int, tint: Color, life: float, speed: float,
		once: bool = false) -> CPUParticles3D:
	var sparks: CPUParticles3D = _spray(count, life, once)
	sparks.direction = Vector3.UP
	sparks.spread = 75.0
	sparks.initial_velocity_min = speed * 0.35
	sparks.initial_velocity_max = speed
	sparks.gravity = Vector3(0, -9.0, 0)
	sparks.scale_amount_min = 0.4
	sparks.color_ramp = _fade([Color(1, 1, 0.85), tint, Color(tint.darkened(0.5), 0.0)])
	sparks.mesh = speck(0.16, puff(), true)
	return sparks


## Humo que sube, crece y se aclara.
static func smoke(count: int, tint: Color, life: float, size: float,
		once: bool = false) -> CPUParticles3D:
	var cloud: CPUParticles3D = _spray(count, life, once)
	cloud.direction = Vector3.UP
	cloud.spread = 35.0
	cloud.initial_velocity_min = 0.8
	cloud.initial_velocity_max = 2.4
	cloud.gravity = Vector3(0, 0.6, 0)
	cloud.angle_max = 360.0
	cloud.angular_velocity_max = 25.0
	cloud.scale_amount_min = 0.7
	cloud.scale_amount_max = 1.3
	var growth := Curve.new()
	growth.add_point(Vector2(0, 0.35))
	growth.add_point(Vector2(1, 1.0))
	cloud.scale_amount_curve = growth
	cloud.color_ramp = _fade([Color(tint, 0.0), tint, Color(tint, 0.0)])
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	quad.material = shaded(SMOKE, {&"puff": puff()})
	cloud.mesh = quad
	return cloud


## Estela de un proyectil: fuego que se apaga y, si quema, humo detrás.
static func trail(carrier: Node3D, tint: Color, from: Vector3, burns: bool = true) -> void:
	var fire: CPUParticles3D = _spray(26, 0.22, false)
	fire.position = from
	fire.initial_velocity_max = 0.6
	fire.spread = 180.0
	fire.gravity = Vector3.ZERO
	fire.color_ramp = _fade([Color(1, 1, 0.9), tint, Color(tint, 0.0)])
	fire.mesh = speck(0.5, puff(), true)
	carrier.add_child(fire)
	if burns:
		var cloud: CPUParticles3D = smoke(18, Color(0.42, 0.42, 0.45, 0.35), 0.6, 0.8)
		cloud.position = from
		carrier.add_child(cloud)


## Bocanada blanda, para humo y chispas.
static func puff() -> Texture2D:
	if _puff == null:
		var noise := FastNoiseLite.new()
		noise.seed = 7
		noise.frequency = 0.035
		var image := Image.create_empty(PUFF_PX, PUFF_PX, true, Image.FORMAT_RGBA8)
		for y: int in PUFF_PX:
			for x: int in PUFF_PX:
				var far: float = Vector2(x - 63.5, y - 63.5).length() / 63.5
				var body: float = smoothstep(1.0, 0.1, far + noise.get_noise_2d(x, y) * 0.55)
				var tone: float = 0.8 + 0.2 * noise.get_noise_2d(x + 300, y)
				image.set_pixel(x, y, Color(tone, tone, tone, body * smoothstep(1.0, 0.8, far)))
		image.generate_mipmaps()
		_puff = ImageTexture.create_from_image(image)
	return _puff


## Ruido que se repite sin costura, para fuego y ondas.
static func cloud_noise() -> Texture2D:
	if _cloud == null:
		var noise := FastNoiseLite.new()
		noise.seed = 11
		noise.frequency = 0.03
		noise.fractal_octaves = 4
		var image: Image = noise.get_seamless_image(PUFF_PX, PUFF_PX)
		image.generate_mipmaps()
		_cloud = ImageTexture.create_from_image(image)
	return _cloud


static func _spray(count: int, life: float, once: bool) -> CPUParticles3D:
	var spray := CPUParticles3D.new()
	spray.amount = count
	spray.lifetime = life
	spray.one_shot = once
	spray.explosiveness = 0.95 if once else 0.0
	spray.randomness = 0.6
	# Un golpe no viaja: en coordenadas propias da igual dónde se coloque después de crearlo.
	spray.local_coords = once
	spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spray.visibility_aabb = AABB(Vector3.ONE * -12.0, Vector3.ONE * 24.0)
	return spray


static func _fade(colors: Array[Color]) -> Gradient:
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray(colors)
	var offsets := PackedFloat32Array()
	for index: int in colors.size():
		offsets.append(float(index) / (colors.size() - 1))
	offsets[1] = 0.3
	ramp.offsets = offsets
	return ramp
