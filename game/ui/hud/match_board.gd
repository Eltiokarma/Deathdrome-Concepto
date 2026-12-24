class_name MatchBoard
extends Control
## docs/05: marcador de la partida. Solo ESCUCHA a EventBus: una fila por participante con
## bajas/cuota, vidas y estado, ordenada por bajas. Se oculta con menos de dos participantes.

enum RowState { IN_PLAY, DOWN, ELIMINATED, ESCAPED, PURGED }

const STATE_TEXT := {
	RowState.IN_PLAY: "EN JUEGO",
	RowState.DOWN: "CAÍDO",
	RowState.ELIMINATED: "ELIMINADO",
	RowState.ESCAPED: "ESCAPÓ",
	RowState.PURGED: "PURGADO",
}
const HEADER := ["RUNNER", "BAJAS", "VIDAS", "ESTADO"]
const MIN_PARTICIPANTS := 2
const MAX_ROWS := 8
const WIDTH_PX := 350.0
const ROW_HEIGHT_PX := 20.0
const FONT_SIZE := 15
const PADDING_PX := 8.0
const COLUMNS_PX := [10.0, 150.0, 210.0, 268.0]
const BACK_COLOR := Color(0.03, 0.04, 0.06, 0.72)
const HEADER_COLOR := Color(0.7, 0.72, 0.76)
const OUT_ALPHA := 0.5
const PLAYER_BAND_ALPHA := 0.28
const UNKNOWN := "—"

## Runner del jugador: su fila se resalta. Solo se lee.
var player: Runner:
	set(value):
		player = value
		if is_instance_valid(player):
			_row_for(player)
		_refresh()
var _rows: Dictionary = {}
var _order: Array[int] = []
var _quota: int = 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(WIDTH_PX, full_height())
	EventBus.round_intro_started.connect(_on_intro)
	EventBus.round_state_changed.connect(_on_round_state)
	EventBus.quota_progress_changed.connect(_on_quota_progress)
	EventBus.lives_changed.connect(_on_lives)
	EventBus.runner_eliminated.connect(_on_eliminated)
	EventBus.runner_escaped.connect(_on_escaped)
	EventBus.runner_destroyed.connect(_on_destroyed)
	EventBus.runner_respawned.connect(_on_respawned)
	_refresh()


## Alto con todas las filas ocupadas: sirve para colocar lo que va debajo.
static func full_height() -> float:
	return ROW_HEIGHT_PX * (MAX_ROWS + 1) + PADDING_PX * 2.0


## Filas en el orden en que se dibujan (más bajas primero; empates por orden de llegada).
func rows() -> Array[Dictionary]:
	var sorted: Array[Dictionary] = []
	for id: int in _order:
		sorted.append(_rows[id])
	sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.kills != b.kills:
			return a.kills > b.kills
		return a.order < b.order)
	return sorted


## Texto de una fila ya ordenada, tal como se lee en pantalla.
func row_text(index: int) -> String:
	return "   ".join(_cells(rows()[index]))


func participant_count() -> int:
	return _order.size()


func _cells(row: Dictionary) -> Array[String]:
	var quota: String = str(_quota) if _quota > 0 else UNKNOWN
	var lives: String = str(row.lives) if row.lives >= 0 else UNKNOWN
	return [row.name, "%d/%s" % [row.kills, quota], lives, tr(STATE_TEXT[row.state])]


func _row_for(runner: Runner) -> Dictionary:
	var id: int = runner.get_instance_id()
	if not _rows.has(id):
		_rows[id] = {
			"ref": weakref(runner),
			"name": str(runner.runner_id),
			"color": Color.WHITE,
			"kills": 0,
			"lives": -1,
			"state": RowState.IN_PLAY,
			"order": _order.size(),
			"is_player": false,
		}
		_order.append(id)
	var row: Dictionary = _rows[id]
	if runner.stats != null:
		row.name = runner.stats.display_name
		row.color = runner.stats.color
	row.is_player = runner == player
	return _rows[id]


func _refresh() -> void:
	visible = _order.size() >= MIN_PARTICIPANTS
	queue_redraw()


func _on_intro(_domain: int, _round: int, quota: int) -> void:
	_quota = quota
	# RoundProgress ya publicó cuotas y vidas de esta ronda: solo se reinician los estados.
	for id: int in _order.duplicate():
		var runner: Runner = _rows[id].ref.get_ref() as Runner
		if runner == null or runner.is_queued_for_deletion():
			_rows.erase(id)
			_order.erase(id)
			continue
		_rows[id].state = RowState.IN_PLAY
	_refresh()


func _on_round_state(state: int) -> void:
	if state != RoundManager.State.RESULTS:
		return
	for id: int in _order:
		if _rows[id].state in [RowState.IN_PLAY, RowState.DOWN]:
			_rows[id].state = RowState.PURGED
	_refresh()


func _on_quota_progress(runner: Runner, kills: int, quota: int) -> void:
	if not is_instance_valid(runner):
		return
	_quota = quota
	_row_for(runner).kills = kills
	_refresh()


func _on_lives(runner: Runner, lives_left: int) -> void:
	if not is_instance_valid(runner):
		return
	_row_for(runner).lives = lives_left
	_refresh()


func _on_eliminated(runner: Runner) -> void:
	_set_state(runner, RowState.ELIMINATED)


func _on_escaped(runner: Runner, _time_left: float) -> void:
	_set_state(runner, RowState.ESCAPED)


func _on_destroyed(victim: Runner, _killer: Runner, _weapon: StringName) -> void:
	if is_instance_valid(victim) and _rows.has(victim.get_instance_id()):
		if _rows[victim.get_instance_id()].state == RowState.IN_PLAY:
			_set_state(victim, RowState.DOWN)


func _on_respawned(runner: Runner) -> void:
	if is_instance_valid(runner) and _rows.has(runner.get_instance_id()):
		if _rows[runner.get_instance_id()].state == RowState.DOWN:
			_set_state(runner, RowState.IN_PLAY)


func _set_state(runner: Runner, state: RowState) -> void:
	if not is_instance_valid(runner):
		return
	_row_for(runner).state = state
	_refresh()


func _draw() -> void:
	var sorted: Array[Dictionary] = rows()
	var shown: int = mini(sorted.size(), MAX_ROWS)
	var font: Font = get_theme_default_font()
	var height: float = ROW_HEIGHT_PX * (shown + 1) + PADDING_PX * 2.0
	draw_rect(Rect2(0.0, 0.0, WIDTH_PX, height), BACK_COLOR)
	var header: Array = HEADER.map(func(title: String) -> String: return tr(title))
	_draw_cells(font, header, 0, HEADER_COLOR, HEADER_COLOR)
	for index: int in range(shown):
		var row: Dictionary = sorted[index]
		var top: float = PADDING_PX + ROW_HEIGHT_PX * (index + 1)
		var tint: Color = row.color
		if row.is_player:
			draw_rect(Rect2(0.0, top, WIDTH_PX, ROW_HEIGHT_PX),
					Color(tint.r, tint.g, tint.b, PLAYER_BAND_ALPHA))
			draw_rect(Rect2(0.0, top, 4.0, ROW_HEIGHT_PX), tint)
		var text_color := Color.WHITE
		if row.state in [RowState.ELIMINATED, RowState.PURGED]:
			tint.a = OUT_ALPHA
			text_color.a = OUT_ALPHA
		elif row.state == RowState.ESCAPED:
			text_color = row.color
		_draw_cells(font, _cells(row), index + 1, tint, text_color)


func _draw_cells(font: Font, cells: Array, line: int, first: Color, rest: Color) -> void:
	var baseline: float = PADDING_PX + ROW_HEIGHT_PX * line + ROW_HEIGHT_PX * 0.75
	for column: int in range(cells.size()):
		draw_string(font, Vector2(COLUMNS_PX[column], baseline), cells[column],
				HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, first if column == 0 else rest)
