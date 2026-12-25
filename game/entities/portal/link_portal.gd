class_name LinkPortal
extends Node3D
## Portal de enlace: teletransporta Runners a su pareja en otra sala. No es el portal de
## ascenso (RoundPortal). Mira hacia −Z local: por ahí salen quienes llegan desde la pareja.
##
## Reglas:
## - Solo Runners vivos del grupo "runners". El piloto a pie y los proyectiles no pasan: el
##   aro no tiene colisión y lo atraviesan sin efecto.
## - Activo solo si las dos salas del enlace tienen la compuerta abierta: nadie entra así en
##   una sala cerrada.
## - Apagado mientras dura la Purga: los frentes barren todas las
##   salas a la vez desde el fondo, donde están los portales, y un salto dejaría al Runner
##   delante o detrás de un frente sin haberlo recorrido.
## - Tras un salto el Runner no puede usar ningún portal durante `link_portals.cooldown_s`.
## - Si los puestos de salida de la pareja están ocupados por otros Runners, no hay salto.

## Puestos de salida en fila por delante de la pareja, separados `exit_clear_m`.
const EXIT_SLOTS := 3
const OFF_COLOR := Color(0.24, 0.26, 0.3)
const TUBE_M := 0.35
const RING_STEPS: int = 64
const TUBE_STEPS: int = 12
const LABEL_GAP_M := 1.6
const LIGHT_ENERGY := 4.0
const LIGHT_RANGE_M := 18.0

## Sala donde está el portal y sala a la que lleva.
var room: int = 0
var target_room: int = 0
var partner: LinkPortal
var color := Color(0.2, 0.9, 1.0)
## Nivel con `is_gate_open(gate)`; sin nivel solo mandan la pareja y la Purga.
var layout: Node
var manager: RoundManager
## Segundos de enfriamiento por Runner (id de instancia); compartido por toda la red.
var cooldowns: Dictionary = {}
var _lit: bool = false
var _material := StandardMaterial3D.new()
var _veil_material := StandardMaterial3D.new()
var _veil: MeshInstance3D
var _label: Label3D
var _light: OmniLight3D


func _ready() -> void:
	add_to_group(&"link_portals")
	_build_visual()
	_apply_state(is_active())


func _process(_delta: float) -> void:
	var lit: bool = is_active()
	if lit != _lit:
		_apply_state(lit)


## Une dos portales como pareja y les da el mismo registro de enfriamientos.
static func link(a: LinkPortal, b: LinkPortal) -> void:
	a.partner = b
	b.partner = a
	b.cooldowns = a.cooldowns


## Descuenta `delta` de los enfriamientos; lo llama una vez por fotograma quien tenga la red.
static func cool(table: Dictionary, delta: float) -> void:
	for id: int in table.keys():
		table[id] -= delta
		if table[id] <= 0.0:
			table.erase(id)


func is_active() -> bool:
	if not is_instance_valid(partner):
		return false
	if is_instance_valid(manager) and manager.state == RoundManager.State.PURGE:
		return false
	return layout == null or (layout.is_gate_open(room) and layout.is_gate_open(target_room))


## Dirección horizontal de salida.
func normal() -> Vector3:
	var forward: Vector3 = -global_basis.z
	return Vector3(forward.x, 0.0, forward.z).normalized()


func exit_yaw() -> float:
	var forward: Vector3 = normal()
	return atan2(-forward.x, -forward.z)


## Puesto de salida `slot` (0 = el más cercano al aro), a ras de suelo.
func exit_point(slot: int = 0) -> Vector3:
	return global_position + normal() * (Balance.get_f("link_portals.exit_offset_m")
			+ slot * Balance.get_f("link_portals.exit_clear_m"))


## Cilindro de entrada: radio y altura de `link_portals`.
func contains(point: Vector3) -> bool:
	var local: Vector3 = point - global_position
	var radius: float = Balance.get_f("link_portals.radius_m")
	return Vector2(local.x, local.z).length_squared() <= radius * radius and (
			local.y >= -0.5 and local.y <= Balance.get_f("link_portals.height_m"))


func cooldown_left(runner: Runner) -> float:
	return cooldowns.get(runner.get_instance_id(), 0.0)


func accepts(runner: Runner) -> bool:
	return is_active() and is_instance_valid(runner) and runner.is_in_group("runners") and (
			not runner.health.destroyed and cooldown_left(runner) <= 0.0
			and contains(runner.global_position))


## Teletransporta a cada Runner que esté dentro y pueda saltar.
func scan(runners: Array) -> void:
	if not is_active():
		return
	for node: Node in runners:
		var runner: Runner = node as Runner
		if runner != null and accepts(runner):
			teleport(runner)


## Lleva al Runner al primer puesto libre de la pareja, mirando hacia fuera y con su rapidez
## (como mínimo `min_exit_speed_mps`). Falso si no hay puesto libre: el Runner sigue donde está.
func teleport(runner: Runner) -> bool:
	if not accepts(runner):
		return false
	var slot: int = partner.free_exit_slot(runner)
	if slot < 0:
		return false
	var spot: Vector3 = partner.exit_point(slot)
	# Quien entra saltando sale a la misma altura sobre el suelo.
	spot.y += clampf(runner.global_position.y - global_position.y, 0.1,
			Balance.get_f("link_portals.height_m"))
	var planar := Vector2(runner.velocity.x, runner.velocity.z)
	var speed: float = maxf(planar.length(), Balance.get_f("link_portals.min_exit_speed_mps"))
	runner.teleport_to(spot, partner.exit_yaw(), speed)
	cooldowns[runner.get_instance_id()] = Balance.get_f("link_portals.cooldown_s")
	EventBus.runner_teleported.emit(runner, room, target_room)
	return true


## Primer puesto de salida sin otro Runner a menos de `exit_clear_m`; −1 si no hay.
func free_exit_slot(arriving: Runner) -> int:
	var clear: float = Balance.get_f("link_portals.exit_clear_m")
	for slot: int in range(EXIT_SLOTS):
		var spot: Vector3 = exit_point(slot)
		var free: bool = true
		for other: Runner in get_tree().get_nodes_in_group("runners"):
			if other != arriving and not other.health.destroyed and (
					other.global_position.distance_to(spot) < clear):
				free = false
				break
		if free:
			return slot
	return -1


func label_text() -> String:
	return "→ SALA %d" % target_room


func _build_visual() -> void:
	var radius: float = Balance.get_f("link_portals.radius_m")
	for material: StandardMaterial3D in [_material, _veil_material]:
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_veil_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_veil_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	# Aro vertical apoyado en el suelo y aro tumbado que marca el cilindro de entrada.
	# Van en una sola malla: comparten material y se dibujan de una vez.
	var tool := SurfaceTool.new()
	tool.append_from(_torus(radius, TUBE_M), 0, Transform3D(
			Basis(Vector3.RIGHT, PI / 2.0), Vector3.UP * radius))
	tool.append_from(_torus(radius, TUBE_M * 0.5), 0, Transform3D(
			Basis.from_scale(Vector3(1.0, 0.2, 1.0)), Vector3.UP * 0.04))
	var ring := MeshInstance3D.new()
	ring.name = "Ring"
	ring.mesh = tool.commit()
	ring.material_override = _material
	add_child(ring)
	_veil = MeshInstance3D.new()
	_veil.name = "Veil"
	var disc := CylinderMesh.new()
	disc.top_radius = radius - TUBE_M
	disc.bottom_radius = radius - TUBE_M
	disc.height = 0.05
	_veil.mesh = disc
	_veil.material_override = _veil_material
	_veil.rotation.x = PI / 2.0
	_veil.position.y = radius
	add_child(_veil)
	_label = Label3D.new()
	_label.name = "Label"
	_label.font_size = 160
	_label.pixel_size = 0.02
	_label.outline_size = 24
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.position.y = 2.0 * radius + LABEL_GAP_M
	add_child(_label)
	_light = OmniLight3D.new()
	_light.name = "Light"
	_light.light_energy = LIGHT_ENERGY
	_light.omni_range = LIGHT_RANGE_M
	_light.position = Vector3(0, radius, -1.0)
	add_child(_light)


func _torus(radius: float, tube: float) -> TorusMesh:
	var torus := TorusMesh.new()
	torus.inner_radius = radius - tube
	torus.outer_radius = radius
	torus.rings = RING_STEPS
	torus.ring_segments = TUBE_STEPS
	return torus


func _apply_state(lit: bool) -> void:
	_lit = lit
	_material.albedo_color = color if lit else OFF_COLOR
	_veil_material.albedo_color = Color(color.r, color.g, color.b, 0.4)
	_veil.visible = lit
	_light.visible = lit
	_light.light_color = color
	_label.text = label_text() if lit else "SALA %d · APAGADO" % target_room
	_label.modulate = color if lit else OFF_COLOR.lightened(0.3)
