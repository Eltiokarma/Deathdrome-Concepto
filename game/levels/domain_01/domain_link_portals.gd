class_name DomainLinkPortals
extends Node3D
## Red de portales de enlace del dominio: construye las parejas a partir de
## `PenalAltiplanoGreybox.LINK_PORTALS` (anillo 1↔2↔3↔4↔1), las hace funcionar cada
## fotograma de física y mantiene un enlace de navegación por pareja para los bots,
## habilitado solo mientras el portal está activo.

## Color de cada enlace, por la sala de la que sale hacia la siguiente. Ninguno repite un
## color que ya signifique otra cosa en el nivel: violeta es antigravedad, mostaza las
## rampas, naranja las rampas de salto y rojo las compuertas cerradas y la Purga.
const LINK_COLORS := {
	1: Color(0.15, 0.9, 1.0), 2: Color(1.0, 0.3, 0.85),
	3: Color(0.6, 1.0, 0.2), 4: Color(0.96, 0.97, 1.0),
}

var portals: Array[LinkPortal] = []
var teleports: int = 0
var _cooldowns: Dictionary = {}
var _layout: PenalAltiplanoGreybox
## Parejas [portal de la sala g hacia g+1, portal de la sala g+1 hacia g].
var _pairs: Array = []
var _nav_map := RID()
var _navigation: DomainNavigation
var _nav_links: Array[RID] = []
var _nav_enabled: Array[bool] = []


## Crea la red bajo `parent`. Sin salas a escala oficial no hay portales.
static func build(
	parent: Node, layout: PenalAltiplanoGreybox, manager: RoundManager = null,
) -> DomainLinkPortals:
	var network := DomainLinkPortals.new()
	network.name = "LinkPortals"
	network.process_mode = Node.PROCESS_MODE_PAUSABLE
	parent.add_child(network)
	network.setup(layout, manager)
	return network


func setup(layout: PenalAltiplanoGreybox, manager: RoundManager = null) -> void:
	_layout = layout
	if not layout.is_large():
		return
	var count: int = PenalAltiplanoGreybox.GATES.size()
	for gate: int in PenalAltiplanoGreybox.GATES:
		var following: int = gate % count + 1
		var out := _make(gate, following, &"next", LINK_COLORS[gate], manager)
		var back := _make(following, gate, &"prev", LINK_COLORS[gate], manager)
		LinkPortal.link(out, back)
		out.cooldowns = _cooldowns
		back.cooldowns = _cooldowns
		_pairs.append([out, back])
	EventBus.runner_teleported.connect(_on_teleported)


func _exit_tree() -> void:
	_free_links()


func _physics_process(delta: float) -> void:
	tick(delta)


func tick(delta: float) -> void:
	if get_tree().paused or not is_finite(delta) or delta < 0.0:
		return
	LinkPortal.cool(_cooldowns, delta)
	var runners: Array[Node] = get_tree().get_nodes_in_group("runners")
	for portal: LinkPortal in portals:
		portal.scan(runners)
	sync_navigation()


## Portal de la sala `room` que lleva a `target_room`; null si ese enlace no existe.
func portal(room: int, target_room: int) -> LinkPortal:
	for candidate: LinkPortal in portals:
		if candidate.room == room and candidate.target_room == target_room:
			return candidate
	return null


## Un enlace de navegación bidireccional por pareja en el mapa horneado del dominio, con
## coste fijo `link_portals.nav_cost_m`; se rehace si el mapa cambia (nuevo horneado).
func sync_navigation() -> void:
	var navigation: DomainNavigation = null
	for node: Node in get_tree().get_nodes_in_group(DomainNavigation.GROUP):
		var candidate := node as DomainNavigation
		if candidate != null and candidate.is_ready():
			navigation = candidate
			break
	if navigation == null:
		return
	if navigation.get_map() != _nav_map:
		_free_links()
		_nav_map = navigation.get_map()
		_navigation = navigation
		for pair: Array in _pairs:
			_nav_links.append(_make_link(pair[0], pair[1]))
			_nav_enabled.append(false)
	var changed: bool = false
	for index: int in range(_pairs.size()):
		var enabled: bool = (_pairs[index][0] as LinkPortal).is_active()
		if enabled != _nav_enabled[index]:
			_nav_enabled[index] = enabled
			NavigationServer3D.link_set_enabled(_nav_links[index], enabled)
			changed = true
	if changed:
		NavigationServer3D.map_force_update(_nav_map)


func _make(
	room: int, target_room: int, side: StringName, tint: Color, manager: RoundManager,
) -> LinkPortal:
	var local: Vector2 = PenalAltiplanoGreybox.LINK_PORTALS[room][side]
	var flat: Vector2 = _layout.room_point(local.x, local.y, room)
	# Mira hacia el eje de su sala: de espaldas al muro lateral.
	var inward: Vector3 = PenalAltiplanoGreybox.GATES[room].cross(Vector3.UP) * -signf(local.x)
	var portal_node := LinkPortal.new()
	portal_node.name = "Link%dTo%d" % [room, target_room]
	portal_node.room = room
	portal_node.target_room = target_room
	portal_node.color = tint
	portal_node.layout = _layout
	portal_node.manager = manager
	add_child(portal_node)
	portal_node.global_position = _layout.to_global(Vector3(flat.x, 0.0, flat.y))
	portal_node.rotation.y = atan2(-inward.x, -inward.z)
	portals.append(portal_node)
	return portal_node


## La malla deja un hueco alrededor de cada boca (DomainNavigation), así que el enlace va de
## un puesto de salida al otro, delante de los aros, y la navegación guarda el centro de cada
## boca para llevar hasta dentro a quien lo tome.
func _make_link(a: LinkPortal, b: LinkPortal) -> RID:
	var link: RID = NavigationServer3D.link_create()
	var start: Vector3 = a.exit_point()
	var end: Vector3 = b.exit_point()
	NavigationServer3D.link_set_map(link, _nav_map)
	NavigationServer3D.link_set_bidirectional(link, true)
	NavigationServer3D.link_set_start_position(link, start)
	NavigationServer3D.link_set_end_position(link, end)
	var length: float = maxf(1.0, start.distance_to(end))
	NavigationServer3D.link_set_travel_cost(link,
			Balance.get_f("link_portals.nav_cost_m") / length)
	NavigationServer3D.link_set_enabled(link, false)
	_navigation.set_link_mouths(link, a.global_position, b.global_position)
	return link


func _free_links() -> void:
	for link: RID in _nav_links:
		if is_instance_valid(_navigation):
			_navigation.forget_link(link)
		NavigationServer3D.free_rid(link)
	_nav_links.clear()
	_nav_enabled.clear()
	_nav_map = RID()
	_navigation = null


## Avisa a la navegación de por qué enlace saltó `runner` (memoria de salto de los bots).
func _remember_jump(runner: Runner, from_room: int, to_room: int) -> void:
	if not is_instance_valid(_navigation):
		return
	for index: int in range(mini(_pairs.size(), _nav_links.size())):
		var out: LinkPortal = _pairs[index][0]
		if (out.room == from_room and out.target_room == to_room) or (
				out.room == to_room and out.target_room == from_room):
			_navigation.remember_jump(runner, _nav_links[index])
			return


## Cada salto se apunta en la memoria de salto. `--link-portals-log` lo imprime con su segundo
## de partida: sirve para contar cruces en partidas de bots y ver si un bot vuelve enseguida
## por donde vino.
func _on_teleported(runner: Runner, from_room: int, to_room: int) -> void:
	teleports += 1
	_remember_jump(runner, from_room, to_room)
	if "--link-portals-log" in OS.get_cmdline_user_args():
		var seconds: float = Engine.get_physics_frames() / float(Engine.physics_ticks_per_second)
		print("LINK %d t=%.1f %s %d→%d" % [teleports, seconds, runner.name, from_room, to_room])
