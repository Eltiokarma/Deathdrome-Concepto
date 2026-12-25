extends Node
## Plano de enlaces del Dominio 1: hub, conexiones y salas con sus estructuras elevadas, los
## portales de enlace (anillo 1↔2↔3↔4↔1), las secciones antigravedad con su placa y los
## pickups (armas, defensas y orbes de salud) y las torres de fusión con el radio de su
## explosión. Se dibuja con los datos del nivel
## (`PenalAltiplanoGreybox`, `DomainLinkPortals`, `DomainAntigrav` y
## `round.open_areas_by_round`): al mover un portal, una sección o un pickup basta regenerarlo.
##
##   godot --headless --path game --scene res://tools/domain_plan.tscn -- --out=/ruta/plano.svg
## Sin `--out` escribe `docs/dominios/img/01_penal_altiplano_enlaces.svg`, el que enlaza la
## ficha del dominio. `test_domain_plan.gd` falla si ese archivo ya no coincide con los datos.
##
## Retícula: lienzo de 1000 × 1406, márgenes de 40. La planta es un cuadro de 860 px centrado
## en (500, 550) para 760 m (los 720 m del nivel y 20 m de aire por lado), norte arriba.
## Debajo, una línea con la ronda que abre cada sala y la leyenda en dos columnas de 448 px
## y tres filas: portales y antigravedad, armas y orbes de salud, torres y estructuras.

const DEFAULT_OUT := "../docs/dominios/img/01_penal_altiplano_enlaces.svg"
const SIZE := Vector2(1000, 1406)
const MARGIN := 40.0
const PLAN_CENTER := Vector2(500, 550)
const PX_PER_M := 860.0 / 760.0
const CAPTION_Y := 1012.0
const LEGEND_Y := 1062.0
const LEGEND_COLUMN := 472.0
## Línea base del título de la segunda fila de la leyenda (la primera acaba en 1140).
const LEGEND_ROW_2_Y := 1188.0
## Línea base del título de la tercera fila (la segunda acaba en 1266).
const LEGEND_ROW_3_Y := 1314.0
const FONT := "DejaVu Sans, Verdana, sans-serif"
const BG := "#101c28"
const FLOOR := "#29455a"
const PATIO := "#33503f"
const WALL := "#8ab1ce"
const HUB := "#2f7f73"
const LEDGE := "#3f6f92"
const DECK := "#79acd0"
const SOLID := "#b9675b"
const TEXT := "#edf6fa"
const TEXT_SOFT := "#c3d8e5"
const LINK_WIDTH := 4.0
## Media diagonal del rombo de cada portal y radio de la placa, en píxeles del lienzo.
const PORTAL_MARK := 9.0
const BUTTON_MARK := 4.5
## Pickups: triángulo de radio PICKUP_MARK con la punta arriba (arma de ataque) o abajo
## (defensa) y cruz de brazo PICKUP_MARK (orbe de salud). Ninguna otra marca del plano es un
## triángulo o una cruz, y ni el ámbar ni este verde son el color de un enlace.
const PICKUP_MARK := 6.0
const CROSS_HALF_WIDTH := 2.0
const WEAPON_COLOR := "#ffc94d"
const HEALTH_COLOR := "#5ee08a"
## Torre de fusión: punto de radio TOWER_DOT y un aro con el radio real de la explosión. El
## rojo anaranjado no es el ámbar de las armas ni el color de un enlace, y ninguna otra
## marca es un aro.
const TOWER_DOT := 2.6
const TOWER_COLOR := "#ff6b3a"
const ATTACK_NAMES := {
	&"missile": "misil", &"shockwave": "onda de choque", &"ram": "embestida",
	&"drainer": "drenador", &"ion_whip": "látigo",
}
## Primer renglón del rótulo de cada enlace: metros desde el centro del hub, a lo ancho y
## a lo alto de la página: por fuera de la curva, que por dentro está el patio
## (test_domain_plan.gd mide la holgura).
const LINK_LABEL_M := Vector2(318.0, 338.0)
const ROOM_NUMBER_PX := 150.0
const ROOM_NUMBER_OPACITY := 0.3

var _greybox: PenalAltiplanoGreybox
var _svg: PackedStringArray = []
var _rounds: int = 0


func _ready() -> void:
	var out: String = default_path()
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.get_slice("=", 1)
	# El greybox fija sus medidas (radio del hub, largo de las conexiones, lado de las salas)
	# en su _ready, según la escala del nivel: tiene que entrar en el árbol antes de dibujar.
	var greybox := PenalAltiplanoGreybox.new()
	add_child(greybox)
	var svg: String = build(greybox)
	# Primero el dibujo: abrir para escribir vacía el archivo que hubiera.
	var file: FileAccess = null if svg.is_empty() else FileAccess.open(out, FileAccess.WRITE)
	if file == null:
		push_error("No se pudo dibujar o escribir %s" % out)
		get_tree().quit(1)
		return
	file.store_string(svg)
	file.close()
	print("Plano escrito en %s" % out)
	get_tree().quit()


## Ruta del plano versionado en la documentación.
static func default_path() -> String:
	return ProjectSettings.globalize_path("res://").path_join(DEFAULT_OUT).simplify_path()


## SVG completo del plano de `greybox`, que ya debe estar en el árbol. Recién creado tiene
## las cotas base (salas de 36 m) y solo en su _ready pasa a la escala del juego (216 m); las
## tablas de estructuras, portales y secciones están en metros de esa escala, así que con un
## greybox sin preparar el dibujo saldría con las salas encogidas sobre el hub.
## Devuelve "" si el greybox no está preparado o si Balance no trae las rondas (datos sin
## preparar con scripts/prepare_data.py): los rótulos dirían «desde la ronda 0».
func build(greybox: PenalAltiplanoGreybox) -> String:
	if greybox == null or not greybox.is_node_ready():
		return ""
	_rounds = Balance.get_a("round.open_areas_by_round").size()
	if _rounds == 0:
		return ""
	_greybox = greybox
	_svg.clear()
	_draw()
	_greybox = null
	return "\n".join(_svg) + "\n"


func _draw() -> void:
	_svg.append(
		'<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d"'
		% [SIZE.x, SIZE.y, SIZE.x, SIZE.y] + ' font-family="%s" role="img">' % FONT
	)
	_svg.append("<title>Penal Altiplano: plano de enlaces</title>")
	_svg.append(
		"<desc>Planta del Dominio 1 con el norte arriba: hub central, cuatro salas, los"
		+ " portales de enlace que las unen en anillo, las secciones antigravedad y cada"
		+ " arma, defensa, orbe de salud y torre de fusión en su sitio.</desc>"
	)
	_svg.append('<rect width="%d" height="%d" fill="%s"/>' % [SIZE.x, SIZE.y, BG])
	_text(Vector2(MARGIN, 66), 34, TEXT, "PENAL ALTIPLANO · plano de enlaces", "start", true)
	_text(
		Vector2(MARGIN, 100), 21, TEXT_SOFT,
		"Norte arriba. Los portales unen las salas en anillo, sin pasar por el hub."
	)
	_draw_floor()
	for gate: int in PenalAltiplanoGreybox.areas():
		_draw_room_interior(gate)
	for gate: int in PenalAltiplanoGreybox.areas():
		_draw_room_number(gate)
	# Las torres van bajo los pickups: su aro puede cruzar una marca sin taparla.
	for gate: int in PenalAltiplanoGreybox.areas():
		_draw_towers(gate)
	# Los pickups van bajo las secciones y sus placas: donde un orbe queda a 8 m de una placa
	# (sala 2), la placa se sigue viendo entera.
	for gate: int in PenalAltiplanoGreybox.areas():
		_draw_pickups(gate)
	for gate: int in PenalAltiplanoGreybox.GATES:
		_draw_antigrav(gate)
	for gate: int in PenalAltiplanoGreybox.GATES:
		_draw_link(gate)
	_draw_legend()
	_draw_pickup_legend()
	_draw_hazard_legend()
	_svg.append("</svg>")


## Suelos: hub, conexiones y salas.
func _draw_floor() -> void:
	var half_gate: float = PenalAltiplanoGreybox.GATE_WIDTH * 0.5
	var corridor_m: float = _greybox.corridor_end - _greybox.hub_radius
	var stroke: String = ' stroke="%s" stroke-width="1.5"' % WALL
	for gate: int in PenalAltiplanoGreybox.GATES:
		var a: Vector2 = _page(_greybox.corridor_point(gate, -half_gate, 0.0))
		var b: Vector2 = _page(_greybox.corridor_point(gate, half_gate, corridor_m))
		_rect(_spanning(a, b), FLOOR, stroke)
		_rect(_room_rect(gate, _room_box()), FLOOR, stroke + ' class="room"')
	for patio: int in DomainPatios.LAYOUTS:
		_rect(_room_rect(patio, _room_box(patio)), PATIO, stroke + ' class="patio"')
		# Las puertas, del suelo del patio: cortan el muro compartido.
		for room: int in DomainPatios.rooms_of(patio):
			var side: float = 1.0 if DomainPatios.beside(room, 1.0) == patio else -1.0
			var door: Array = DomainPatios.DOORS[room]
			_rect(_room_rect(room, [side * 107.0, side * 110.0, door[0], door[1]]), PATIO,
					' class="door"')
	var hub: Vector2 = _page(Vector2.ZERO)
	_svg.append(
		'<circle class="hub" cx="%.1f" cy="%.1f" r="%.1f" fill="%s"%s/>'
		% [hub.x, hub.y, _greybox.hub_radius * PX_PER_M, HUB, stroke]
	)
	_text(hub + Vector2(0, 8), 22, TEXT, "HUB", "middle", true)
	# Las armas de los puntos de aparición caben en 11 px de radio: se cuentan, no se dibujan.
	_text(hub + Vector2(0, 28), 13, TEXT_SOFT,
			"%d armas" % PenalAltiplanoGreybox.spawn_weapons().size(), "middle")
	_text(hub + Vector2(0, 43), 13, TEXT_SOFT, "al aparecer", "middle")


## Pasarelas y plataformas (+3 m), puentes, miradores (+6 m), muros, bloques y pilares.
func _draw_room_interior(gate: int) -> void:
	var layout: Dictionary = PenalAltiplanoGreybox.room_layout(gate)
	for ledge: Array in layout.get("ledges", []):
		_rect(_room_rect(gate, ledge), LEDGE)
	for slab: Array in layout.get("slabs", []):
		_rect(_room_rect(gate, slab), LEDGE, ' opacity="0.75"')
	for deck: Array in layout.get("decks", []):
		_rect(_room_rect(gate, deck), DECK)
	for block: Array in layout.get("blocks", []):
		_rect(_room_rect(gate, block), SOLID, ' opacity="0.85"')
	for pillar: Array in layout.get("pillars", []):
		var half: float = pillar[2]
		var box: Array = [pillar[0] - half, pillar[0] + half, pillar[1] - half, pillar[1] + half]
		_rect(_room_rect(gate, box), SOLID, ' opacity="0.85"')


## Número de la sala como marca de agua, encima de las estructuras para que no lo tapen.
func _draw_room_number(gate: int) -> void:
	# La línea base queda bajo el centro: el ojo de una cifra está a ~0.36 de su cuerpo.
	var center: Vector2 = _room_rect(gate, _room_box(gate)).get_center()
	var size: float = ROOM_NUMBER_PX * (0.6 if DomainPatios.is_patio(gate) else 1.0)
	var base: Vector2 = center + Vector2(0, size * 0.36)
	_text(
		base, size, TEXT, str(gate), "middle", true,
		' opacity="%.2f"' % ROOM_NUMBER_OPACITY
	)


func _draw_antigrav(gate: int) -> void:
	var violet: String = "#" + AntigravZone.COLOR.to_html(false)
	for section: Dictionary in DomainAntigrav.SECTIONS.get(gate, []):
		var extra: String = ' fill-opacity="0.4" stroke="%s" stroke-width="1.5"' % violet
		_rect(_room_rect(gate, section.rect), violet, extra + ' class="antigrav"')
		var button: Vector2 = _page(_greybox.room_point(section.button.x, section.button.y, gate))
		_svg.append(
			'<circle class="button" cx="%.1f" cy="%.1f" r="%.1f" fill="%s" stroke="%s"'
			% [button.x, button.y, BUTTON_MARK, TEXT, violet] + ' stroke-width="2"/>'
		)


## Pickups de la sala: cada arma, defensa y orbe de salud de sus reservas, en su posición.
## Las torres (T) son peligros del escenario, no pickups: las dibuja `_draw_towers`.
func _draw_pickups(gate: int) -> void:
	var reserves: Dictionary = PenalAltiplanoGreybox.room_layout(gate).reserves
	for id: String in reserves:
		var kind: StringName = pickup_kind(id, gate)
		if kind == &"":
			continue
		var spot: Vector3 = reserves[id]
		_pickup_mark(_page(_greybox.room_point(spot.x, spot.z, gate)), kind, true)


## Torres de fusión de la sala (reservas T): un punto en su sitio y un aro con el radio de
## la explosión a escala.
func _draw_towers(gate: int) -> void:
	var reserves: Dictionary = PenalAltiplanoGreybox.room_layout(gate).reserves
	for id: String in reserves:
		if is_tower(id):
			var spot: Vector3 = reserves[id]
			_tower_mark(_page(_greybox.room_point(spot.x, spot.z, gate)), true)


static func is_tower(id: String) -> bool:
	return id.begins_with("T")


## Radio del aro de una torre en píxeles del lienzo: el de su explosión, a escala.
static func tower_ring_px() -> float:
	return Balance.get_f("hazards.fusion_tower.radius_m") * PX_PER_M


## Tipo de marca de una reserva: &"attack", &"defense" o &"health"; &"" si no es un pickup.
static func pickup_kind(id: String, gate: int) -> StringName:
	if id.begins_with("H"):
		return &"health"
	if not id.begins_with("M"):
		return &""
	var weapon: StringName = PenalAltiplanoGreybox.reserve_weapon(id, gate)
	return &"defense" if DefenseKit.is_defense(weapon) else &"attack"


## Enlace de la sala `gate` con la siguiente: arco punteado por la esquina exterior, un rombo
## en cada portal y, dentro del arco, qué salas une y desde qué ronda está encendido.
func _draw_link(gate: int) -> void:
	var following: int = gate % PenalAltiplanoGreybox.GATES.size() + 1
	var color: String = "#" + DomainLinkPortals.LINK_COLORS[gate].to_html(false)
	var out: Vector2 = PenalAltiplanoGreybox.LINK_PORTALS[gate].next
	var back: Vector2 = PenalAltiplanoGreybox.LINK_PORTALS[following].prev
	var a: Vector2 = _greybox.room_point(out.x, out.y, gate)
	var b: Vector2 = _greybox.room_point(back.x, back.y, following)
	# De las dos esquinas que comparten una coordenada con cada portal, la más lejana al hub.
	var corner := Vector2(b.x, a.y)
	if Vector2(a.x, b.y).length() > corner.length():
		corner = Vector2(a.x, b.y)
	var path: String = (
		"M%.1f %.1f Q%.1f %.1f %.1f %.1f"
		% [_page(a).x, _page(a).y, _page(corner).x, _page(corner).y, _page(b).x, _page(b).y]
	)
	_svg.append(
		'<path d="%s" fill="none" stroke="%s" stroke-width="%.1f"/>'
		% [path, BG, LINK_WIDTH * 2.0]
	)
	_svg.append(
		'<path class="link" d="%s" fill="none" stroke="%s" stroke-width="%.1f"'
		% [path, color, LINK_WIDTH] + ' stroke-dasharray="12 8" stroke-linecap="round"/>'
	)
	for portal: Vector2 in [_page(a), _page(b)]:
		_diamond(portal, PORTAL_MARK, color, ' class="portal"')
	var label: Vector2 = _page(corner.sign() * LINK_LABEL_M)
	_text(label, 27, color, "%d ↔ %d" % [gate, following], "middle", true, _halo(27))
	_text(
		label + Vector2(0, 27), 19, color,
		"desde la ronda %d" % _first_round([gate, following]), "middle", false, _halo(19)
	)


func _draw_legend() -> void:
	var by_round: Dictionary = {}
	for gate: int in PenalAltiplanoGreybox.GATES:
		var opening: int = _first_round([gate])
		by_round[opening] = by_round.get(opening, []) + [str(gate)]
	var parts: PackedStringArray = []
	for opening: int in by_round:
		var rooms: Array = by_round[opening]
		var noun: String = "sala " if rooms.size() == 1 else "salas "
		parts.append("ronda %d: %s%s" % [opening, noun, " y ".join(PackedStringArray(rooms))])
	var caption: String = "Se abren por ronda · " + " · ".join(parts)
	_text(Vector2(MARGIN, CAPTION_Y - 10), 20, TEXT_SOFT, caption)
	_text(Vector2(MARGIN, CAPTION_Y + 14), 17, TEXT_SOFT,
			"En verde, los patios 5 a 8: cada uno se abre cuando están abiertas sus dos salas.")
	# Columna 1: portales. El símbolo ocupa 64 px y el texto empieza siempre en la misma x.
	# Va en el color de los muros: ningún enlace lo usa, así que no se lee como uno de ellos.
	var left := Vector2(MARGIN, LEGEND_Y)
	_svg.append(
		'<path d="M%.1f %.1f h46" stroke="%s" stroke-width="%.1f" stroke-dasharray="12 8"'
		% [left.x + 9, left.y - 8, WALL, LINK_WIDTH] + ' stroke-linecap="round"/>'
	)
	_diamond(left + Vector2(9, -8), PORTAL_MARK, WALL)
	_diamond(left + Vector2(55, -8), PORTAL_MARK, WALL)
	_legend_text(left + Vector2(76, 0), "Portal de enlace", [
		"Salta a la sala vecina. Solo está",
		"encendido con sus dos salas abiertas",
		"y se apaga durante la Purga.",
	])
	# Columna 2: antigravedad.
	var right := Vector2(MARGIN + LEGEND_COLUMN, LEGEND_Y)
	var violet: String = "#" + AntigravZone.COLOR.to_html(false)
	_rect(
		Rect2(right.x, right.y - 22, 64, 28), violet,
		' fill-opacity="0.4" stroke="%s" stroke-width="1.5"' % violet
	)
	_svg.append(
		'<circle cx="%.1f" cy="%.1f" r="%.1f" fill="%s" stroke="%s" stroke-width="2"/>'
		% [right.x + 12, right.y - 8, BUTTON_MARK, TEXT, violet]
	)
	_legend_text(right + Vector2(76, 0), "Sección antigravedad", [
		"Pisa la placa (punto blanco): %d s" % Balance.get_i("antigrav.active_s"),
		"con la gravedad al %d %%. Un salto" % roundi(Balance.get_f("antigrav.gravity_mult") * 100),
		"llega a los miradores de +6 m.",
	])


## Segunda fila de la leyenda: armas (columna 1) y orbes de salud (columna 2). El símbolo
## ocupa los mismos 64 px que en la primera fila, centrado en ellos.
func _draw_pickup_legend() -> void:
	var counts: Dictionary = {&"attack": 0, &"defense": 0, &"health": 0}
	var attacks: Array[String] = []
	for gate: int in PenalAltiplanoGreybox.areas():
		for id: String in PenalAltiplanoGreybox.room_layout(gate).reserves:
			var kind: StringName = pickup_kind(id, gate)
			if kind == &"":
				continue
			counts[kind] += 1
			var weapon: StringName = PenalAltiplanoGreybox.reserve_weapon(id, gate)
			if kind == &"attack" and not ATTACK_NAMES[weapon] in attacks:
				attacks.append(ATTACK_NAMES[weapon])
	var left := Vector2(MARGIN, LEGEND_ROW_2_Y)
	_pickup_mark(left + Vector2(16, -8), &"attack")
	_pickup_mark(left + Vector2(48, -8), &"defense")
	var lines: Array = [
		"Punta arriba: %d de ataque," % counts[&"attack"],
		"%s." % " u ".join(PackedStringArray(attacks)),
		"Punta abajo: %d defensas." % counts[&"defense"],
	]
	if attacks.size() > 2:
		# Con más de dos armas la lista no cabe en un renglón: se parte y la onda va abreviada.
		var last: String = attacks.pop_back()
		lines = [
			"Punta arriba: %d de ataque:" % counts[&"attack"],
			", ".join(PackedStringArray(attacks)).replace(" de choque", ""),
			"o %s. Punta abajo: %d defensas." % [last, counts[&"defense"]],
		]
	_legend_text(left + Vector2(76, 0), "Arma", lines)
	var right := Vector2(MARGIN + LEGEND_COLUMN, LEGEND_ROW_2_Y)
	_pickup_mark(right + Vector2(32, -8), &"health")
	_legend_text(right + Vector2(76, 0), "Orbe de salud", [
		"Hay %d. Repara %d de integridad" % [
				counts[&"health"], Balance.get_i("items.health_orb.heal")],
		"a un Runner dañado y reaparece",
		"a los %d s." % Balance.get_i("items.health_orb.respawn_s"),
	])


## Tercera fila de la leyenda: torres de fusión (columna 1) y estructuras (columna 2).
func _draw_hazard_legend() -> void:
	var towers: int = 0
	for gate: int in PenalAltiplanoGreybox.areas():
		for id: String in PenalAltiplanoGreybox.room_layout(gate).reserves:
			towers += int(is_tower(id))
	var left := Vector2(MARGIN, LEGEND_ROW_3_Y)
	_tower_mark(left + Vector2(32, -8))
	_legend_text(left + Vector2(76, 0), "Torre de fusión", [
		"Hay %d. Estalla al tocarla o al" % towers,
		"dispararle: hasta %d de daño en" % Balance.get_i("hazards.fusion_tower.damage_center"),
		"%d m (el aro). Recarga en %d s." % [
				Balance.get_i("hazards.fusion_tower.radius_m"),
				Balance.get_i("hazards.fusion_tower.recharge_s")],
	])
	var right := Vector2(MARGIN + LEGEND_COLUMN, LEGEND_ROW_3_Y)
	# Tres muestras de 18 px con 5 de hueco: los mismos 64 px de símbolo que las otras filas.
	_rect(Rect2(right.x, right.y - 16, 18, 16), LEDGE)
	_rect(Rect2(right.x + 23, right.y - 16, 18, 16), DECK)
	_rect(Rect2(right.x + 46, right.y - 16, 18, 16), SOLID, ' opacity="0.85"')
	_legend_text(right + Vector2(76, 0), "Estructuras", [
		"Azul: pasarelas y puentes, +%d m." % int(PenalAltiplanoGreybox.LARGE_LEDGE_HEIGHT),
		"Celeste: miradores, +%d m." % int(PenalAltiplanoGreybox.LARGE_DECK_HEIGHT),
		"Rojizo: muros, bloques y pilares.",
	])


func _legend_text(origin: Vector2, heading: String, lines: Array) -> void:
	_text(origin, 22, TEXT, heading, "start", true)
	for i: int in lines.size():
		_text(origin + Vector2(0, 28 + 25 * i), 19, TEXT_SOFT, lines[i])


## Primera ronda en la que todas las salas de `rooms` están abiertas.
func _first_round(rooms: Array) -> int:
	for round_index: int in range(1, _rounds + 1):
		var open: Array = GateController.open_areas(round_index)
		if rooms.all(func(room: int) -> bool: return room in open):
			return round_index
	return _rounds


func _page(world: Vector2) -> Vector2:
	return PLAN_CENTER + world * PX_PER_M


## Caja local [u0, u1, d0, d1] de una sala entera.
func _room_box(area: int = 1) -> Array:
	if DomainPatios.is_patio(area):
		return [-DomainPatios.HALF, DomainPatios.HALF, 0.0, DomainPatios.SIZE]
	return [-_greybox.room_half, _greybox.room_half, 0.0, _greybox.room_half * 2.0]


## Rectángulo en el lienzo de una caja local de sala [u0, u1, d0, d1, …].
func _room_rect(gate: int, box: Array) -> Rect2:
	var a: Vector2 = _page(_greybox.room_point(box[0], box[2], gate))
	var b: Vector2 = _page(_greybox.room_point(box[1], box[3], gate))
	return _spanning(a, b)


func _spanning(a: Vector2, b: Vector2) -> Rect2:
	return Rect2(Vector2(minf(a.x, b.x), minf(a.y, b.y)), (b - a).abs())


func _rect(rect: Rect2, fill: String, extra: String = "") -> void:
	_svg.append(
		'<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" fill="%s"%s/>'
		% [rect.position.x, rect.position.y, rect.size.x, rect.size.y, fill, extra]
	)


func _diamond(center: Vector2, reach: float, fill: String, extra: String = "") -> void:
	_svg.append(
		'<path d="M%.1f %.1f l%.1f %.1f l%.1f %.1f l%.1f %.1f Z" fill="%s" stroke="%s"'
		% [center.x, center.y - reach, reach, reach, -reach, reach, -reach, -reach, fill, BG]
		+ ' stroke-width="2" stroke-linejoin="round"%s/>' % extra
	)


## Marca de un pickup centrada en `center`. `on_plan` le pone la clase que cuentan las pruebas.
func _pickup_mark(center: Vector2, kind: StringName, on_plan: bool = false) -> void:
	var extra: String = ' class="pickup-%s"' % kind if on_plan else ""
	var r: float = PICKUP_MARK
	var w: float = CROSS_HALF_WIDTH
	var steps: Array = []
	var fill: String = WEAPON_COLOR
	if kind == &"health":
		fill = HEALTH_COLOR
		var arm: float = r - w
		steps = [
			Vector2(-w, -r), Vector2(2 * w, 0), Vector2(0, arm), Vector2(arm, 0),
			Vector2(0, 2 * w), Vector2(-arm, 0), Vector2(0, arm), Vector2(-2 * w, 0),
			Vector2(0, -arm), Vector2(-arm, 0), Vector2(0, -2 * w), Vector2(arm, 0),
		]
	else:
		# Triángulo equilátero inscrito en un círculo de radio r, con la punta en `flip`.
		var flip: float = 1.0 if kind == &"defense" else -1.0
		var side: Vector2 = Vector2(sqrt(3.0) * 0.5, -1.5 * flip) * r
		steps = [Vector2(0, flip * r), side, Vector2(-2.0 * side.x, 0)]
	var path: String = "M%.1f %.1f" % [center.x + steps[0].x, center.y + steps[0].y]
	for index: int in range(1, steps.size()):
		path += " l%.1f %.1f" % [steps[index].x, steps[index].y]
	_svg.append(
		'<path d="%s Z" fill="%s" stroke="%s" stroke-width="1.5" stroke-linejoin="round"%s/>'
		% [path, fill, BG, extra]
	)


## Marca de una torre centrada en `center`: aro con el radio de la explosión y punto central.
## `on_plan` le pone al aro la clase que cuentan las pruebas.
func _tower_mark(center: Vector2, on_plan: bool = false) -> void:
	var extra: String = ' class="tower"' if on_plan else ""
	_svg.append(
		'<circle cx="%.1f" cy="%.1f" r="%.1f" fill="%s" fill-opacity="0.16" stroke="%s"'
		% [center.x, center.y, tower_ring_px(), TOWER_COLOR, TOWER_COLOR]
		+ ' stroke-width="1.5"%s/>' % extra
	)
	_svg.append(
		'<circle cx="%.1f" cy="%.1f" r="%.1f" fill="%s" stroke="%s" stroke-width="1"/>'
		% [center.x, center.y, TOWER_DOT, TOWER_COLOR, BG]
	)


## Contorno del color del fondo, de un cuarto del cuerpo, para leer el rótulo sobre cualquier
## cosa que quede debajo.
func _halo(size: float) -> String:
	return (
		' paint-order="stroke" stroke="%s" stroke-width="%.1f" stroke-linejoin="round"'
		% [BG, size / 4.0]
	)


func _text(
	at: Vector2, size: float, fill: String, content: String, anchor: String = "start",
	bold: bool = false, extra: String = ""
) -> void:
	var weight: String = ' font-weight="bold"' if bold else ""
	_svg.append(
		'<text x="%.1f" y="%.1f" font-size="%.0f" fill="%s" text-anchor="%s"%s%s>%s</text>'
		% [at.x, at.y, size, fill, anchor, weight, extra, content.xml_escape()]
	)
