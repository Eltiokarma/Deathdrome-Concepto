extends GutTest
## Plano de enlaces del Dominio 1 (`res://tools/domain_plan.tscn`): se dibuja con los datos del
## nivel, así que estas pruebas vigilan que siga pintando todos los portales y secciones y que
## el SVG versionado en la documentación no se quede atrás cuando alguien mueve algo.

const PLAN := preload("res://tools/domain_plan.gd")

var _svg: String


func before_all() -> void:
	var plan: Node = PLAN.new()
	_svg = plan.build()
	plan.free()


func test_plan_is_one_complete_svg_document() -> void:
	assert_true(_svg.begins_with("<svg "), "Empieza por la etiqueta svg")
	assert_true(_svg.strip_edges().ends_with("</svg>"), "Cierra la etiqueta svg")
	assert_eq(_svg.count("<svg "), 1)
	assert_string_contains(_svg, "<title>")
	assert_string_contains(_svg, "<desc>")


func test_every_room_is_numbered() -> void:
	for gate: int in PenalAltiplanoGreybox.GATES:
		assert_string_contains(_svg, ">%d</text>" % gate)


func test_every_link_draws_its_two_portals() -> void:
	var links: int = PenalAltiplanoGreybox.LINK_PORTALS.size()
	assert_eq(_svg.count('class="portal"'), links * 2, "Un rombo por portal")
	for gate: int in PenalAltiplanoGreybox.LINK_PORTALS:
		var following: int = gate % links + 1
		assert_string_contains(_svg, "%d ↔ %d" % [gate, following])
		var color: Color = DomainLinkPortals.LINK_COLORS[gate]
		# Trazo del arco y relleno de sus dos rombos: tres usos del color como mínimo.
		assert_gt(_svg.count("#" + color.to_html(false)), 2, "Color del enlace %d" % gate)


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


func test_every_antigrav_section_draws_its_box_and_button() -> void:
	var sections: int = 0
	for gate: int in DomainAntigrav.SECTIONS:
		sections += DomainAntigrav.SECTIONS[gate].size()
	assert_gt(sections, 0)
	assert_eq(_svg.count('class="antigrav"'), sections)
	assert_eq(_svg.count('class="button"'), sections)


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


## El SVG de la ficha se regenera con la herramienta; si alguien mueve un portal o una sección
## y no lo hace, el dibujo mentiría.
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
