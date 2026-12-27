extends GutTest
## Plano de enlaces del Dominio 1 (`res://tools/domain_plan.tscn`): se dibuja con los datos del
## nivel, así que estas pruebas vigilan que la planta salga a la escala del juego, que pinte
## todos los portales, secciones y pickups en su sitio y que el SVG versionado en la
## documentación no se quede atrás cuando alguien mueve algo.

const PLAN := preload("res://tools/domain_plan.gd")
## Ancho de un carácter en veces el cuerpo, un poco por arriba de lo medido en Chrome con
## DejaVu Sans: 0,52 en «desde la ronda 3» (normal) y 0,59 en «3 ↔ 4» (negrita).
const CHAR_WIDTH := 0.54
const BOLD_CHAR_WIDTH := 0.6
## Alto de la caja de un renglón, en veces el cuerpo (ascendentes y descendentes).
const LINE_HEIGHT := 1.25
## Hueco mínimo entre un renglón y una curva de enlace, en unidades del plano (~10 m).
const LABEL_CLEAR := 12.0
const CURVE_SAMPLES := 48

var _greybox: PenalAltiplanoGreybox
var _svg: String


func before_all() -> void:
	# Greybox real y dentro del árbol: así tiene la escala con la que se juega.
	_greybox = PenalAltiplanoGreybox.new()
	add_child(_greybox)
	var plan: Node = PLAN.new()
	_svg = plan.build(_greybox)
	plan.free()


func after_all() -> void:
	_greybox.free()


func test_plan_is_one_complete_svg_document() -> void:
	assert_true(_svg.begins_with("<svg "), "Empieza por la etiqueta svg")
	assert_true(_svg.strip_edges().ends_with("</svg>"), "Cierra la etiqueta svg")
	assert_eq(_svg.count("<svg "), 1)
	assert_string_contains(_svg, "<title>")
	assert_string_contains(_svg, "<desc>")


## Un greybox recién creado tiene las cotas base (salas de 36 m): con él, las estructuras, los
## portales y las secciones (en metros de la escala oficial) caerían encima del hub.
func test_does_not_draw_from_a_greybox_that_is_not_in_the_tree() -> void:
	var plan: Node = PLAN.new()
	var loose := PenalAltiplanoGreybox.new()
	assert_eq(plan.build(loose), "")
	assert_eq(plan.build(null), "")
	loose.free()
	plan.free()


func test_rooms_keep_the_level_scale_and_touch_neither_the_hub_nor_each_other() -> void:
	var rooms: Array[Rect2] = _rects('class="room"')
	assert_eq(rooms.size(), PenalAltiplanoGreybox.GATES.size(), "Una planta por sala")
	for patio: Rect2 in _rects('class="patio"'):
		assert_almost_eq(patio.size.x, DomainPatios.SIZE * PLAN.PX_PER_M, 0.2)
		for room: Rect2 in rooms:
			assert_false(patio.intersects(room), "Un patio no pisa una sala")
	var side: float = _greybox.room_half * 2.0 * PLAN.PX_PER_M
	var hub: Rect2 = _hub_box()
	assert_almost_eq(hub.size.x, _greybox.hub_radius * 2.0 * PLAN.PX_PER_M, 0.2)
	for index: int in range(rooms.size()):
		assert_almost_eq(rooms[index].size.x, side, 0.2, "Lado de la sala a escala")
		assert_almost_eq(rooms[index].size.y, side, 0.2)
		assert_false(rooms[index].intersects(hub), "La sala %d no pisa el hub" % (index + 1))
		for other: int in range(index + 1, rooms.size()):
			assert_false(rooms[index].intersects(rooms[other]), "Dos salas no se pisan")


func test_every_room_is_numbered() -> void:
	for gate: int in PenalAltiplanoGreybox.areas():
		assert_string_contains(_svg, ">%d</text>" % gate)


func test_every_link_draws_its_two_portals_where_the_level_has_them() -> void:
	var links: int = PenalAltiplanoGreybox.LINK_PORTALS.size()
	assert_eq(_svg.count('class="portal"'), links * 2, "Un rombo por portal")
	var rooms: Array[Rect2] = _rects('class="room"')
	for gate: int in PenalAltiplanoGreybox.LINK_PORTALS:
		var following: int = gate % links + 1
		assert_string_contains(_svg, "%d ↔ %d" % [gate, following])
		var color: String = "#" + DomainLinkPortals.LINK_COLORS[gate].to_html(false)
		var ends: Dictionary = {
			gate: PenalAltiplanoGreybox.LINK_PORTALS[gate].next,
			following: PenalAltiplanoGreybox.LINK_PORTALS[following].prev,
		}
		for room: int in ends:
			var local: Vector2 = ends[room]
			var mark: Vector2 = _page(_greybox.room_point(local.x, local.y, room))
			var top: String = 'M%.1f %.1f ' % [mark.x, mark.y - PLAN.PORTAL_MARK]
			var found: int = _svg.find(top)
			assert_gt(found, -1, "Portal de la sala %d del enlace %d" % [room, gate])
			assert_string_contains(_svg.substr(found, 200).get_slice("/>", 0), color)
			assert_true(rooms[room - 1].has_point(mark), "Dentro de la sala %d" % room)


func test_link_labels_say_the_round_that_opens_both_rooms() -> void:
	var rounds: int = Balance.get_a("round.open_areas_by_round").size()
	var expected: Dictionary = {}
	var links: int = PenalAltiplanoGreybox.LINK_PORTALS.size()
	for gate: int in PenalAltiplanoGreybox.LINK_PORTALS:
		var following: int = gate % links + 1
		for round_index: int in range(1, rounds + 1):
			var open: Array = GateController.open_areas(round_index)
			if gate in open and following in open:
				expected[round_index] = expected.get(round_index, 0) + 1
				break
	for round_index: int in expected:
		assert_eq(
			_svg.count(">desde la ronda %d</text>" % round_index), expected[round_index],
			"Enlaces que se encienden en la ronda %d" % round_index
		)


func test_every_antigrav_section_draws_its_box_and_button_inside_its_room() -> void:
	var rooms: Array[Rect2] = _rects('class="room"')
	var boxes: Array[Rect2] = _rects('class="antigrav"')
	var drawn: int = 0
	for gate: int in DomainAntigrav.SECTIONS:
		for section: Dictionary in DomainAntigrav.SECTIONS[gate]:
			var a: Vector2 = _page(_greybox.room_point(section.rect[0], section.rect[2], gate))
			var b: Vector2 = _page(_greybox.room_point(section.rect[1], section.rect[3], gate))
			var box := Rect2(Vector2(minf(a.x, b.x), minf(a.y, b.y)), (b - a).abs())
			assert_true(rooms[gate - 1].grow(0.1).encloses(box), "%d-%s en su sala" % [
					gate, section.id])
			assert_true(boxes.any(func(candidate: Rect2) -> bool:
				return candidate.position.distance_to(box.position) < 0.2 and (
						candidate.size.distance_to(box.size) < 0.2)),
				"Sección %d-%s dibujada donde está" % [gate, section.id])
			drawn += 1
	assert_gt(drawn, 0)
	assert_eq(boxes.size(), drawn)
	assert_eq(_svg.count('class="button"'), drawn)


## Cada arma, defensa y orbe de salud de las reservas tiene su marca, del tipo que le toca,
## dentro de su sala y en la posición del nivel. Las torres (T) no son pickups: llevan la
## suya (prueba siguiente).
func test_every_pickup_draws_its_mark_where_the_level_has_it() -> void:
	var rooms: Array[Rect2] = _rects('class="room"') + _rects('class="patio"')
	var expected: Dictionary = {&"attack": 0, &"defense": 0, &"health": 0}
	for gate: int in PenalAltiplanoGreybox.areas():
		var reserves: Dictionary = PenalAltiplanoGreybox.room_layout(gate).reserves
		for id: String in reserves:
			var kind: StringName = PLAN.pickup_kind(id, gate)
			if id.begins_with("T"):
				assert_eq(kind, &"", "La torre %s no es un pickup" % id)
				continue
			assert_has(expected, kind, "%d-%s tiene tipo de marca" % [gate, id])
			expected[kind] += 1
			var spot: Vector3 = reserves[id]
			var mark: Vector2 = _page(_greybox.room_point(spot.x, spot.z, gate))
			# El centro: un arma a 4 m de un muro (sala 3) asoma 1,5 px sobre él.
			assert_true(rooms[gate - 1].has_point(mark), "%d-%s dentro de su sala" % [gate, id])
			var found: int = _svg.find('<path d="M%.1f %.1f ' % _mark_start(mark, kind))
			assert_gt(found, -1, "Marca de %d-%s donde está en el nivel" % [gate, id])
			assert_string_contains(
				_svg.substr(found, 300).get_slice("/>", 0), 'class="pickup-%s"' % kind)
	var total: int = 0
	for kind: StringName in expected:
		assert_gt(expected[kind], 0, "Hay pickups de tipo %s" % kind)
		assert_eq(_svg.count('class="pickup-%s"' % kind), expected[kind], "Marcas %s" % kind)
		total += expected[kind]
	assert_eq(_svg.count('class="pickup-'), total, "Una marca por pickup, ni una más")


## Cada torre de fusión de las reservas tiene su aro en la posición del nivel, dentro de su
## sala y con el radio de la explosión a escala; su punto no pisa el rombo de un portal.
func test_every_tower_draws_its_blast_ring_where_the_level_has_it() -> void:
	var rooms: Array[Rect2] = _rects('class="room"') + _rects('class="patio"')
	var radius: float = Balance.get_f("hazards.fusion_tower.radius_m") * PLAN.PX_PER_M
	assert_almost_eq(PLAN.tower_ring_px(), radius, 0.001)
	var towers: int = 0
	for gate: int in PenalAltiplanoGreybox.areas():
		var reserves: Dictionary = PenalAltiplanoGreybox.room_layout(gate).reserves
		var portals: Dictionary = PenalAltiplanoGreybox.LINK_PORTALS.get(gate, {})
		for id: String in reserves:
			if not PLAN.is_tower(id):
				continue
			towers += 1
			var spot: Vector3 = reserves[id]
			var mark: Vector2 = _page(_greybox.room_point(spot.x, spot.z, gate))
			assert_true(rooms[gate - 1].has_point(mark), "%d-%s dentro de su sala" % [gate, id])
			var ring: String = '<circle cx="%.1f" cy="%.1f" r="%.1f" fill="%s"' % [
					mark.x, mark.y, radius, PLAN.TOWER_COLOR]
			assert_gt(_svg.find(ring), -1, "Aro de %d-%s donde está en el nivel" % [gate, id])
			for side: String in portals:
				var local: Vector2 = portals[side]
				var portal: Vector2 = _page(_greybox.room_point(local.x, local.y, gate))
				assert_gt(mark.distance_to(portal), PLAN.PORTAL_MARK + PLAN.TOWER_DOT,
						"%d-%s no pisa el portal %s" % [gate, id, side])
	assert_gt(towers, 0, "El nivel tiene torres")
	assert_eq(_svg.count('class="tower"'), towers, "Un aro por torre, ni uno más")


## El orbe de salud usa el verde del juego, las armas un ámbar: ninguno es el color de un
## enlace ni el de las secciones, y la forma (triángulo, cruz) tampoco se repite.
func test_pickup_marks_do_not_borrow_the_look_of_links_or_sections() -> void:
	var taken: Array[String] = ["#" + AntigravZone.COLOR.to_html(false), PLAN.WALL, PLAN.SOLID]
	for gate: int in DomainLinkPortals.LINK_COLORS:
		taken.append("#" + DomainLinkPortals.LINK_COLORS[gate].to_html(false))
	assert_does_not_have(taken, PLAN.WEAPON_COLOR)
	assert_does_not_have(taken, PLAN.HEALTH_COLOR)
	assert_ne(PLAN.WEAPON_COLOR, PLAN.HEALTH_COLOR)
	# La torre tampoco: rojo anaranjado propio y la única marca que es un aro.
	assert_does_not_have(taken + [PLAN.WEAPON_COLOR, PLAN.HEALTH_COLOR], PLAN.TOWER_COLOR)


## Un pickup no queda debajo del rombo de un portal ni lo pisa.
func test_pickup_marks_keep_clear_of_portal_marks() -> void:
	var checked: int = 0
	for gate: int in PenalAltiplanoGreybox.LINK_PORTALS:
		var reserves: Dictionary = PenalAltiplanoGreybox.room_layout(gate).reserves
		for side: String in PenalAltiplanoGreybox.LINK_PORTALS[gate]:
			var local: Vector2 = PenalAltiplanoGreybox.LINK_PORTALS[gate][side]
			var portal: Vector2 = _page(_greybox.room_point(local.x, local.y, gate))
			for id: String in reserves:
				if PLAN.pickup_kind(id, gate) == &"":
					continue
				var spot: Vector3 = reserves[id]
				var mark: Vector2 = _page(_greybox.room_point(spot.x, spot.z, gate))
				assert_gt(mark.distance_to(portal), PLAN.PORTAL_MARK + PLAN.PICKUP_MARK,
						"%d-%s no pisa el portal %s" % [gate, id, side])
				checked += 1
	assert_gt(checked, 0)


func test_legend_explains_every_kind_of_mark() -> void:
	for heading: String in [
		"Portal de enlace", "Sección antigravedad", "Arma", "Orbe de salud",
		"Torre de fusión", "Estructuras",
	]:
		assert_string_contains(_svg, ">%s</text>" % heading)
	assert_string_contains(_svg, "Punta arriba")
	assert_string_contains(_svg, "Punta abajo")
	# Las armas del hub van contadas bajo su rótulo, sin marca.
	assert_string_contains(
		_svg, ">%d armas</text>" % PenalAltiplanoGreybox.spawn_weapons().size())
	# La leyenda repite cada marca sin la clase que cuenta las del plano.
	var marks: int = _svg.count('fill="%s" stroke' % PLAN.WEAPON_COLOR)
	assert_eq(marks, _svg.count('class="pickup-attack"') + _svg.count('class="pickup-defense"')
			+ 2, "Dos triángulos de leyenda")
	assert_eq(_svg.count('fill="%s" stroke' % PLAN.HEALTH_COLOR),
			_svg.count('class="pickup-health"') + 1, "Una cruz de leyenda")


func test_marks_stay_inside_the_canvas() -> void:
	var regex := RegEx.new()
	regex.compile('(?:cx|x|x1|x2)="(-?[0-9.]+)"')
	for found: RegExMatch in regex.search_all(_svg):
		var x: float = found.get_string(1).to_float()
		assert_between(x, 0.0, PLAN.SIZE.x, "x = %s" % found.get_string(1))
	regex.compile('(?:cy|y|y1|y2)="(-?[0-9.]+)"')
	for found: RegExMatch in regex.search_all(_svg):
		var y: float = found.get_string(1).to_float()
		assert_between(y, 0.0, PLAN.SIZE.y, "y = %s" % found.get_string(1))


## El SVG de la ficha se regenera con la herramienta; si alguien mueve un portal, una sección
## o un pickup y no lo hace, el dibujo mentiría.
func test_documented_plan_matches_the_level_data() -> void:
	var path: String = PLAN.default_path()
	if not DirAccess.dir_exists_absolute(path.get_base_dir()):
		pending("Sin carpeta de documentación junto al proyecto: nada que comparar.")
		return
	assert_true(FileAccess.file_exists(path), "Falta %s" % path)
	var saved: String = FileAccess.get_file_as_string(path).replace("\r\n", "\n")
	assert_true(
		saved == _svg,
		"El plano de la documentación está desfasado. Regenerarlo con:\n"
		+ "  godot --headless --path game --scene res://tools/domain_plan.tscn"
	)


func test_link_labels_keep_clear_of_every_link_curve() -> void:
	var curves: Array[PackedVector2Array] = _link_curves()
	assert_eq(curves.size(), PenalAltiplanoGreybox.LINK_PORTALS.size(), "Una curva por enlace")
	var labels: Array[Rect2] = _link_label_boxes()
	assert_eq(labels.size(), curves.size() * 2, "Dos renglones por enlace")
	for box: Rect2 in labels:
		var gap: float = INF
		for curve: PackedVector2Array in curves:
			for point: Vector2 in curve:
				gap = minf(gap, _gap_to_box(point, box))
		assert_gt(gap, LABEL_CLEAR, "Renglón en %s: a %.1f de una curva" % [box, gap])


func _page(world: Vector2) -> Vector2:
	return PLAN.PLAN_CENTER + world * PLAN.PX_PER_M


## Las curvas de enlace del plano, muestreadas: cada una es una Bézier cuadrática.
func _link_curves() -> Array[PackedVector2Array]:
	var number := "(-?[0-9.]+)"
	var regex := RegEx.new()
	regex.compile(
		'<path class="link" d="M%s %s Q%s %s %s %s"' % [number, number, number, number, number, number]
	)
	var result: Array[PackedVector2Array] = []
	for found: RegExMatch in regex.search_all(_svg):
		var a := Vector2(found.get_string(1).to_float(), found.get_string(2).to_float())
		var handle := Vector2(found.get_string(3).to_float(), found.get_string(4).to_float())
		var b := Vector2(found.get_string(5).to_float(), found.get_string(6).to_float())
		var curve := PackedVector2Array()
		for step: int in CURVE_SAMPLES + 1:
			curve.append(a.bezier_interpolate(
				a.lerp(handle, 2.0 / 3.0), b.lerp(handle, 2.0 / 3.0), b,
				float(step) / CURVE_SAMPLES
			))
		result.append(curve)
	return result


## Caja estimada de cada renglón de los rótulos de enlace (centrados en su x; y = línea base).
func _link_label_boxes() -> Array[Rect2]:
	var regex := RegEx.new()
	regex.compile(
		'<text x="(-?[0-9.]+)" y="(-?[0-9.]+)" font-size="([0-9]+)"[^>]*text-anchor="middle"'
		+ "([^>]*)>([^<]*)</text>"
	)
	var result: Array[Rect2] = []
	for found: RegExMatch in regex.search_all(_svg):
		var content: String = found.get_string(5)
		if not ("↔" in content or content.begins_with("desde la ronda")):
			continue
		var size: float = found.get_string(3).to_float()
		var bold: bool = 'font-weight="bold"' in found.get_string(4)
		var width: float = content.length() * size * (BOLD_CHAR_WIDTH if bold else CHAR_WIDTH)
		result.append(Rect2(
			found.get_string(1).to_float() - width / 2.0, found.get_string(2).to_float() - size,
			width, size * LINE_HEIGHT
		))
	return result


## Distancia de un punto a una caja; 0 si cae dentro.
func _gap_to_box(point: Vector2, box: Rect2) -> float:
	var nearest := point.clamp(box.position, box.end)
	return point.distance_to(nearest)


## Primer punto del trazado de una marca de pickup centrada en `mark`: [x, y].
func _mark_start(mark: Vector2, kind: StringName) -> Array:
	if kind == &"health":
		return [mark.x - PLAN.CROSS_HALF_WIDTH, mark.y - PLAN.PICKUP_MARK]
	var tip: float = PLAN.PICKUP_MARK if kind == &"defense" else -PLAN.PICKUP_MARK
	return [mark.x, mark.y + tip]


## Rectángulos del SVG que llevan `marker` entre sus atributos, en orden de dibujo.
func _rects(marker: String) -> Array[Rect2]:
	var regex := RegEx.new()
	regex.compile(
		'<rect x="(-?[0-9.]+)" y="(-?[0-9.]+)" width="([0-9.]+)" height="([0-9.]+)"[^>]*'
		+ marker
	)
	var result: Array[Rect2] = []
	for found: RegExMatch in regex.search_all(_svg):
		result.append(Rect2(
			found.get_string(1).to_float(), found.get_string(2).to_float(),
			found.get_string(3).to_float(), found.get_string(4).to_float()
		))
	return result


func _hub_box() -> Rect2:
	var regex := RegEx.new()
	regex.compile('<circle class="hub" cx="([0-9.]+)" cy="([0-9.]+)" r="([0-9.]+)"')
	var found: RegExMatch = regex.search(_svg)
	if found == null:
		return Rect2()
	var center := Vector2(found.get_string(1).to_float(), found.get_string(2).to_float())
	var radius: float = found.get_string(3).to_float()
	return Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2.0)
