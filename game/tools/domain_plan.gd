extends Node
## Plano de enlaces del Dominio 1: hub, conexiones y salas con sus estructuras elevadas, los
## portales de enlace (anillo 1↔2↔3↔4↔1) y las secciones antigravedad con su placa. Se dibuja
## con los datos del nivel (`PenalAltiplanoGreybox`, `DomainLinkPortals`, `DomainAntigrav` y
## `round.open_areas_by_round`): al mover un portal o una sección basta regenerarlo.
##
##   godot --headless --path game --scene res://tools/domain_plan.tscn -- --out=/ruta/plano.svg
## Sin `--out` escribe `docs/dominios/img/01_penal_altiplano_enlaces.svg`, el que enlaza la
## ficha del dominio. `test_domain_plan.gd` falla si ese archivo ya no coincide con los datos.
##
## Retícula: lienzo de 1000 × 1180, márgenes de 40. La planta es un cuadro de 860 px centrado
## en (500, 550) para 760 m (los 720 m del nivel y 20 m de aire por lado), norte arriba.
## Debajo, una línea con la ronda que abre cada sala y la leyenda en dos columnas de 448 px.

const DEFAULT_OUT := "../docs/dominios/img/01_penal_altiplano_enlaces.svg"
const SIZE := Vector2(1000, 1180)
const MARGIN := 40.0
const PLAN_CENTER := Vector2(500, 550)
const PX_PER_M := 860.0 / 760.0
const CAPTION_Y := 1012.0
const LEGEND_Y := 1062.0
const LEGEND_COLUMN := 472.0
const FONT := "DejaVu Sans, Verdana, sans-serif"
const BG := "#101c28"
const FLOOR := "#29455a"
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
## Centro del rótulo de cada enlace: metros desde el centro del hub en cada eje.
const LINK_LABEL_M := 205.0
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
	var file := FileAccess.open(out, FileAccess.WRITE)
	if file == null or svg.is_empty():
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
## Devuelve "" si el greybox no está preparado.
func build(greybox: PenalAltiplanoGreybox) -> String:
	if greybox == null or not greybox.is_node_ready():
		return ""
	_greybox = greybox
	_rounds = Balance.get_a("round.open_areas_by_round").size()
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
		+ " portales de enlace que las unen en anillo y las secciones antigravedad.</desc>"
	)
	_svg.append('<rect width="%d" height="%d" fill="%s"/>' % [SIZE.x, SIZE.y, BG])
	_text(Vector2(MARGIN, 66), 34, TEXT, "PENAL ALTIPLANO · plano de enlaces", "start", true)
	_text(
		Vector2(MARGIN, 100), 21, TEXT_SOFT,
		"Norte arriba. Los portales unen las salas en anillo, sin pasar por el hub."
	)
	_draw_floor()
	for gate: int in PenalAltiplanoGreybox.GATES:
		_draw_room_interior(gate)
	for gate: int in PenalAltiplanoGreybox.GATES:
		_draw_room_number(gate)
	for gate: int in PenalAltiplanoGreybox.GATES:
		_draw_antigrav(gate)
	for gate: int in PenalAltiplanoGreybox.GATES:
		_draw_link(gate)
	_draw_legend()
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
	var hub: Vector2 = _page(Vector2.ZERO)
	_svg.append(
		'<circle class="hub" cx="%.1f" cy="%.1f" r="%.1f" fill="%s"%s/>'
		% [hub.x, hub.y, _greybox.hub_radius * PX_PER_M, HUB, stroke]
	)
	_text(hub + Vector2(0, 8), 22, TEXT, "HUB", "middle", true)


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
	var center: Vector2 = _room_rect(gate, _room_box()).get_center()
	var base: Vector2 = center + Vector2(0, ROOM_NUMBER_PX * 0.36)
	_text(
		base, ROOM_NUMBER_PX, TEXT, str(gate), "middle", true,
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
		'<path d="%s" fill="none" stroke="%s" stroke-width="%.1f" stroke-dasharray="12 8"'
		% [path, color, LINK_WIDTH] + ' stroke-linecap="round"/>'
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
	_text(Vector2(MARGIN, CAPTION_Y), 20, TEXT_SOFT, caption)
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
func _room_box() -> Array:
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
