class_name BotsPreviewCamera
extends Camera3D
## Cámara de revisión de `--bots-preview`: sigue a un bot y cada SWITCH_S elige otro,
## prefiriendo al que combate y, si nadie combate, al más rápido. Muestra quién es y en qué
## estado está; no modifica nada del juego.
## Planos: persecución baja detrás del bot; si combate o tiene un rival cerca, alterna con un
## plano lateral que encuadra bot y rival, y con un plano alto general cuando hay un grupo.
## Corta en seco al cambiar de plano o de bot; dentro de un plano sigue con suavidad (también
## en altura, para saltos y planeos). Un rayo contra el mundo la acerca antes de que atraviese
## muros o techos (los techos ocultos siguen teniendo colisión).

enum Shot { CHASE, SIDE, WIDE }

const SWITCH_S := 6.0
## Duración de cada plano mientras hay combate; sin combate solo hay persecución.
const SHOT_S := 2.0
## Persecución: atrás y arriba del bot, mirando un poco por delante de él.
const BACK_M := 8.5
const UP_M := 4.0
## Si la persecución baja queda tapada (pared detrás), prueba estas alturas y distancias.
const CHASE_ALT_UP_M: Array[float] = [7.0, 10.0]
const CHASE_ALT_BACK_M: Array[float] = [7.0, 5.0]
const LOOK_AHEAD_M := 4.0
const LOOK_UP_M := 1.2
## Lateral: al costado de la línea bot–rival, más lejos cuanto más separados estén.
const SIDE_BASE_M := 6.0
const SIDE_SPREAD := 0.6
const SIDE_UP_M := 2.5
## Rival: el objetivo del cerebro o el bot más cercano dentro de este radio.
const RIVAL_M := 25.0
## Plano alto general: 3+ bots a menos de GROUP_M del seguido.
const GROUP_M := 30.0
const GROUP_MIN := 3
const WIDE_BACK_M := 12.0
const WIDE_UP_M := 10.0
## Un plano que el rayo recorta por debajo de esta fracción de su distancia no se usa.
const MIN_CLEAR_FRAC := 0.55
## Suavizado (1/s) del desfase respecto al bot, de la mirada y de la altura absoluta: el
## desfase relativo no se atrasa con la velocidad; la altura sigue saltos y planeos con calma.
const FOLLOW_RESPONSE := 4.0
const LOOK_RESPONSE := 7.0
const HEIGHT_RESPONSE := 3.0
## Colisión: punto de apoyo sobre el bot, capa del mundo y margen contra la pared.
const PIVOT_UP_M := 1.6
const WORLD_MASK := 1
const WALL_MARGIN_M := 0.6

## Con el juego acelerado los planos duran lo mismo para quien mira, no para la simulación.
var real_time: bool = false
## Solo persecución: los planos lateral y alto a veces encuadran una pared.
var chase_only: bool = false
var switch_s: float = SWITCH_S
## Rótulo de revisión (estado del bot, reloj). La espera de una partida va sin él.
var show_label: bool = true
## Rato que se queda con un bot recién destruido antes de saltar a otro: sin él la cámara
## se va en el mismo fotograma de la explosión y ni se ve ni se oye.
var linger_s: float = 0.0
var bots: Array[Runner] = []
## Reloj de la ronda para el rótulo (opcional).
var clock: RoundManager
var followed: Runner
var shot: Shot = Shot.CHASE
var _switch_left: float = 0.0
var _shot_left: float = 0.0
var _linger_left: float = 0.0
var _cut: bool = true
## Lado del plano lateral (+1/−1), fijado en cada corte.
var _side_sign: float = 1.0
## Desfases suavizados respecto al bot (posición deseada antes del recorte y punto de mira)
## y alturas absolutas suavizadas de ambos.
var _smooth_offset := Vector3.ZERO
var _smooth_look_offset := Vector3.ZERO
var _smooth_y: float = 0.0
var _smooth_look_y: float = 0.0
var _label := Label.new()


func _ready() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(_label)
	# Ocupa el hueco de la ayuda de teclas, que el sandbox oculta en esta vista.
	_label.position = Vector2(16, 54)
	_label.add_theme_font_size_override("font_size", 22)
	_label.modulate = Color(0.6, 0.95, 1.0)
	_label.visible = show_label


func _physics_process(delta: float) -> void:
	var watched_s: float = delta / maxf(Engine.time_scale, 0.01) if real_time else delta
	_switch_left -= watched_s
	_shot_left -= watched_s
	if _valid(followed):
		_linger_left = linger_s
	elif is_instance_valid(followed) and followed.health.destroyed and _linger_left > 0.0:
		_linger_left -= watched_s
		_frame(delta)
		return
	if _switch_left <= 0.0 or not _valid(followed):
		var previous: Runner = followed
		followed = pick()
		_switch_left = switch_s
		if followed != previous:
			shot = Shot.CHASE
			_shot_left = SHOT_S
			_cut = true
	if followed == null:
		return
	if _shot_left <= 0.0:
		_next_shot()
	_frame(delta)
	if show_label:
		_update_label()


## Empieza a seguir ya, con un corte en seco. Devuelve si hay algún bot que seguir.
func start() -> bool:
	followed = null
	_switch_left = 0.0
	_linger_left = 0.0
	_physics_process(0.0)
	return followed != null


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
	return best


## Rival encuadrable del bot seguido: su objetivo si sigue vivo, si no el bot más cercano.
func rival() -> Runner:
	var brain: BotBrain = followed.controller as BotBrain
	if brain != null and _valid(brain.target) and brain.target != followed:
		return brain.target
	var best: Runner
	var best_d: float = RIVAL_M
	for bot: Runner in bots:
		if bot == followed or not _valid(bot):
			continue
		var d: float = bot.global_position.distance_to(followed.global_position)
		if d < best_d:
			best = bot
			best_d = d
	return best


## Bots vivos (seguido incluido) a menos de GROUP_M del seguido.
func group() -> Array[Runner]:
	var near: Array[Runner] = []
	for bot: Runner in bots:
		if _valid(bot) and bot.global_position.distance_to(followed.global_position) < GROUP_M:
			near.append(bot)
	return near


## Elige el siguiente plano: persecución → lateral → alto, saltando los que no tienen sentido
## (sin combate ni rival, sin grupo) o que el rayo recorta demasiado.
func _next_shot() -> void:
	_shot_left = SHOT_S
	if chase_only:
		return
	var brain: BotBrain = followed.controller as BotBrain
	var fighting: bool = brain != null and brain.state == BotBrain.State.COMBAT
	var other: Runner = rival()
	var next: Shot = Shot.CHASE
	if fighting or other != null:
		for step: int in range(1, 3):
			var candidate: Shot = ((shot + step) % 3) as Shot
			if _shot_usable(candidate, other):
				next = candidate
				break
	if next != shot:
		shot = next
		_cut = true


func _shot_usable(candidate: Shot, other: Runner) -> bool:
	match candidate:
		Shot.SIDE:
			if other == null:
				return false
			_side_sign = _clearer_side(other)
			return _clear_frac(_pivot(), _wanted(Shot.SIDE, other)) >= MIN_CLEAR_FRAC
		Shot.WIDE:
			if group().size() < GROUP_MIN:
				return false
			return _clear_frac(_pivot(), _wanted(Shot.WIDE, other)) >= MIN_CLEAR_FRAC
	return true


## Coloca la cámara: posición deseada suavizada (o fijada en un corte), recorte por colisión
## y mirada suavizada.
func _frame(delta: float) -> void:
	var other: Runner = rival() if shot == Shot.SIDE else null
	if shot == Shot.SIDE and other == null:
		shot = Shot.CHASE
		_cut = true
	var bot_pos: Vector3 = followed.global_position
	var wanted: Vector3 = _wanted(shot, other)
	var look: Vector3 = _look_target(shot, other)
	if _cut:
		_smooth_offset = wanted - bot_pos
		_smooth_look_offset = look - bot_pos
		_smooth_y = wanted.y
		_smooth_look_y = look.y
		_cut = false
	else:
		_smooth_offset = _smooth_offset.lerp(wanted - bot_pos, _weight(FOLLOW_RESPONSE, delta))
		_smooth_look_offset = _smooth_look_offset.lerp(look - bot_pos,
				_weight(LOOK_RESPONSE, delta))
		_smooth_y = lerpf(_smooth_y, wanted.y, _weight(HEIGHT_RESPONSE, delta))
		_smooth_look_y = lerpf(_smooth_look_y, look.y, _weight(HEIGHT_RESPONSE, delta))
	var smooth_pos: Vector3 = bot_pos + _smooth_offset
	smooth_pos.y = _smooth_y
	var smooth_look: Vector3 = bot_pos + _smooth_look_offset
	smooth_look.y = _smooth_look_y
	global_position = _clipped(_pivot(), smooth_pos)
	if global_position.distance_squared_to(smooth_look) > 0.01:
		var up: Vector3 = Vector3.UP
		if absf((smooth_look - global_position).normalized().dot(up)) > 0.99:
			up = Vector3.FORWARD
		look_at(smooth_look, up)


func _weight(response: float, delta: float) -> float:
	return 1.0 - exp(-response * delta)


func _wanted(which: Shot, other: Runner) -> Vector3:
	var bot_pos: Vector3 = followed.global_position
	match which:
		Shot.SIDE:
			var middle: Vector3 = (bot_pos + other.global_position) / 2.0
			var spread: float = bot_pos.distance_to(other.global_position)
			return middle + _side_axis(other) * _side_sign * (SIDE_BASE_M + spread * SIDE_SPREAD) \
					+ Vector3.UP * SIDE_UP_M
		Shot.WIDE:
			return _centroid() + _back() * WIDE_BACK_M + Vector3.UP * WIDE_UP_M
	return _chase_position()


## Persecución baja; si el rayo la recorta demasiado, la primera alternativa más alta que
## quede libre (o la más libre de todas).
func _chase_position() -> Vector3:
	var pivot: Vector3 = _pivot()
	var best: Vector3 = followed.global_position + _back() * BACK_M + Vector3.UP * UP_M
	var best_frac: float = _clear_frac(pivot, best)
	for index: int in CHASE_ALT_UP_M.size():
		if best_frac >= MIN_CLEAR_FRAC:
			break
		var candidate: Vector3 = followed.global_position + _back() * CHASE_ALT_BACK_M[index] \
				+ Vector3.UP * CHASE_ALT_UP_M[index]
		var frac: float = _clear_frac(pivot, candidate)
		if frac > best_frac:
			best = candidate
			best_frac = frac
	return best


func _look_target(which: Shot, other: Runner) -> Vector3:
	var bot_pos: Vector3 = followed.global_position
	match which:
		Shot.SIDE:
			return (bot_pos + other.global_position) / 2.0 + Vector3.UP * LOOK_UP_M
		Shot.WIDE:
			return _centroid()
	return bot_pos - _back() * LOOK_AHEAD_M + Vector3.UP * LOOK_UP_M


## Hacia atrás del bot en horizontal (su +Z local).
func _back() -> Vector3:
	var back: Vector3 = followed.global_basis.z
	back.y = 0.0
	return back.normalized() if back.length_squared() > 0.0001 else Vector3.BACK


## Perpendicular horizontal a la línea bot–rival.
func _side_axis(other: Runner) -> Vector3:
	var line: Vector3 = other.global_position - followed.global_position
	line.y = 0.0
	if line.length_squared() < 0.0001:
		return followed.global_basis.x
	return Vector3.UP.cross(line.normalized())


func _clearer_side(other: Runner) -> float:
	var saved: float = _side_sign
	_side_sign = 1.0
	var right: float = _clear_frac(_pivot(), _wanted(Shot.SIDE, other))
	_side_sign = -1.0
	var left: float = _clear_frac(_pivot(), _wanted(Shot.SIDE, other))
	_side_sign = saved
	return 1.0 if right >= left else -1.0


func _centroid() -> Vector3:
	var near: Array[Runner] = group()
	var sum := Vector3.ZERO
	for bot: Runner in near:
		sum += bot.global_position
	return sum / maxf(1.0, near.size())


## Punto de apoyo del rayo sobre el bot, sin meterse en un techo bajo.
func _pivot() -> Vector3:
	var base: Vector3 = followed.global_position + Vector3.UP * 0.5
	return _clipped(base, followed.global_position + Vector3.UP * PIVOT_UP_M)


## `to`, o el punto de choque con el mundo menos WALL_MARGIN_M si hay algo entre medio.
func _clipped(from: Vector3, to: Vector3) -> Vector3:
	var hit: Dictionary = _ray(from, to)
	if hit.is_empty():
		return to
	var offset: Vector3 = to - from
	var reach: float = maxf(0.0, from.distance_to(hit.position) - WALL_MARGIN_M)
	return from + offset.normalized() * minf(reach, offset.length())


## Fracción del tramo `from`→`to` libre de mundo (1 si no choca).
func _clear_frac(from: Vector3, to: Vector3) -> float:
	var hit: Dictionary = _ray(from, to)
	var length: float = from.distance_to(to)
	if hit.is_empty() or length < 0.001:
		return 1.0
	return from.distance_to(hit.position) / length


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	if from.is_equal_approx(to):
		return {}
	var query := PhysicsRayQueryParameters3D.create(from, to, WORLD_MASK)
	query.hit_back_faces = true
	return get_world_3d().direct_space_state.intersect_ray(query)


func _update_label() -> void:
	var brain: BotBrain = followed.controller as BotBrain
	var time_text: String = ""
	var lives_text: String = ""
	if clock != null:
		var left: int = ceili(clock.seconds_left)
		time_text = "R%d · %d:%02d · " % [clock.round_index, left / 60, left % 60]
		var progress: RoundProgress = clock.get_node_or_null("RoundProgress") as RoundProgress
		if progress != null:
			lives_text = " · VIDAS %d" % progress.lives_left(followed)
	_label.text = "%sSIGUIENDO %s · %s · %s · %.0f PI%s" % [time_text, followed.name,
			String(followed.runner_id).to_upper(), brain.state_name() if brain != null else "—",
			followed.health.current, lives_text]


func _valid(bot: Runner) -> bool:
	return is_instance_valid(bot) and bot.is_in_group("runners") and not bot.health.destroyed
