class_name BotBrain
extends RunnerController
## PUR-051/052: controlador de bot con la máquina de estados de docs/06. Produce el mismo
## InputFrame que el jugador; piensa a `ai.think_hz` y entre pensamientos repite volante y
## acelerador, pero no las órdenes de un solo fotograma (salto, secundaria, cambio de slot).
## Solo dispara a lo que percibe (BotPerception) y respeta las reglas del BotDirector.

signal state_changed(from: String, to: String)

enum State { LEAVE_HUB, SEEK_WEAPONS, COMBAT, HUNT, DODGE, RETREAT, ESCAPE, FLEE_PURGE }

const STATE_NAMES := ["SALIR_HUB", "BUSCAR_ARMAS", "COMBATIR", "CAZAR", "ESQUIVAR",
		"RETIRADA", "ESCAPAR", "HUIR_PURGA"]
const ARRIVE_M := 3.0
const REPATH_S := 1.0
const CORNER_LOOKAHEAD_M := 10.0
const CORNER_SPEED_MPS := 11.0
const STUCK_SPEED_MPS := 1.5
const STUCK_AFTER_S := 1.2
const UNSTICK_S := 1.4
const UNSTICK_DRIVE_S := 0.6
## Distancia de combate preferida: dentro del láser pero sin chocar contra el rival.
const COMBAT_STANDOFF_M := 25.0
const CLOSE_M := 8.0
## Por debajo de esta distancia el duelo se hace a baja velocidad.
const DUEL_ROLL_M := 25.0
const DUEL_SPEED_MPS := 6.0
const AIM_JITTER_S := 0.4
const AIM_STEER_GAIN := 5.0
## Con el rival a la vista y más cerca que esto, apunta directo en vez de seguir la ruta: el
## láser llega a 150 m pero su cono es de ±15°, y persiguiendo por la malla casi no disparaba.
const AIM_RANGE_M := 60.0
## Otro rival visible debe estar a menos de esta fracción de la distancia actual para cambiar.
const SWITCH_TARGET_RATIO := 0.5
## Pie de la rampa del podio donde el bot se alinea antes de subir recto al portal.
const PORTAL_LINEUP_M := 14.0
const RAMP_ALIGN_M := 1.0
const FLANK_DEG := 60.0
const SHOCKWAVE_USE_M := 8.0
const DODGE_S := 1.0

var director: BotDirector
var difficulty: int = 1
var rng := RandomNumberGenerator.new()
var state: State = State.LEAVE_HUB
var target: Runner
var perception: BotPerception
var goal := Vector3.INF
var transitions: Array[Dictionary] = []
var _runner: Runner
var _path := PackedVector3Array()
var _path_index: int = 0
var _path_goal := Vector3.INF
var _repath_left: float = 0.0
var _think_left: float = 0.0
var _held := InputFrame.new()
var _reaction_left: float = 0.0
var _reacted_to: int = 0
var _aim_jitter_left: float = 0.0
var _aim_offset: float = 0.0
var _state_time: float = 0.0
var _stuck_s: float = 0.0
var _unstick_left: float = 0.0
var _unstick_dir := Vector3.FORWARD
var _dodge_side: float = 1.0
var _dodged: Dictionary = {}
var _pickup: Pickup
var _life: int = -1
var _clock: float = 0.0


func _ready() -> void:
	_runner = get_parent() as Runner
	perception = BotPerception.new(_runner)


func profile(key: String) -> float:
	return Balance.get_f("ai.difficulty.%d.%s" % [difficulty, key])


func has_tactic(tactic: String) -> bool:
	return tactic in Balance.get_a("ai.difficulty.%d.tactics" % difficulty)


func state_name() -> String:
	return STATE_NAMES[state]


## Ruta de navegación vigente (solo lectura, para depuración).
func route() -> PackedVector3Array:
	return _path.duplicate()


func sample() -> InputFrame:
	var delta: float = get_physics_process_delta_time()
	_clock += delta
	if _runner.health.life_id != _life:
		_on_new_life()
	_think_left -= delta
	if _think_left > 0.0:
		var repeat: InputFrame = _held.sanitized()
		repeat.jump = false
		repeat.secondary = false
		repeat.cycle_secondary = 0
		return repeat
	var period: float = 1.0 / maxf(1.0, Balance.get_f("ai.think_hz"))
	_think_left += period
	_held = think(maxf(period, delta))
	return _held.sanitized()


## Un pensamiento: percibe, elige estado y conduce. Público para pruebas deterministas.
func think(delta: float) -> InputFrame:
	_state_time += delta
	_reaction_left = maxf(0.0, _reaction_left - delta)
	_aim_jitter_left -= delta
	if _aim_jitter_left <= 0.0:
		# El error de puntería tiembla: un desvío fijo mayor que el cono del láser (±15°)
		# dejaba a los bots fáciles sin acertar nunca.
		_aim_jitter_left = AIM_JITTER_S
		_aim_offset = deg_to_rad(rng.randf_range(-1.0, 1.0) * profile("aim_error_deg"))
	_repath_left -= delta
	perception.update(delta, director.rivals_of(_runner))
	_choose_state()
	var frame := InputFrame.new()
	match state:
		State.LEAVE_HUB:
			_drive(frame, goal)
		State.SEEK_WEAPONS, State.RETREAT:
			_drive(frame, _pickup.global_position if _valid_pickup() else goal)
		State.COMBAT:
			_combat(frame)
		State.HUNT:
			_drive(frame, perception.last_known(target) if is_instance_valid(target) else goal)
		State.DODGE:
			_dodge(frame)
		State.ESCAPE, State.FLEE_PURGE:
			if director.progress.has_quota(_runner):
				_approach_portal(frame)
			else:
				_drive(frame, goal)
			_fire_if_blocked(frame)
	_unstick(frame, delta)
	return frame


func _on_new_life() -> void:
	_life = _runner.health.life_id
	perception.forget_all()
	_path = PackedVector3Array()
	_path_goal = Vector3.INF
	_held = InputFrame.new()
	_think_left = 0.0
	_stuck_s = 0.0
	_unstick_left = 0.0
	_dodged.clear()
	target = null
	_reacted_to = 0
	director.set_target(_runner, null)
	director.release_pickup(_runner)
	_pickup = null
	_set_state(State.LEAVE_HUB, true)


func _set_state(next: State, force: bool = false) -> void:
	if next == state and not force:
		return
	var previous: State = state
	if next != state:
		transitions.append({"t": snappedf(_clock, 0.01), "from": STATE_NAMES[state],
				"to": STATE_NAMES[next], "target": target.name if is_instance_valid(target)
				else ""})
	state = next
	_state_time = 0.0
	match state:
		State.LEAVE_HUB:
			var room: int = director.claim_room(_runner)
			goal = director.room_goal(room) if room > 0 else director.hub_center()
		State.ESCAPE:
			goal = director.portal_point()
		State.FLEE_PURGE:
			goal = director.portal_point() if director.progress.has_quota(_runner) else (
					director.hub_center())
		State.DODGE:
			_dodge_side = -1.0 if rng.randf() < 0.5 else 1.0
	if next != previous:
		state_changed.emit(STATE_NAMES[previous], STATE_NAMES[next])


func _choose_state() -> void:
	var next: int = _priority_state()
	if next == -1:
		next = _combat_state()
	if next == -1:
		next = _roam_state()
	if next == -2:
		_set_state(State.LEAVE_HUB, true)
	elif next >= 0:
		_set_state(next as State)


## Purga, cuota, esquiva y retirada mandan sobre el resto (−1: ninguna aplica).
func _priority_state() -> int:
	if director.manager.state == RoundManager.State.PURGE:
		return State.FLEE_PURGE
	if director.progress.has_quota(_runner):
		return State.ESCAPE
	var missile: Node3D = perception.incoming_missile()
	if state == State.DODGE and (missile != null or _state_time < DODGE_S * 0.5):
		return State.DODGE
	if state != State.DODGE and missile != null and _should_dodge(missile):
		return State.DODGE
	var integrity: float = _runner.health.current / _runner.stats.max_integrity
	var limit: String = "retreat_until_frac" if state == State.RETREAT else "retreat_below_frac"
	var hurt: bool = integrity < Balance.get_f("ai.states." + limit) or (
			state == State.RETREAT and integrity <= Balance.get_f("ai.states." + limit))
	if hurt and _seek_pickup(&"health_orb"):
		return State.RETREAT
	return -1


## COMBATIR se mantiene un momento tras perder la vista (otro Runner que cruza tapa el rayo):
## sin esa histéresis el bot saltaba a CAZAR y volvía varias veces por segundo.
func _combat_state() -> int:
	_update_target()
	if is_instance_valid(target) and (perception.can_see(target) or (state == State.COMBAT
			and perception.memory_age(target) < Balance.get_f("ai.states.combat_grace_s"))):
		return State.COMBAT
	if is_instance_valid(target) and perception.remembers(target):
		return State.HUNT
	return -1


## Sin rivales: termina la caza, sale del hub, busca armas o recorre otra sala (−2).
func _roam_state() -> int:
	if state == State.HUNT and _state_time < Balance.get_f("ai.states.hunt_timeout_s"):
		return State.HUNT
	if state == State.LEAVE_HUB and director.area_at(_runner.global_position) == 0:
		return State.LEAVE_HUB
	if not _runner.inventory.is_full() and _seek_pickup(&"weapon"):
		return State.SEEK_WEAPONS
	if state != State.LEAVE_HUB or _near(goal):
		return -2
	return State.LEAVE_HUB


## Objetivo pegajoso: conserva al rival mientras lo recuerde y el director lo permita; solo
## cambia si otro visible está a menos de la mitad de distancia. Recuperar al mismo rival no
## reinicia el tiempo de reacción.
func _update_target() -> void:
	var best: Runner = _closest_allowed(perception.visible_rivals())
	var keep: bool = is_instance_valid(target) and perception.remembers(target) and (
			director.may_target(_runner, target)) and not target.health.in_safe_zone
	if keep and best != null and best != target:
		var current: float = _runner.global_position.distance_to(target.global_position)
		var other: float = _runner.global_position.distance_to(best.global_position)
		keep = other >= current * SWITCH_TARGET_RATIO
	if keep:
		return
	if best == null:
		var remembered: Runner = perception.best_target()
		if remembered != null and director.may_target(_runner, remembered):
			best = remembered
	if best == target:
		return
	target = best
	director.set_target(_runner, target)
	if target != null and target.get_instance_id() != _reacted_to:
		_reacted_to = target.get_instance_id()
		_reaction_left = profile("reaction_s")


func _closest_allowed(rivals: Array[Runner]) -> Runner:
	var best: Runner
	var best_distance: float = INF
	for rival: Runner in rivals:
		var distance: float = _runner.global_position.distance_to(rival.global_position)
		if distance < best_distance and director.may_target(_runner, rival):
			best = rival
			best_distance = distance
	return best


func _should_dodge(missile: Node3D) -> bool:
	var id: int = missile.get_instance_id()
	if not _dodged.has(id):
		_dodged[id] = rng.randf() < profile("dodge_chance")
	return _dodged[id]


func _seek_pickup(kind: StringName) -> bool:
	if _valid_pickup() and _pickup.kind == kind:
		return true
	var best: Pickup
	var best_distance: float = INF
	var room: int = director.room_of(_runner)
	for pickup: Pickup in director.pickups_for(_runner, kind):
		var distance: float = _runner.global_position.distance_to(pickup.global_position)
		# Preferir la sala asignada: reparte a los bots en lugar de amontonarlos.
		if room > 0 and director.area_at(pickup.global_position) != room:
			distance += 80.0
		if distance < best_distance:
			best = pickup
			best_distance = distance
	_pickup = best
	director.claim_pickup(_runner, best)
	return best != null


func _valid_pickup() -> bool:
	return is_instance_valid(_pickup) and _pickup.available


func _near(point: Vector3) -> bool:
	return point == Vector3.INF or _flat(point - _runner.global_position).length() < ARRIVE_M * 2


func _combat(frame: InputFrame) -> void:
	# Sin línea de visión apunta a donde lo vio por última vez, no a su posición real.
	var seen_at: Vector3 = target.global_position if perception.can_see(target) else (
			perception.last_known(target))
	if seen_at == Vector3.INF:
		seen_at = target.global_position
	var to_target: Vector3 = _flat(seen_at - _runner.global_position)
	var distance: float = to_target.length()
	var side: float = 1.0 if (_runner.get_instance_id() % 2) == 0 else -1.0
	var aim: Vector3 = _runner.global_position + to_target.rotated(Vector3.UP, _aim_offset)
	if director.is_corridor(_runner.global_position):
		_pass_through_corridor(frame)
	elif distance > COMBAT_STANDOFF_M and not (distance < AIM_RANGE_M and perception.can_see(
			target)):
		var destination: Vector3 = seen_at
		var facing_us: bool = _flat(-target.global_basis.z).normalized().dot(
				-to_target.normalized()) > 0.7
		if has_tactic("flank") and facing_us and distance < COMBAT_STANDOFF_M * 2.0:
			destination = _runner.global_position + to_target.rotated(Vector3.UP,
					deg_to_rad(FLANK_DEG) * side)
		_drive(frame, destination)
	elif distance > CLOSE_M:
		# A media distancia apunta sin detenerse: un blanco quieto es fácil y frenar dejaba a
		# los bots parados la mitad del tiempo. Solo frena si el giro necesario es grande.
		var speed: float = _flat(_runner.velocity).length()
		# Apuntar pide más volante que conducir: el rival se mueve de lado.
		frame.steering = clampf(-_angle_to(aim) * AIM_STEER_GAIN, -1.0, 1.0)
		if distance > DUEL_ROLL_M:
			frame.throttle = 0.6 if absf(_angle_to(aim)) < 0.6 else 0.2
		else:
			# De cerca el rival sale del cono (±15°) más rápido de lo que se gira a toda
			# velocidad: rodar despacio deja que el giro alcance y sigue sin ser blanco quieto.
			frame.throttle = 0.25 if speed < DUEL_SPEED_MPS else 0.0
			frame.brake = 0.6 if speed > DUEL_SPEED_MPS * 1.5 else 0.0
	else:
		# Pegado al rival el rayo nace dentro de su casco: se abre de costado para separarse.
		frame.steering = _steer_to(_runner.global_position + to_target.rotated(Vector3.UP,
				PI / 2.0 * side))
		frame.throttle = 1.0
	if _reaction_left > 0.0:
		return
	var aimed: Runner = _runner.laser.acquire_target()
	frame.laser = aimed != null and perception.can_see(aimed)
	_use_secondary(frame, distance)


## En un corredor de 8 m no hay sitio para duelar: abrirse de costado estrellaba la moto
## contra la pared y tres bots quedaban trabados en la boca del hub. Sigue hacia su sala (o
## hacia donde iba) y dispara solo si alguien le cae en el cono del láser.
func _pass_through_corridor(frame: InputFrame) -> void:
	var room: int = director.room_of(_runner)
	var destination: Vector3 = director.room_center(room) if room > 0 else goal
	_drive(frame, destination)


## Sube al portal: la malla no cubre el podio, así que se alinea con la rampa más cercana
## (por la ruta de navegación) y desde su pie conduce recto hasta el centro.
func _approach_portal(frame: InputFrame) -> void:
	var center: Vector3 = director.portal_point()
	var offset: Vector3 = _flat(_runner.global_position - center)
	var axis: Vector3 = Vector3.FORWARD
	for candidate: Vector3 in PenalAltiplanoGreybox.GATES.values():
		if offset.dot(candidate) > offset.dot(axis):
			axis = candidate
	var along: float = offset.dot(axis)
	var lateral: float = (offset - axis * along).length()
	if along > PORTAL_LINEUP_M + ARRIVE_M or lateral > RAMP_ALIGN_M:
		_drive(frame, center + axis * PORTAL_LINEUP_M)
		return
	var angle: float = _angle_to(center)
	frame.steering = _steer_to(center)
	frame.throttle = 0.6 if absf(angle) < 0.3 else 0.0
	frame.brake = 0.0 if absf(angle) < 0.3 else 0.8


func _use_secondary(frame: InputFrame, distance: float) -> void:
	var inventory: InventoryComponent = _runner.inventory
	if inventory.slots.is_empty() or _runner.secondary.cooldown_left > 0.0:
		return
	var selected: StringName = inventory.selected_weapon()
	if selected == &"shockwave" and distance < SHOCKWAVE_USE_M:
		frame.secondary = true
	elif selected == &"missile" and distance < SHOCKWAVE_USE_M and &"shockwave" in inventory.slots:
		# Con el rival encima, la onda pega seguro; el misil puede esperar.
		frame.cycle_secondary = 1
	elif selected == &"missile" and _runner.missile_lock.locked_target() == target:
		frame.secondary = true
	elif selected == &"shockwave" and &"missile" in inventory.slots:
		frame.cycle_secondary = 1
	elif selected not in [&"missile", &"shockwave"]:
		frame.cycle_secondary = 1


func _dodge(frame: InputFrame) -> void:
	var missile: Node3D = perception.incoming_missile()
	if missile == null:
		_drive(frame, goal)
		return
	var away: Vector3 = _flat(_runner.global_position - missile.global_position)
	var side: Vector3 = away.cross(Vector3.UP).normalized() * _dodge_side
	frame.steering = _steer_to(_runner.global_position + side * 10.0)
	frame.throttle = 1.0
	var speed: float = Balance.get_f("weapons.missile.speed_mps")
	if away.length() / speed < Balance.get_f("ai.states.dodge_jump_s"):
		frame.jump = true


## Durante la huida solo dispara si un rival le cierra el paso por delante.
func _fire_if_blocked(frame: InputFrame) -> void:
	var aimed: Runner = _runner.laser.acquire_target()
	if aimed != null and perception.can_see(aimed) and _runner.global_position.distance_to(
			aimed.global_position) < COMBAT_STANDOFF_M:
		frame.laser = true


## Sigue la ruta de navegación hacia `destination`, con frenada antes de curvas cerradas.
func _drive(frame: InputFrame, destination: Vector3) -> void:
	if destination == Vector3.INF:
		frame.brake = 1.0
		return
	if _path_goal.distance_to(destination) > ARRIVE_M or _repath_left <= 0.0 or _path.is_empty():
		_path = director.navigation.path(_runner.global_position, destination)
		_path_goal = destination
		_path_index = 1 if _path.size() > 1 else 0
		_repath_left = REPATH_S
	var waypoint: Vector3 = destination
	while _path_index < _path.size():
		waypoint = _path[_path_index]
		if _flat(waypoint - _runner.global_position).length() > ARRIVE_M:
			break
		_path_index += 1
	if _path_index >= _path.size():
		waypoint = destination
	var angle: float = _angle_to(waypoint)
	frame.steering = _steer_to(waypoint)
	frame.throttle = 1.0 if absf(angle) < 0.6 else 0.4
	var speed: float = _flat(_runner.velocity).length()
	var to_corner: float = _flat(waypoint - _runner.global_position).length()
	if to_corner < CORNER_LOOKAHEAD_M and _corner_angle() > deg_to_rad(50.0):
		frame.throttle = 0.5
		frame.brake = 0.5 if speed > CORNER_SPEED_MPS else 0.0
	if absf(angle) > 1.2:
		frame.brake = 0.6 if speed > CORNER_SPEED_MPS * 0.5 else 0.0


## Atasco: sin marcha atrás. Primero gira en el sitio 90° hacia el lado de la ruta (o al azar)
## y después sale recto un momento; luego recalcula la ruta.
func _unstick(frame: InputFrame, delta: float) -> void:
	if _unstick_left > 0.0:
		_unstick_left -= delta
		if _unstick_left > UNSTICK_DRIVE_S and absf(_angle_to(_unstick_point())) > 0.3:
			frame.steering = _steer_to(_unstick_point())
			frame.throttle = 0.0
			frame.brake = 1.0
		else:
			_unstick_left = minf(_unstick_left, UNSTICK_DRIVE_S)
			frame.steering = 0.0
			frame.throttle = 0.8
			frame.brake = 0.0
		frame.laser = false
		return
	var speed: float = _flat(_runner.velocity).length()
	if frame.throttle > 0.3 and speed < STUCK_SPEED_MPS and _runner.is_on_floor():
		_stuck_s += delta
	else:
		_stuck_s = 0.0
	if _stuck_s > STUCK_AFTER_S:
		_stuck_s = 0.0
		_unstick_left = UNSTICK_S
		_repath_left = 0.0
		var side: float = signf(-frame.steering)
		if absf(frame.steering) < 0.1:
			side = -1.0 if rng.randf() < 0.5 else 1.0
		_unstick_dir = _flat(-_runner.global_basis.z).normalized().rotated(Vector3.UP,
				PI / 2.0 * side)


func _unstick_point() -> Vector3:
	return _runner.global_position + _unstick_dir * 5.0


func _corner_angle() -> float:
	if _path_index + 1 >= _path.size():
		return 0.0
	var a: Vector3 = _flat(_path[_path_index] - _runner.global_position)
	var b: Vector3 = _flat(_path[_path_index + 1] - _path[_path_index])
	if a.length() < 0.01 or b.length() < 0.01:
		return 0.0
	return a.angle_to(b)


func _angle_to(point: Vector3) -> float:
	var forward: Vector3 = _flat(-_runner.global_basis.z).normalized()
	var wanted: Vector3 = _flat(point - _runner.global_position).normalized()
	if wanted.length() < 0.01:
		return 0.0
	return atan2(forward.cross(wanted).y, forward.dot(wanted))


func _steer_to(point: Vector3) -> float:
	return clampf(-_angle_to(point) * 2.5, -1.0, 1.0)


func _flat(vector: Vector3) -> Vector3:
	return Vector3(vector.x, 0.0, vector.z)
