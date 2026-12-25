class_name Radar
extends Control
## PUR-062: radar del HUD (docs/05). Casilla de 64×64 px de la rejilla del HUD (640×360)
## con un dial circular rotado con el rumbo del jugador: lo que tiene delante queda arriba.
## Rivales como puntos de su color (triángulo en el borde si están fuera de alcance), pickups
## como cruces, portal abierto en el color del jugador y frente de la Purga en rojo. Los
## portales de enlace encendidos son rombos del color de su enlace, distintos del círculo del
## portal de ascenso; fuera de alcance solo se marcan en el borde los de la sala del jugador.
## Solo lee el estado del juego: nunca lo modifica.

enum Kind { RUNNER, PICKUP, PORTAL, LINK }

## Lado de la casilla en la rejilla del HUD y escala entera de esa rejilla a 1280×720.
const BASE_SIDE_PX := 64.0
const HUD_SCALE := 2.0
## Con la tecla de radar mantenida (Tab / Back) la casilla se dibuja al doble.
const EXPANDED_MULT := 2.0
const MARGIN_PX := 16.0
## Fracción del medio lado que ocupa el dial; el resto es el marco de la casilla.
const DIAL_FRACTION := 0.9
const LETTER_SIZE: int = 15
const FRONT_STEPS := 24
const CIRCLE_STEPS := 48
const PANEL_COLOR := Color(0.03, 0.04, 0.06, 0.6)
const DIAL_COLOR := Color(0.02, 0.05, 0.04, 0.8)
const GRID_COLOR := Color(1.0, 1.0, 1.0, 0.14)
const OUTLINE_COLOR := Color(0.0, 0.0, 0.0, 0.85)
const PURGE_COLOR := Color(1.0, 0.15, 0.1)
const HEALTH_COLOR := Color(0.4, 1.0, 0.45)

var player: Runner
var portal: RoundPortal
var purge: PurgeField
var link_portals: Array[LinkPortal] = []
var expanded: bool = false


## Conversión pura de mundo a radar. `offset` es la posición del objeto relativa al jugador
## en el plano XZ del mundo (x, z) y `forward` el rumbo del jugador en ese mismo plano.
## Devuelve `position` (píxeles desde el centro del dial; -Y es «delante») y `clipped`
## (verdadero si estaba fuera de alcance y quedó recortado al borde).
static func world_to_radar(
	offset: Vector2, forward: Vector2, range_m: float, radius_px: float
) -> Dictionary:
	var heading: Vector2 = forward.normalized() if forward.length() > 0.001 else Vector2.UP
	# En Godot el avance es -Z y la derecha +X: la derecha del rumbo (fx, fz) es (-fz, fx).
	var right := Vector2(-heading.y, heading.x)
	var local := Vector2(offset.dot(right), -offset.dot(heading))
	var clipped: bool = local.length() > range_m
	if clipped:
		local = local.normalized() * range_m
	return {"position": local * (radius_px / maxf(range_m, 0.001)), "clipped": clipped}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_layout()
	UserSettings.changed.connect(func(key: StringName) -> void:
		if key == UserSettingsStore.HUD_SCALE:
			_layout())
	visible = should_show()


func _process(_delta: float) -> void:
	visible = should_show()
	if not visible:
		return
	var held: bool = player.last_input.radar
	if held != expanded:
		expanded = held
		_layout()
	queue_redraw()


func setup(
	runner: Runner, round_portal: RoundPortal = null, field: PurgeField = null,
	links: Array[LinkPortal] = [],
) -> void:
	player = runner
	portal = round_portal
	purge = field
	link_portals = links


## Visible solo si el jugador sigue en la arena y la cámara activa es la suya (no la de
## espectador de `--bots-preview`, la vista general ni el ascenso por el portal).
func should_show() -> bool:
	if not is_instance_valid(player) or not player.is_inside_tree() or player.stats == null:
		return false
	if player.health.destroyed or not player.is_in_group("runners"):
		return false
	var camera: Camera3D = player.get_viewport().get_camera_3d()
	return camera != null and player.is_ancestor_of(camera)


func range_m() -> float:
	return Balance.get_f("hud.radar_range_m")


func side_px() -> float:
	return BASE_SIDE_PX * HUD_SCALE * (EXPANDED_MULT if expanded else 1.0)


func dial_radius_px() -> float:
	return side_px() * 0.5 * DIAL_FRACTION


## Marcas del radar: diccionarios con `kind`, `position` (píxeles desde el centro del dial),
## `clipped` y `color`. Los pickups fuera de alcance no se listan; rivales y portal quedan
## recortados al borde.
func blips() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not is_instance_valid(player) or not player.is_inside_tree():
		return result
	for pickup: Pickup in get_tree().get_nodes_in_group("pickups"):
		if not pickup.available or not pickup.is_visible_in_tree():
			continue
		var mark: Dictionary = _mark(pickup.global_position)
		if not mark.clipped:
			result.append(_blip(Kind.PICKUP, mark, _pickup_color(pickup)))
	if portal != null and portal.is_inside_tree() and portal.eligible(player):
		result.append(_blip(Kind.PORTAL, _mark(portal.global_position), player.stats.color))
	for link: LinkPortal in link_portals:
		if not is_instance_valid(link) or not link.is_inside_tree() or not link.is_active():
			continue
		var mark: Dictionary = _mark(link.global_position)
		if not mark.clipped or _in_player_room(link):
			result.append(_blip(Kind.LINK, mark, link.color))
	for rival: Runner in get_tree().get_nodes_in_group("runners"):
		if rival == player or rival.health.destroyed or rival.health.cloaked:
			continue
		result.append(_blip(Kind.RUNNER, _mark(rival.global_position), rival.stats.color))
		result[-1].letter = RunnerLetters.letter_of(rival)
	return result


## Frentes de la Purga como polilíneas en el plano XZ del mundo; vacío fuera de la Purga.
func purge_fronts() -> Array[PackedVector2Array]:
	var result: Array[PackedVector2Array] = []
	if purge == null or not purge.is_inside_tree() or purge.radius <= 0.0:
		return result
	if purge.manager.state != RoundManager.State.PURGE:
		return result
	var origin := Vector2(purge.global_position.x, purge.global_position.z)
	var domain: DomainPurgeField = purge as DomainPurgeField
	if domain == null or domain.travel >= domain.max_travel():
		var ring := PackedVector2Array()
		for step: int in range(CIRCLE_STEPS + 1):
			ring.append(origin + Vector2.from_angle(TAU * step / CIRCLE_STEPS) * purge.radius)
		result.append(ring)
		return result
	for gate: int in domain.layout.GATES:
		if not domain.layout.is_gate_open(gate):
			continue
		var axis: Vector3 = domain.layout.GATES[gate]
		var center: Vector3 = axis * domain.front_along()
		var side: Vector3 = axis.cross(Vector3.UP) * domain.layout.room_half
		var line := PackedVector2Array()
		for step: int in range(FRONT_STEPS + 1):
			var point: Vector3 = center + side * (2.0 * step / FRONT_STEPS - 1.0)
			line.append(origin + Vector2(point.x, point.z))
		result.append(line)
	for ends: Array in domain.patio_lines():
		var line := PackedVector2Array()
		for step: int in range(FRONT_STEPS + 1):
			var point: Vector3 = (ends[0] as Vector3).lerp(ends[1], float(step) / FRONT_STEPS)
			line.append(origin + Vector2(point.x, point.z))
		result.append(line)
	return result


## Tramos de los frentes ya en píxeles del dial; solo la parte dentro del alcance.
func purge_segments() -> Array[PackedVector2Array]:
	var result: Array[PackedVector2Array] = []
	for line: PackedVector2Array in purge_fronts():
		var run := PackedVector2Array()
		for point: Vector2 in line:
			var mark: Dictionary = _mark(Vector3(point.x, 0.0, point.y))
			if not mark.clipped:
				run.append(mark.position)
				continue
			if run.size() > 1:
				result.append(run)
			run = PackedVector2Array()
		if run.size() > 1:
			result.append(run)
	return result


func _draw() -> void:
	if not should_show():
		return
	var center: Vector2 = size * 0.5
	var radius: float = dial_radius_px()
	var unit: float = side_px() / BASE_SIDE_PX
	var tint: Color = player.stats.color
	draw_rect(Rect2(Vector2.ZERO, size), PANEL_COLOR)
	draw_rect(Rect2(Vector2.ZERO, size), tint, false, unit)
	draw_circle(center, radius, DIAL_COLOR)
	draw_arc(center, radius * 0.5, 0.0, TAU, CIRCLE_STEPS, GRID_COLOR, 1.0)
	draw_line(center - Vector2(radius, 0), center + Vector2(radius, 0), GRID_COLOR, 1.0)
	draw_line(center - Vector2(0, radius), center + Vector2(0, radius), GRID_COLOR, 1.0)
	for run: PackedVector2Array in purge_segments():
		var shifted := PackedVector2Array()
		for point: Vector2 in run:
			shifted.append(center + point)
		draw_polyline(shifted, PURGE_COLOR, 1.5 * unit)
	for blip: Dictionary in blips():
		_draw_blip(center + blip.position, blip, unit)
	draw_arc(center, radius, 0.0, TAU, CIRCLE_STEPS, tint, unit)
	# El jugador: flecha fija en el centro apuntando arriba.
	_draw_triangle(center, Vector2.UP, 2.5 * unit, tint)


func _draw_blip(at: Vector2, blip: Dictionary, unit: float) -> void:
	var outward: Vector2 = (at - size * 0.5).normalized()
	match blip.kind:
		Kind.PICKUP:
			var arm: float = 1.5 * unit
			draw_line(at - Vector2(arm, 0), at + Vector2(arm, 0), blip.color, 0.75 * unit)
			draw_line(at - Vector2(0, arm), at + Vector2(0, arm), blip.color, 0.75 * unit)
		Kind.PORTAL:
			draw_arc(at, 2.5 * unit, 0.0, TAU, 16, OUTLINE_COLOR, 2.0 * unit)
			draw_arc(at, 2.5 * unit, 0.0, TAU, 16, blip.color, unit)
			if blip.clipped:
				_draw_triangle(at + outward * unit, outward, 1.5 * unit, blip.color)
		Kind.LINK:
			var reach: float = (2.0 if blip.clipped else 3.0) * unit
			_draw_diamond(at, reach + unit, OUTLINE_COLOR)
			_draw_diamond(at, reach, blip.color)
		Kind.RUNNER:
			if UserSettings.flag(UserSettingsStore.RUNNER_LETTERS):
				_draw_letter(at - outward * (LETTER_SIZE * 0.5 if blip.clipped else 0.0), blip)
			elif blip.clipped:
				_draw_triangle(at - outward * 2.0 * unit, outward, 3.0 * unit, OUTLINE_COLOR)
				_draw_triangle(at - outward * 2.0 * unit, outward, 2.25 * unit, blip.color)
			else:
				draw_circle(at, 2.25 * unit, OUTLINE_COLOR)
				draw_circle(at, 1.5 * unit, blip.color)


## Modo daltónico: la inicial del Runner en vez del punto o el triángulo de color.
func _draw_letter(at: Vector2, blip: Dictionary) -> void:
	var line: float = ThemeDB.fallback_font.get_height(LETTER_SIZE)
	HudDraw.text(self, at - Vector2(LETTER_SIZE, line * 0.5), blip.letter, LETTER_SIZE,
			blip.color, HORIZONTAL_ALIGNMENT_CENTER, LETTER_SIZE * 2.0)


## Triángulo centrado en `at` con la punta hacia `direction`.
func _draw_triangle(at: Vector2, direction: Vector2, reach: float, color: Color) -> void:
	var side: Vector2 = direction.orthogonal() * reach * 0.8
	draw_colored_polygon(PackedVector2Array([
		at + direction * reach, at - direction * reach * 0.7 + side,
		at - direction * reach * 0.7 - side,
	]), color)


func _draw_diamond(at: Vector2, reach: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([
		at + Vector2(0, -reach), at + Vector2(reach * 0.75, 0), at + Vector2(0, reach),
		at + Vector2(-reach * 0.75, 0),
	]), color)


## Un portal lejano solo interesa si está en la sala donde está el jugador.
func _in_player_room(link: LinkPortal) -> bool:
	return link.layout != null and link.layout.area_at(player.global_position) == link.room


func _layout() -> void:
	var side: float = side_px()
	offset_left = -MARGIN_PX - side
	offset_top = -MARGIN_PX - side
	offset_right = -MARGIN_PX
	offset_bottom = -MARGIN_PX
	HudDraw.scale_from_anchor(self)


func _mark(point: Vector3) -> Dictionary:
	var offset: Vector3 = point - player.global_position
	var forward: Vector3 = -player.global_basis.z
	return world_to_radar(
		Vector2(offset.x, offset.z), Vector2(forward.x, forward.z), range_m(), dial_radius_px())


func _blip(kind: Kind, mark: Dictionary, color: Color) -> Dictionary:
	return {"kind": kind, "position": mark.position, "clipped": mark.clipped, "color": color}


func _pickup_color(pickup: Pickup) -> Color:
	if pickup.kind == &"health_orb":
		return HEALTH_COLOR
	return Pickup.COLORS.get(pickup.weapon_id, Color.WHITE)
