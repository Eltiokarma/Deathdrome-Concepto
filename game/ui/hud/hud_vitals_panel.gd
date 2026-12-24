class_name HudVitalsPanel
extends Control
## docs/05 §3 «Barra inferior»: lo vital del jugador, junto y abajo a la izquierda. Integridad
## (PI) y energía de barrera como barras con su cifra. El color nunca avisa solo: la integridad
## baja o crítica y la barrera bloqueada llevan además su palabra.

enum Integrity { OK, LOW, CRITICAL, DESTROYED }

const WIDTH_PX := 340.0
const HEIGHT_PX := 96.0
const PAD_PX := 12.0
const ROW_PX := 40.0
const TOP_PX := 8.0
const BAR_DROP_PX := 24.0
const BAR_HEIGHT_PX := 10.0
const LABEL_SIZE := 12
const VALUE_SIZE := 18
const MAX_SIZE := 12
## Ancho reservado a « / 000» a la derecha de la cifra grande.
const MAX_WIDTH_PX := 44.0
const INTEGRITY_LABEL := "INTEGRIDAD"
const BARRIER_LABEL := "BARRERA"
const LOW_TEXT := "BAJA"
const CRITICAL_TEXT := "CRÍTICA"
const DESTROYED_TEXT := "DESTRUIDO"
const SHIELD_TEXT := "ESCUDO %.1f s"
const BLOCKED_TEXT := "BLOQUEADA"
const EMPTY_TEXT := "AGOTADA"

var player: Runner
var _blink_s: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(WIDTH_PX, HEIGHT_PX)


func _process(delta: float) -> void:
	_blink_s += delta
	queue_redraw()


func integrity_fraction() -> float:
	if player.health.maximum <= 0.0:
		return 0.0
	return clampf(player.health.current / player.health.maximum, 0.0, 1.0)


func integrity_state() -> Integrity:
	if player.health.destroyed:
		return Integrity.DESTROYED
	var fraction: float = integrity_fraction()
	if fraction < Balance.get_f("hud.integrity_critical_fraction"):
		return Integrity.CRITICAL
	if fraction <= Balance.get_f("hud.integrity_ok_fraction"):
		return Integrity.LOW
	return Integrity.OK


## PI enteros; hacia arriba, para que solo marque 0 un Runner destruido.
func integrity_text() -> String:
	return str(ceili(maxf(player.health.current, 0.0)))


func integrity_max_text() -> String:
	return "/ %d" % roundi(player.health.maximum)


## Palabra que acompaña a la barra: estado de la integridad o escudo de reaparición.
func integrity_note() -> String:
	match integrity_state():
		Integrity.DESTROYED:
			return tr(DESTROYED_TEXT)
		Integrity.CRITICAL:
			return tr(CRITICAL_TEXT)
		Integrity.LOW:
			return tr(LOW_TEXT)
	if player.health.spawn_shield_s > 0.0:
		return tr(SHIELD_TEXT) % player.health.spawn_shield_s
	return ""


func integrity_color() -> Color:
	match integrity_state():
		Integrity.OK:
			return HudDraw.GOOD_COLOR
		Integrity.LOW:
			return HudDraw.WARN_COLOR
	return HudDraw.BAD_COLOR


func barrier_fraction() -> float:
	if player.stats.barrier_energy <= 0.0:
		return 0.0
	return clampf(player.barrier.energy / player.stats.barrier_energy, 0.0, 1.0)


## Hacia abajo: marca 0 en cuanto ya no queda energía para emitir.
func barrier_text() -> String:
	return str(floori(maxf(player.barrier.energy, 0.0)))


func barrier_max_text() -> String:
	return "/ %d" % roundi(player.stats.barrier_energy)


func barrier_blocked() -> bool:
	return player.status.barrier_block_left > 0.0


func barrier_note() -> String:
	if barrier_blocked():
		return tr(BLOCKED_TEXT)
	return tr(EMPTY_TEXT) if floori(player.barrier.energy) <= 0 else ""


func _draw() -> void:
	if player == null or player.stats == null:
		return
	var tint: Color = player.stats.color
	HudDraw.panel(self, Rect2(0.0, 0.0, WIDTH_PX, HEIGHT_PX), tint)
	var state_color: Color = integrity_color()
	var urgent: bool = integrity_state() == Integrity.CRITICAL
	_draw_row(TOP_PX, tr(INTEGRITY_LABEL), integrity_note(), state_color, integrity_text(),
			integrity_max_text(), integrity_fraction(), state_color, urgent)
	var blocked: bool = barrier_blocked()
	_draw_row(TOP_PX + ROW_PX, tr(BARRIER_LABEL), barrier_note(), HudDraw.BAD_COLOR,
			barrier_text(), barrier_max_text(), barrier_fraction(), tint, blocked)


func _draw_row(
	top: float, label: String, note: String, note_color: Color, value: String,
	maximum: String, fraction: float, fill: Color, blinking: bool,
) -> void:
	var right: float = WIDTH_PX - PAD_PX
	var drop: float = float(VALUE_SIZE - LABEL_SIZE)
	var pulse: float = HudDraw.blink_alpha(_blink_s) if blinking else 1.0
	HudDraw.text(self, Vector2(PAD_PX, top + drop), label, LABEL_SIZE, HudDraw.MUTED_COLOR)
	if note != "":
		var note_left: float = PAD_PX + HudDraw.text_width(label, LABEL_SIZE) + 10.0
		HudDraw.text(self, Vector2(note_left, top + drop), note, LABEL_SIZE,
				Color(note_color, pulse))
	HudDraw.figure(self, Vector2(right - MAX_WIDTH_PX, top), value, VALUE_SIZE,
			HudDraw.TEXT_COLOR)
	HudDraw.figure(self, Vector2(right, top + drop), maximum, MAX_SIZE, HudDraw.MUTED_COLOR)
	HudDraw.bar(self, Rect2(PAD_PX, top + BAR_DROP_PX, WIDTH_PX - PAD_PX * 2.0, BAR_HEIGHT_PX),
			fraction, Color(fill, pulse))
