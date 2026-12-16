class_name BotsPreviewCamera
extends Camera3D
## Cámara de revisión de `--bots-preview`: sigue a un bot desde atrás y arriba y cada
## SWITCH_S elige otro, prefiriendo al que combate y, si nadie combate, al más rápido.
## Muestra quién es y en qué estado está; no modifica nada del juego.

const SWITCH_S := 6.0
const BACK_M := 16.0
const UP_M := 11.0
const FOLLOW_RESPONSE := 3.0

var bots: Array[Runner] = []
## Reloj de la ronda para el rótulo (opcional).
var clock: RoundManager
var followed: Runner
var _switch_left: float = 0.0
var _label := Label.new()


func _ready() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(_label)
	# Ocupa el hueco de la ayuda de teclas, que el sandbox oculta en esta vista.
	_label.position = Vector2(16, 54)
	_label.add_theme_font_size_override("font_size", 22)
	_label.modulate = Color(0.6, 0.95, 1.0)


func _physics_process(delta: float) -> void:
	_switch_left -= delta
	if _switch_left <= 0.0 or not _valid(followed):
		followed = pick()
		_switch_left = SWITCH_S
	if followed == null:
		return
	var back: Vector3 = followed.global_basis.z
	back.y = 0.0
	var wanted: Vector3 = followed.global_position + back.normalized() * BACK_M + Vector3.UP * UP_M
	var weight: float = 1.0 - exp(-FOLLOW_RESPONSE * delta)
	global_position = global_position.lerp(wanted, weight)
	look_at(followed.global_position + Vector3.UP, Vector3.UP)
	var brain: BotBrain = followed.controller as BotBrain
	var time_text: String = ""
	if clock != null:
		var left: int = ceili(clock.seconds_left)
		time_text = "R%d · %d:%02d · " % [clock.round_index, left / 60, left % 60]
	_label.text = "%sSIGUIENDO %s · %s · %s · %.0f PI" % [time_text, followed.name,
			String(followed.runner_id).to_upper(), brain.state_name() if brain != null else "—",
			followed.health.current]


## Bot vivo en la arena con más interés: combate primero, luego velocidad.
func pick() -> Runner:
	var best: Runner
	var best_score: float = -INF
	for bot: Runner in bots:
		if not _valid(bot):
			continue
		var brain: BotBrain = bot.controller as BotBrain
		var score: float = Vector2(bot.velocity.x, bot.velocity.z).length()
		if brain != null and brain.state == BotBrain.State.COMBAT:
			score += 100.0
		if bot == followed:
			score -= 5.0
		if score > best_score:
			best = bot
			best_score = score
	if best != null and followed == null:
		global_position = best.global_position + Vector3.UP * UP_M * 2.0
	return best


func _valid(bot: Runner) -> bool:
	return is_instance_valid(bot) and bot.is_in_group("runners") and not bot.health.destroyed
