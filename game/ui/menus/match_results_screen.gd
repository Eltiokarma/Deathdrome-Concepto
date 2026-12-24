class_name MatchResultsScreen
extends CanvasLayer
## Pantallas de fin de ronda y de fin de Dominio (PUR-064). Solo pinta los resúmenes que
## publica MatchFlow y le devuelve órdenes (seguir, salir al menú): no toca la ronda.
## Sin partida con jugador MatchFlow no publica nada y esta capa no llega a mostrarse.

enum Mode { CLOSED, ROUND, DOMAIN }

const OUTCOME_TITLE := {
	MatchFlow.Outcome.ESCAPED: "ESCAPASTE POR EL PORTAL",
	MatchFlow.Outcome.ELIMINATED: "ELIMINADO · SIN VIDAS",
	MatchFlow.Outcome.PURGED: "TE ALCANZÓ LA PURGA",
}
const OUTCOME_CELL := {
	MatchFlow.Outcome.ESCAPED: "ESCAPÓ",
	MatchFlow.Outcome.ELIMINATED: "ELIMINADO",
	MatchFlow.Outcome.PURGED: "PURGADO",
}
const NEXT_TEXT := {
	MatchFlow.Next.NEXT_ROUND: "Siguiente ronda",
	MatchFlow.Next.DOMAIN_SUMMARY: "Resumen del Dominio",
	MatchFlow.Next.RETRY: "Reintentar ronda",
	MatchFlow.Next.GAME_OVER: "Volver al inicio del Dominio",
}
## Motivos de RoundScore, en el orden en que se leen en el desglose.
const BREAKDOWN := [
	[&"kill", "Bajas"], [&"mercy_kill", "Remates de piloto"], [&"escape", "Escape"],
	[&"unattributed_death", "Muertes sin rival"],
]
const DOMAIN_NAMES := {1: "PENAL ALTIPLANO"}
const FAIL_COLOR := Color(1.0, 0.36, 0.3)
const SHADE_COLOR := Color(0.0, 0.0, 0.0, 0.72)
const PANEL_WIDTH_PX := 1040.0
const STATS_WIDTH_PX := 360.0
const BODY_SIZE: int = 20
const TABLE_SIZE: int = 18
const PLAYER_TAG := " · TÚ"

## Quien recibe las órdenes y publica los resúmenes.
var flow: MatchFlow:
	set(value):
		flow = value
		flow.round_summary_ready.connect(show_round)
		flow.domain_summary_ready.connect(show_domain)
var mode: Mode = Mode.CLOSED
var root: Control
var title_label: Label
var primary_button: Button
var menu_button: Button
## Filas de la tabla tal como se leen, de arriba abajo (sin la cabecera).
var row_texts: Array[String] = []
## Líneas de la columna del jugador (bajas, puntaje, desglose).
var stat_texts: Array[String] = []
var _column: VBoxContainer


func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = Control.new()
	root.name = "Root"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	var shade := ColorRect.new()
	shade.color = SHADE_COLOR
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var panel := PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = MenuStyle.BACKGROUND
	box.border_color = MenuStyle.PANEL.lightened(0.1)
	box.set_border_width_all(2)
	box.set_corner_radius_all(4)
	box.set_content_margin_all(28.0)
	panel.add_theme_stylebox_override("panel", box)
	panel.custom_minimum_size = Vector2(PANEL_WIDTH_PX, 0)
	center.add_child(panel)
	_column = VBoxContainer.new()
	_column.add_theme_constant_override("separation", 12)
	panel.add_child(_column)
	root.hide()
	# Cualquier ronda que empiece (orden propia o atajo del banco) cierra la pantalla.
	EventBus.round_intro_started.connect(func(_d: int, _r: int, _q: int) -> void: close())


func is_open() -> bool:
	return mode != Mode.CLOSED


func close() -> void:
	mode = Mode.CLOSED
	root.hide()
	_clear()


func show_round(summary: Dictionary) -> void:
	_clear()
	mode = Mode.ROUND
	var escaped: bool = summary.outcome == MatchFlow.Outcome.ESCAPED
	var over: bool = summary.next == MatchFlow.Next.GAME_OVER
	var title: String = tr(OUTCOME_TITLE[summary.outcome])
	_heading(tr("DOMINIO %d · RONDA %d DE %d") % [summary.domain_id, summary.round_index,
			MatchFlow.ROUNDS_PER_DOMAIN], "GAME OVER · " + title if over else title,
			MenuStyle.ACCENT if escaped else FAIL_COLOR)
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 36)
	_column.add_child(body)
	var stats := VBoxContainer.new()
	stats.custom_minimum_size = Vector2(STATS_WIDTH_PX, 0)
	stats.add_theme_constant_override("separation", 6)
	body.add_child(stats)
	_stat(stats, "BAJAS", "%d / %d" % [summary.kills, summary.quota], MenuStyle.TEXT)
	if escaped and summary.time_left >= 0.0:
		_stat(stats, "TIEMPO RESTANTE", _clock_text(summary.time_left), MenuStyle.TEXT)
	_stat(stats, "PUNTAJE DE LA RONDA", str(summary.points), MenuStyle.ACCENT)
	for entry: Array in BREAKDOWN:
		if summary.breakdown.has(entry[0]):
			_stat(stats, "   " + tr(entry[1]), "%+d" % summary.breakdown[entry[0]], MenuStyle.DIM)
	_stat(stats, "CRÉDITOS", str(summary.credits), FAIL_COLOR if over else MenuStyle.TEXT)
	if not escaped:
		var text: String = tr("Fallar la ronda cuesta %d crédito. La ronda se repite.") % (
				Balance.get_i("campaign.credit_cost_round_failed"))
		if over:
			text = tr(
					"Sin créditos se pierden las rondas superadas. Empiezas otra vez con %d.") % (
					Balance.get_i("campaign.start_credits"))
		var note: Label = MenuStyle.label(text, MenuStyle.HINT_SIZE, MenuStyle.DIM)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		stats.add_child(note)
	var cells: Array = []
	for row: Dictionary in summary.rows:
		cells.append([row, ["%d/%d" % [row.kills, summary.quota],
				tr(OUTCOME_CELL[row.outcome]),
				str(row.points)], row.outcome != MatchFlow.Outcome.ESCAPED])
	body.add_child(_table(["RUNNER", "BAJAS", "RESULTADO", "PUNTOS"], cells))
	_buttons(NEXT_TEXT[summary.next], flow.advance, true)


func show_domain(summary: Dictionary) -> void:
	_clear()
	mode = Mode.DOMAIN
	_heading(tr("DOMINIO %d · %s") % [summary.domain_id,
			DOMAIN_NAMES.get(summary.domain_id, "")], "DOMINIO COMPLETADO", MenuStyle.ACCENT)
	var stats := HBoxContainer.new()
	stats.add_theme_constant_override("separation", 48)
	_column.add_child(stats)
	_stat(stats, "PUNTAJE TOTAL", str(summary.player_total), MenuStyle.ACCENT)
	_stat(stats, "PUESTO", tr("%d de %d") % [summary.player_place, summary.rows.size()],
			MenuStyle.TEXT)
	_stat(stats, "CRÉDITOS", str(GameState.credits), MenuStyle.TEXT)
	if not summary.password.is_empty():
		_stat(stats, tr("CONTRASEÑA DEL DOMINIO %d") % (summary.domain_id + 1), summary.password,
				MenuStyle.ACCENT)
	var header: Array = ["RUNNER"]
	for index: int in range(1, MatchFlow.ROUNDS_PER_DOMAIN + 1):
		header.append(tr("RONDA %d") % index)
	header.append("TOTAL")
	var cells: Array = []
	for row: Dictionary in summary.rows:
		var values: Array = []
		for points: int in row.rounds:
			values.append(str(points))
		values.append(str(row.total))
		cells.append([row, values, false])
	_column.add_child(_table(header, cells))
	if not summary.password.is_empty():
		_column.add_child(MenuStyle.label(tr(
				"Anótala: abre el Dominio %d desde «Contraseña», en el menú, cuando exista.")
				% (summary.domain_id + 1),
				MenuStyle.HINT_SIZE, MenuStyle.DIM))
	_buttons("Volver al menú principal", flow.quit_to_menu, false)


func _clear() -> void:
	row_texts.clear()
	stat_texts.clear()
	title_label = null
	primary_button = null
	menu_button = null
	for child: Node in _column.get_children():
		# Se quedan en el árbol hasta liberarse, ocultos para no descuadrar el panel.
		child.hide()
		child.queue_free()


func _heading(context: String, title: String, color: Color) -> void:
	_column.add_child(MenuStyle.label(context, MenuStyle.HINT_SIZE, MenuStyle.DIM))
	title_label = MenuStyle.label(title, MenuStyle.HEADING_SIZE, color)
	_column.add_child(title_label)
	_column.add_child(HSeparator.new())


func _stat(parent: Container, caption: String, value: String, color: Color) -> void:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 16)
	var name_label: Label = MenuStyle.label(caption, BODY_SIZE, MenuStyle.DIM)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(name_label)
	line.add_child(MenuStyle.label(value, BODY_SIZE, color))
	parent.add_child(line)
	stat_texts.append("%s %s" % [caption.strip_edges(), value])


## `cells`: una entrada por fila con [fila del resumen, valores de las columnas, apagada].
func _table(header: Array, cells: Array) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = header.size()
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 28)
	grid.add_theme_constant_override("v_separation", 5)
	for index: int in range(header.size()):
		grid.add_child(_cell(header[index], MenuStyle.DIM, index > 0, MenuStyle.HINT_SIZE))
	for entry: Array in cells:
		var row: Dictionary = entry[0]
		var runner_name: String = row.name + (tr(PLAYER_TAG) if row.is_player else "")
		var tint: Color = row.color
		var text_color: Color = MenuStyle.ACCENT if row.is_player else MenuStyle.TEXT
		if entry[2]:
			tint.a = 0.6
			text_color.a = 0.6
		var first: Label = _cell(runner_name, tint, false, TABLE_SIZE)
		first.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(first)
		for value: String in entry[1]:
			grid.add_child(_cell(value, text_color, true, TABLE_SIZE))
		row_texts.append("%s   %s" % [runner_name, "   ".join(entry[1])])
	return grid


func _cell(text: String, color: Color, right: bool, size: int) -> Label:
	var result: Label = MenuStyle.label(text, size, color)
	if right:
		result.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return result


func _buttons(primary_text: String, action: Callable, with_menu: bool) -> void:
	_column.add_child(HSeparator.new())
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 16)
	_column.add_child(line)
	primary_button = MenuStyle.button(primary_text)
	primary_button.custom_minimum_size = Vector2(320, 0)
	primary_button.pressed.connect(action)
	line.add_child(primary_button)
	if with_menu:
		menu_button = MenuStyle.button("Salir al menú principal")
		menu_button.pressed.connect(flow.quit_to_menu)
		line.add_child(menu_button)
	var hint: Label = MenuStyle.label("← → / cruceta: elegir   ·   Enter / A: aceptar"
			if with_menu else "Enter / A: aceptar", MenuStyle.HINT_SIZE, MenuStyle.DIM)
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	line.add_child(hint)
	root.show()
	primary_button.grab_focus()


func _clock_text(seconds: float) -> String:
	var whole: int = floori(seconds)
	return "%02d:%02d" % [whole / 60, whole % 60]
