class_name Pyre
extends Node3D
## PUR-023: explosión breve y pira de fuego sobre los restos durante `death.pyre_s`.
## Bola de fuego que se deshace, chispas y humo de golpe; después, llamas y una columna de humo.
## Solo la bola y las llamas cambian por código: el resto son partículas.

const EXPLOSION_S := 0.7
const FLAMES := 3

var remaining: float = 0.0
var _age: float = 0.0
var _flash: MeshInstance3D
var _ring: MeshInstance3D
var _light := OmniLight3D.new()
var _fire: ShaderMaterial = FxKit.shaded(FxKit.FIREBALL)
var _shock: ShaderMaterial = FxKit.shaded(FxKit.SHOCK, {&"tone": Color(1.0, 0.55, 0.2)})
var _flames: Array[MeshInstance3D] = []


func _ready() -> void:
	add_to_group("pyres")
	remaining = Balance.get_f("death.pyre_s")
	var sphere := SphereMesh.new()
	sphere.radial_segments = 32
	sphere.rings = 16
	_flash = FxKit.drawn(sphere, _fire, Vector3(0, 0.9, 0))
	add_child(_flash)
	var plane := PlaneMesh.new()
	plane.size = Vector2(2, 2)
	_ring = FxKit.drawn(plane, _shock, Vector3(0, 0.07, 0))
	add_child(_ring)
	for index: int in FLAMES:
		var quad := QuadMesh.new()
		quad.size = Vector2(1.9, 2.6) * (1.0 - 0.18 * index)
		quad.center_offset = Vector3(0, quad.size.y * 0.5 - 0.1, 0)
		var material: ShaderMaterial = FxKit.shaded(FxKit.FLAME,
				{&"seed": 0.37 * index, &"puff": FxKit.cloud_noise()})
		material.render_priority = 2
		var turn: float = TAU * index / FLAMES
		var flame: MeshInstance3D = FxKit.drawn(quad, material,
				Vector3(cos(turn), 0, sin(turn)) * 0.4)
		add_child(flame)
		_flames.append(flame)
	add_child(FxKit.embers(46, Color(1.0, 0.5, 0.12), 0.9, 11.0, true))
	var burst: CPUParticles3D = FxKit.smoke(14, Color(0.10, 0.09, 0.09, 0.75), 1.5, 3.2, true)
	burst.position.y = 1.0
	add_child(burst)
	var column: CPUParticles3D = FxKit.smoke(16, Color(0.09, 0.085, 0.085, 0.55), 2.2, 2.0)
	column.position.y = 1.6
	column.local_coords = true
	add_child(column)
	_light.light_color = Color(1.0, 0.55, 0.2)
	_light.omni_range = 11.0
	_light.position.y = 1.5
	add_child(_light)
	# El fuego se pinta encima de su humo.
	_fire.render_priority = 1
	_show_burst(0.0)


func _process(delta: float) -> void:
	tick(delta)


func tick(delta: float) -> void:
	if not is_finite(delta) or delta <= 0.0:
		return
	_age += delta
	remaining -= delta
	if remaining <= 0.0:
		queue_free()
		return
	var explosion: float = clampf(_age / EXPLOSION_S, 0.0, 1.0)
	_show_burst(explosion)
	var flicker: float = 0.85 + 0.15 * sin(_age * 23.0) * sin(_age * 7.0)
	var fade: float = clampf(remaining, 0.0, 1.0)
	for flame: MeshInstance3D in _flames:
		flame.visible = explosion > 0.25
		(flame.material_override as ShaderMaterial).set_shader_parameter(&"fade", fade)
	_light.light_energy = (2.5 * flicker + 9.0 * pow(1.0 - explosion, 2.0)) * fade


func _show_burst(explosion: float) -> void:
	_flash.visible = explosion < 1.0
	_ring.visible = explosion < 1.0
	# Crece de golpe y frena: eso es lo que da peso.
	var reach: float = 1.0 - pow(1.0 - explosion, 3.0)
	_flash.scale = Vector3.ONE * (0.8 + reach * 4.4)
	_flash.position.y = 0.9 + reach * 0.8
	_ring.scale = Vector3(1, 0, 1) * (0.5 + reach * 5.0) + Vector3.UP
	_fire.set_shader_parameter(&"age", explosion)
	_shock.set_shader_parameter(&"age", explosion)
