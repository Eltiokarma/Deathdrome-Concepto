class_name HudRoundPanel
extends Control
## docs/05 §3 «Barra superior»: lo de la ronda, junto y arriba al centro. El reloj domina;
## debajo, bajas frente a cuota, vidas y puntaje, y una línea de estado (cuántas bajas faltan,
## portal abierto, destruido). Solo lee el estado del juego.

const WIDTH_PX := 360.0
const HEIGHT_PX := 146.0
const CAPTION_TOP_PX := 8.0
const CLOCK_TOP_PX := 20.0
const LABELS_TOP_PX := 74.0
const VALUES_TOP_PX := 88.0
const STATUS_TOP_PX := 118.0
const CAPTION_SIZE := 13
const CLOCK_SIZE := 40
const LABEL_SIZE := 12
const VALUE_SIZE := 18
const STATUS_SIZE := 15
## Centro de cada columna: el rótulo va pegado encima de su cifra, y las columnas distan
## entre sí mucho más que un rótulo de su cifra.
const KILLS_X := 68.0
const LIVES_X := 180.0
const SCORE_X := 292.0
const ROUND_TEXT := "RONDA %d"
const AREA_TEXT := " · ÁREA %d"
## En un patio se dice qué salas une: su número suelto no está pintado en ningún lado.
const PATIO_TEXT := " · PATIO %d–%d"
const WARNING_TEXT := "PURGA INMINENTE"
const PURGE_TEXT := "PURGA"
const KILLS_LABEL := "BAJAS"
const LIVES_LABEL := "VIDAS"
const SCORE_LABEL := "PUNTOS"
const MISSING_TEXT := "FALTAN %d BAJAS"
const MISSING_ONE_TEXT := "FALTA 1 BAJA"
const PORTAL_TEXT := "PORTAL ABIERTO · VUELVE AL ÁREA 0"
const ESCAPED_TEXT := "ESCAPASTE POR EL PORTAL"
const DESTROYED_TEXT := "DESTRUIDO"
const RESPAWN_TEXT := "DESTRUIDO · REAPARECES EN %.1f s"
const PURGED_TEXT := "PURGADO"
const NO_LIVES_TEXT := "SIN VIDAS · FUERA DE LA RONDA"

var player: Runner
var manager: RoundManager
var progress: RoundProgress
## Opcionales: sin puntaje no se dibuja su celda; sin reaparecedor no hay cuenta atrás.
var score: RoundScore
var respawner: RoundRespawner
var _area: int = -1
## El jugador ya salió por el portal en esta ronda.
var _escaped: bool = false
var _blink_s: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(WIDTH_PX, HEIGHT_PX)
	EventBus.area_changed.connect(_on_area_changed)
	EventBus.runner_escaped.connect(_on_escaped)
	EventBus.round_intro_started.connect(_on_intro)


func _process(delta: float) -> void:
	_blink_s += delta
	queue_redraw()


## `M:SS.d`; en la Purga, la palabra PURGA (docs/05).
func clock_text() -> String:
	if manager.state == RoundManager.State.PURGE:
		return tr(PURGE_TEXT)
	var tenths: int = floori(maxf(manager.seconds_left, 0.0) * 10.0 + 0.0001)
	return "%d:%02d.%d" % [tenths / 600, (tenths / 10) % 60, tenths % 10]


func clock_color() -> Color:
	if manager.state == RoundManager.State.PURGE or is_warning():
		return HudDraw.BAD_COLOR
	if manager.seconds_left <= Balance.get_f("round.clock_yellow_at_s"):
		return HudDraw.WARN_COLOR
	return HudDraw.TEXT_COLOR


## Últimos segundos antes de la Purga: el reloj parpadea en rojo y el rótulo lo dice.
func is_warning() -> bool:
	return (manager.state == RoundManager.State.PLAYING
			and manager.seconds_left <= Balance.get_f("round.warning_at_s"))


func caption_text() -> String:
	if is_warning():
		return tr(WARNING_TEXT)
	# Quien ya escapó no está en ningún área.
	var placed: bool = _area >= 0 and not _escaped
	return tr(ROUND_TEXT) % manager.round_index + (_area_text() if placed else "")


func _area_text() -> String:
	if DomainPatios.is_patio(_area):
		return tr(PATIO_TEXT) % DomainPatios.rooms_of(_area)
	return tr(AREA_TEXT) % _area


func kills_text() -> String:
	return "%d / %d" % [progress.kills_for(player), manager.quota]


func lives_text() -> String:
	return str(progress.lives_left(player))


func score_text() -> String:
	return group_thousands(score.points_for(player)) if score != null else ""


## Separador de miles de docs/05: «12 580».
static func group_thousands(value: int) -> String:
	var digits: String = str(absi(value))
	var grouped: String = "-" if value < 0 else ""
	for index: int in range(digits.length()):
		if index > 0 and (digits.length() - index) % 3 == 0:
			grouped += " "
		grouped += digits[index]
	return grouped


func portal_open() -> bool:
	return (manager.state in [RoundManager.State.PLAYING, RoundManager.State.PURGE]
			and not player.health.destroyed and progress.has_quota(player))


func status_text() -> String:
	if _escaped:
		return tr(ESCAPED_TEXT)
	if player.health.destroyed:
		return _destroyed_text()
	if portal_open():
		return tr(PORTAL_TEXT)
	var missing: int = maxi(manager.quota - progress.kills_for(player), 0)
	if missing == 0:
		return ""
	return tr(MISSING_ONE_TEXT) if missing == 1 else tr(MISSING_TEXT) % missing


func _destroyed_text() -> String:
	if manager.state == RoundManager.State.PURGE:
		return tr(PURGED_TEXT)
	if progress.is_eliminated(player):
		return tr(NO_LIVES_TEXT)
	var wait: float = respawner.time_left(player) if respawner != null else INF
	return tr(RESPAWN_TEXT) % wait if is_finite(wait) else tr(DESTROYED_TEXT)


func status_color() -> Color:
	if _escaped:
		return player.stats.color
	if player.health.destroyed:
		return HudDraw.BAD_COLOR
	return player.stats.color if portal_open() else HudDraw.MUTED_COLOR


func _on_area_changed(runner: Runner, area_id: int) -> void:
	if runner == player:
		_area = area_id


func _on_escaped(runner: Runner, _time_left: float) -> void:
	if runner == player:
		_escaped = true


func _on_intro(_domain_id: int, _round_index: int, _quota: int) -> void:
	_escaped = false


func _draw() -> void:
	if player == null or manager == null or progress == null or player.stats == null:
		return
	var tint: Color = player.stats.color
	var alarm: bool = manager.state == RoundManager.State.PURGE or is_warning()
	HudDraw.panel(self, Rect2(0.0, 0.0, WIDTH_PX, HEIGHT_PX),
			HudDraw.BAD_COLOR if alarm else tint)
	var pulse: float = HudDraw.blink_alpha(_blink_s) if is_warning() else 1.0
	var caption_color: Color = HudDraw.BAD_COLOR if is_warning() else HudDraw.MUTED_COLOR
	HudDraw.text(self, Vector2(0.0, CAPTION_TOP_PX), caption_text(), CAPTION_SIZE,
			Color(caption_color, pulse), HORIZONTAL_ALIGNMENT_CENTER, WIDTH_PX)
	HudDraw.figure(self, Vector2(WIDTH_PX * 0.5, CLOCK_TOP_PX), clock_text(), CLOCK_SIZE,
			Color(clock_color(), pulse), HORIZONTAL_ALIGNMENT_CENTER)
	var met: bool = progress.has_quota(player)
	_draw_cell(KILLS_X, tr(KILLS_LABEL), kills_text(), tint if met else HudDraw.TEXT_COLOR)
	_draw_cell(LIVES_X, tr(LIVES_LABEL), lives_text(),
			HudDraw.BAD_COLOR if progress.lives_left(player) <= 1 else HudDraw.TEXT_COLOR)
	if score != null:
		_draw_cell(SCORE_X, tr(SCORE_LABEL), score_text(), HudDraw.TEXT_COLOR)
	HudDraw.text(self, Vector2(0.0, STATUS_TOP_PX), status_text(), STATUS_SIZE,
			status_color(), HORIZONTAL_ALIGNMENT_CENTER, WIDTH_PX)


func _draw_cell(center: float, label: String, value: String, color: Color) -> void:
	var half: float = HudDraw.text_width(label, LABEL_SIZE) * 0.5
	HudDraw.text(self, Vector2(center - half, LABELS_TOP_PX), label, LABEL_SIZE,
			HudDraw.MUTED_COLOR)
	HudDraw.figure(self, Vector2(center, VALUES_TOP_PX), value, VALUE_SIZE, color,
			HORIZONTAL_ALIGNMENT_CENTER)
