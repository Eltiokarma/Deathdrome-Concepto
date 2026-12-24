class_name CenterMessages
extends Control
## docs/05 §3 «Mensajes centrales». Solo ESCUCHA a EventBus y lee al Runner del jugador.
## Un mensaje a la vez (el más importante gana) y, aparte, el aviso de fijación parpadeante.

enum Priority { PICKUP, SCORE, ROUND }

const INTRO_S := 4.0
const GO_S := 1.0
const PICKUP_S := 1.5
const QUOTA_S := 3.0
const PURGE_S := 3.0
const MERCY_S := 1.5
const ANTIGRAV_S := 2.0
const FADE_S := 0.3
const BLINK_HZ := 3.0
const MESSAGE_FONT_SIZE := 30
const ALERT_FONT_SIZE := 26
const OUTLINE_PX := 8
## Fracción del alto de pantalla: bajo la etiqueta de estado y el marcador, sobre el Runner.
const MESSAGE_ANCHOR_Y := 0.44
const ALERT_ANCHOR_Y := 0.52
const WHITE := Color.WHITE
const RED := Color(1.0, 0.22, 0.2)
const GOLD := Color(1.0, 0.82, 0.25)
const INTRO_TEXT := "RONDA %d — %d BAJAS PARA ESCAPAR"
const INTRO_TEXT_ONE := "RONDA %d — 1 BAJA PARA ESCAPAR"
const GO_TEXT := "¡VAMOS!"
const QUOTA_TEXT := "CUOTA CUMPLIDA — VUELVE AL ÁREA 0"
const PURGE_TEXT := "PURGA"
const MERCY_TEXT := "REMATE +%d"
const ANTIGRAV_TEXT := "ANTIGRAVEDAD · %d s"
const ANTIGRAV_COLOR := Color(0.72, 0.64, 1.0)
const STUNNED_TEXT := "ATURDIDO"
const STUNNED_COLOR := Color(0.55, 0.7, 1.0)
const DRAINED_TEXT := "BARRERA DRENADA"
const DRAINED_COLOR := Color(0.7, 1.0, 0.35)
const DRAINED_S := 2.0
const LOCKED_TEXT := "⚠ TE TIENEN FIJADO ⚠"
const MERCY_REASON := &"mercy_kill"
const PICKUP_TEXT := {
	&"missile": "MISIL RECOGIDO",
	&"shockwave": "ONDA DE CHOQUE RECOGIDA",
	&"ram": "EMBESTIDA RECOGIDA",
	&"drainer": "DRENADOR RECOGIDO",
	&"ion_whip": "LÁTIGO IÓNICO RECOGIDO",
	&"health_orb": "SALUD RECOGIDA",
	&"life_credit": "CRÉDITO DE VIDA RECOGIDO",
	&"key": "LLAVE RECOGIDA",
	&"cloak": "CAMUFLAJE RECOGIDO",
	&"repair_kit": "REPARACIÓN RECOGIDA",
	&"armor_shell": "BLINDAJE RECOGIDO",
	&"shield": "ESCUDO RECOGIDO",
	&"decoy": "SEÑUELO RECOGIDO",
	&"decoys": "SEÑUELOS RECOGIDOS",
}
const PICKUP_DEFAULT := "%s RECOGIDO"

## Runner del jugador; sin él solo se muestran los mensajes de ronda.
var player: Runner
var _message := Label.new()
var _alert := Label.new()
var _left_s: float = 0.0
var _priority: int = -1
var _lockers: Dictionary = {}
var _blink_s: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_setup_label(_message)
	_setup_label(_alert)
	_alert.text = LOCKED_TEXT
	_alert.add_theme_color_override("font_color", RED)
	_layout()
	get_viewport().size_changed.connect(_layout)
	UserSettings.changed.connect(func(key: StringName) -> void:
		if key == UserSettingsStore.HUD_SCALE:
			_layout())
	EventBus.round_intro_started.connect(_on_intro)
	EventBus.round_started.connect(_on_round_started)
	EventBus.purge_started.connect(_on_purge)
	EventBus.quota_reached.connect(_on_quota_reached)
	EventBus.pickup_collected.connect(_on_pickup)
	EventBus.antigrav_started.connect(_on_antigrav)
	EventBus.score_changed.connect(_on_score)
	EventBus.runner_stunned.connect(_on_stunned)
	EventBus.runner_drained.connect(_on_drained)
	EventBus.lock_started.connect(_on_lock_started)
	EventBus.lock_lost.connect(_on_lock_lost)
	set_process(false)


func _process(delta: float) -> void:
	advance(delta)


## Avanza temporizadores y parpadeo. Público para las pruebas.
func advance(delta: float) -> void:
	if _left_s > 0.0:
		_left_s = maxf(0.0, _left_s - delta)
		_message.modulate.a = clampf(_left_s / FADE_S, 0.0, 1.0)
		if _left_s == 0.0:
			_message.hide()
			_priority = -1
	_prune_lockers()
	if is_locked():
		_blink_s += delta
		_alert.modulate.a = HudDraw.blink_alpha(_blink_s, BLINK_HZ, 0.25)
	_alert.visible = is_locked()
	set_process(_left_s > 0.0 or is_locked())


## Texto del mensaje en pantalla; vacío si no hay ninguno.
func message_text() -> String:
	return _message.text if _message.visible else ""


func message_color() -> Color:
	return _message.get_theme_color("font_color")


func is_locked() -> bool:
	return not _lockers.is_empty()


func alert_text() -> String:
	return _alert.text if _alert.visible else ""


static func pickup_text(pickup_id: StringName) -> String:
	if PICKUP_TEXT.has(pickup_id):
		return TranslationServer.translate(PICKUP_TEXT[pickup_id])
	return PICKUP_DEFAULT % str(pickup_id).replace("_", " ").to_upper()


func _setup_label(label: Label) -> void:
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", OUTLINE_PX)
	label.hide()
	add_child(label)


## Posición explícita: centrado horizontal y a una fracción fija del alto de la pantalla.
func _layout() -> void:
	var screen: Vector2 = get_viewport_rect().size
	var board_end: float = (MatchHud.MARGIN_PX + MatchBoard.full_height()) * (
			UserSettings.hud_scale())
	for entry: Array in [[_message, MESSAGE_ANCHOR_Y, MESSAGE_FONT_SIZE],
			[_alert, ALERT_ANCHOR_Y, ALERT_FONT_SIZE]]:
		var label: Label = entry[0]
		label.add_theme_font_size_override("font_size",
				roundi(entry[2] * UserSettings.hud_scale()))
		var height: float = label.get_minimum_size().y
		# Con el HUD ampliado el marcador baja: el mensaje no puede quedarle debajo.
		var drop: float = maxf(0.0, board_end - screen.y * MESSAGE_ANCHOR_Y
				+ _message.get_minimum_size().y * 0.5)
		label.position = Vector2(0.0, screen.y * float(entry[1]) - height * 0.5 + drop)
		label.size = Vector2(screen.x, height)


func _show(text: String, color: Color, seconds: float, priority: int) -> void:
	if _left_s > 0.0 and priority < _priority:
		return
	_message.text = text
	_message.add_theme_color_override("font_color", color)
	_message.modulate.a = 1.0
	_message.show()
	_layout()
	_left_s = seconds
	_priority = priority
	set_process(true)


func _player_color() -> Color:
	if is_instance_valid(player) and player.stats != null:
		return player.stats.color
	return WHITE


func _is_player(runner: Runner) -> bool:
	return is_instance_valid(player) and runner == player


func _prune_lockers() -> void:
	for id: int in _lockers.keys():
		var attacker: Runner = _lockers[id].get_ref() as Runner
		if attacker == null or attacker.is_queued_for_deletion() or not _is_player(
				attacker.missile_lock.target):
			_lockers.erase(id)


func _on_intro(_domain: int, round_index: int, quota: int) -> void:
	_lockers.clear()
	_alert.hide()
	_show(tr(INTRO_TEXT_ONE) % round_index if quota == 1 else tr(INTRO_TEXT) % [round_index, quota],
			WHITE, INTRO_S, Priority.ROUND)


func _on_round_started() -> void:
	_show(tr(GO_TEXT), _player_color(), GO_S, Priority.ROUND)


func _on_purge() -> void:
	_show(tr(PURGE_TEXT), RED, PURGE_S, Priority.ROUND)


func _on_quota_reached(runner: Runner) -> void:
	if _is_player(runner):
		_show(tr(QUOTA_TEXT), _player_color(), QUOTA_S, Priority.ROUND)


func _on_pickup(runner: Runner, pickup_id: StringName) -> void:
	if _is_player(runner):
		_show(pickup_text(pickup_id), WHITE, PICKUP_S, Priority.PICKUP)


## Solo para quien pisó el botón: le dice cuánto dura la sección que acaba de encender.
func _on_antigrav(_zone: Node3D, trigger: Runner, seconds: float) -> void:
	if _is_player(trigger):
		_show(tr(ANTIGRAV_TEXT) % roundi(seconds), ANTIGRAV_COLOR, ANTIGRAV_S, Priority.PICKUP)


func _on_score(runner: Runner, delta: int, reason: StringName) -> void:
	if _is_player(runner) and reason == MERCY_REASON:
		_show(tr(MERCY_TEXT) % delta, GOLD, MERCY_S, Priority.SCORE)


func _on_stunned(runner: Runner, seconds: float) -> void:
	if _is_player(runner):
		_show(tr(STUNNED_TEXT), STUNNED_COLOR, seconds, Priority.SCORE)


func _on_drained(victim: Runner, _source: Runner) -> void:
	if _is_player(victim):
		_show(tr(DRAINED_TEXT), DRAINED_COLOR, DRAINED_S, Priority.SCORE)


func _on_lock_started(attacker: Runner, target: Runner, _weapon: StringName) -> void:
	if not _is_player(target) or not is_instance_valid(attacker):
		return
	_lockers[attacker.get_instance_id()] = weakref(attacker)
	_blink_s = 0.0
	_alert.modulate.a = 1.0
	_alert.show()
	set_process(true)


func _on_lock_lost(attacker: Runner, target: Runner) -> void:
	if not _is_player(target) or not is_instance_valid(attacker):
		return
	_lockers.erase(attacker.get_instance_id())
	_alert.visible = is_locked()
