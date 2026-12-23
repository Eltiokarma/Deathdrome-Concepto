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
## Esquinas de la ruta: se dan por pasadas más cerca que el margen de la malla (radio 2 m).
## Con 3 m el bot cortaba cada esquina 1 m de más y raspaba rampas y pilares.
const WAYPOINT_M := 1.5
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
## Giro mayor que esto (rad): gira en el sitio.
const PIVOT_ANGLE := 1.2
## Barrido del casco (1,2 × 0,5 × 2,4 m) por delante al apuntar en combate.
const HULL_PROBE_M := 1.5
const HULL_PROBE_S := 0.4
## Táctica "air_attack": en combate a media distancia salta y planea disparando desde arriba
## (el láser apunta en 3D). Cada intento consume el enfriamiento aunque la tirada falle.
const AIR_ATTACK_MIN_M := 12.0
const AIR_ATTACK_MAX_M := 45.0
const AIR_ATTACK_COOLDOWN_S := 4.0
const AIR_MIN_SPEED_MPS := 4.0
## Ve una barrera ajena a menos de este tiempo de llegada: la salta (mide 1,2 m).
const BARRIER_HOP_S := 0.45
## Táctica "barrier": la suelta si un rival lo persigue de cerca por detrás.
const BARRIER_REAR_M := 15.0
const BARRIER_MIN_SPEED_MPS := 8.0
const BARRIER_HOLD_S := 1.0
const BARRIER_COOLDOWN_S := 6.0
## Bocas de portal: segundos de marcha que vigila por delante (y metros como mínimo).
const MOUTH_GUARD_S := 1.0
const MOUTH_GUARD_MIN_M := 6.0
## Barrera casi paralela a su rumbo: saltarla lo deja caer encima; se aparta de su línea.
const BARRIER_PARALLEL_DOT := 0.7
## Persiguiendo un pickup, acercarse menos que esto no cuenta como avance (ver _chase_pickup).
const PICKUP_PROGRESS_M := 1.0
## Misil sin fijación: a corta distancia y de frente sale recto y acierta igual.
const MISSILE_DUMBFIRE_M := 25.0
const MISSILE_DUMBFIRE_RAD := 0.1
## Margen del bot sobre el alcance del látigo y el cono de ayuda de látigo y drenador.
const WHIP_RANGE_FRAC := 0.9
const SECONDARY_AIM_FRAC := 0.8
## Orden de preferencia de las secundarias de ataque (ver `_wanted_secondary`).
const SECONDARY_ORDER: Array[StringName] = [
	&"shockwave", &"ion_whip", &"ram", &"drainer", &"missile",
]
## El drenador vuela a 40 m/s: el bot no lo lanza desde el borde de su alcance.
const DRAINER_RANGE_FRAC := 0.8
## Defensas: kit por debajo de la mitad; coraza/escudo desesperados, con el rival a la vista
## y a menos de DEFENSE_CLOSE_M.
const DEFENSE_REPAIR_FRAC := 0.5
const DEFENSE_DESPERATE_FRAC := 0.3
const DEFENSE_CLOSE_M := 30.0

var director: BotDirector
## Dificultad base (la asigna el director según `ai.difficulty_by_domain`).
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
## Boca de portal en la que acaba la ruta que conduce en este pensamiento (INF: ninguna).
var _mouth_goal := Vector3.INF
var _repath_left: float = 0.0
var _think_left: float = 0.0
var _held := InputFrame.new()
var _reaction_left: float = 0.0
var _reacted_to: int = 0
var _aim_jitter_left: float = 0.0
var _aim_offset: float = 0.0
var _state_time: float = 0.0
var _air_cooldown: float = 0.0
var _hull_probe := BoxShape3D.new()
var _barrier_left: float = 0.0
var _barrier_cooldown: float = 0.0
var _stuck_s: float = 0.0
var _unstick_left: float = 0.0
var _unstick_dir := Vector3.FORWARD
var _dodge_side: float = 1.0
var _dodged: Dictionary = {}
var _pickup: Pickup
## Segundos hasta volver a elegir pickup, por tipo: elegir mide rutas y no se hace cada vez.
var _pickup_wait: Dictionary = {}
var _pickup_stall: float = 0.0
var _pickup_closest: float = INF
## Pelea hacia la que va sin blanco (Vector3.INF: ninguna) y segundos hasta reconsiderarla.
var _focus := Vector3.INF
var _focus_left: float = 0.0
var _life: int = -1
var _clock: float = 0.0


func _ready() -> void:
	_runner = get_parent() as Runner
	perception = BotPerception.new(_runner)
	_hull_probe.size = Vector3(1.2, 0.5, 2.4)
	EventBus.runner_teleported.connect(_on_teleported)


## Ruta en `Balance` del perfil vigente: la dificultad base o, con la ayuda al jugador activa
## (PUR-054), un nivel menos. Quien ya está en la dificultad mínima no puede bajar de nivel y
## usa `ai.mercy_assist_profile`, más torpe que el nivel más bajo.
func profile_path() -> String:
	if director.mercy_assist_active() and difficulty <= Balance.get_i("ai.min_difficulty"):
		return "ai.mercy_assist_profile"
	return "ai.difficulty.%d" % director.effective_difficulty(difficulty)


func profile(key: String) -> float:
	return Balance.get_f("%s.%s" % [profile_path(), key])


func has_tactic(tactic: String) -> bool:
	return tactic in Balance.get_a(profile_path() + ".tactics")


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
	_focus_left -= delta
	for kind: StringName in _pickup_wait:
		_pickup_wait[kind] -= delta
	perception.update(delta, director.rivals_of(_runner))
	_choose_state()
	_chase_pickup(delta)
	_mouth_goal = Vector3.INF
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
	_use_barrier(frame, delta)
	_use_defense(frame)
	_air_moves(frame, delta)
	_unstick(frame, delta)
	_avoid_mouths(frame)
	return frame


## Defensas del inventario: señuelo o escudo ante un misil (o una fijación) encima; kit de
## reparación con la integridad a la mitad; coraza si está muy tocado con un rival cerca.
## Ciclar hasta la defensa y usarla manda sobre el disparo de la secundaria.
func _use_defense(frame: InputFrame) -> void:
	var wanted: StringName = _wanted_defense()
	if wanted == &"" or _runner.secondary.cooldown_left > 0.0 or _runner.secondary.is_charging():
		return
	frame.secondary = _runner.inventory.selected_weapon() == wanted
	frame.cycle_secondary = 0 if frame.secondary else 1


func _wanted_defense() -> StringName:
	var slots: Array[StringName] = _runner.inventory.slots
	var health: HealthComponent = _runner.health
	if slots.is_empty() or health.shield_s > 0.0 or health.armor_s > 0.0:
		return &""
	var threatened: bool = perception.incoming_missile() != null or _being_locked()
	var integrity: float = health.current / health.maximum
	var close: bool = is_instance_valid(target) and perception.can_see(target) and (
			_runner.global_position.distance_to(target.global_position) < DEFENSE_CLOSE_M)
	var order: Array[StringName] = []
	if threatened:
		order.append_array([&"decoy", &"shield", &"armor_shell"])
	if integrity < DEFENSE_REPAIR_FRAC and health.heal_left <= 0.0:
		order.append(&"repair_kit")
	if close and integrity < DEFENSE_DESPERATE_FRAC:
		order.append_array([&"armor_shell", &"shield"])
	for id: StringName in order:
		if id in slots:
			return id
	return &""


## Desde zona franca nadie mantiene una fijación (MissileLock la reinicia): basta el grupo.
func _being_locked() -> bool:
	for rival: Runner in _runner.get_tree().get_nodes_in_group(&"runners"):
		if rival != _runner and rival.missile_lock.target == _runner and (
				rival.missile_lock.progress >= 0.5):
			return true
	return false



## Apuntando, la moto va hacia donde mira, no por la ruta: si el casco chocaría con algo
## (muro, deflector, otro Runner, barrera) en HULL_PROBE_S, frena y termina de girar quieta.
func _hold_if_blocked(frame: InputFrame) -> void:
	if frame.throttle <= 0.0 or not _runner.is_on_floor():
		return
	var speed: float = _flat(_runner.velocity).length()
	var forward: Vector3 = _flat(-_runner.global_basis.z).normalized()
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _hull_probe
	query.transform = Transform3D(_runner.global_basis, _runner.global_position + Vector3.UP * 0.6)
	query.motion = forward * (HULL_PROBE_M + speed * HULL_PROBE_S)
	query.collision_mask = 35
	query.exclude = [_runner.get_rid()]
	var fractions: PackedFloat32Array = _runner.get_world_3d().direct_space_state.cast_motion(
			query)
	if fractions.size() == 2 and fractions[1] < 1.0:
		frame.throttle = 0.0
		frame.brake = 1.0 if speed > 2.0 else 0.0


## Salto por un portal de enlace: la ruta vieja apunta a la otra sala; se recalcula ya. La
## pelea y el pickup elegidos no se reconsideran aquí sino a su plazo (1 s como mucho):
## recién salido de la boca, volver por ella es el camino corto a casi todo. Reconsiderar
## en el acto daba un 40 % más de saltos y el doble de vueltas por el mismo portal.
func _on_teleported(runner: Runner, _from_room: int, _to_room: int) -> void:
	if runner == _runner:
		_path = PackedVector3Array()
		_stuck_s = 0.0


## No pisa sin querer la boca de un portal de enlace (duelando, esquivando, desatascándose o
## al pasar de largo): si en MOUTH_GUARD_S la cruzaría y su ruta no acaba en ella, gira por
## el lado al que ya se inclina y suelta gas. Saltar sin querer lo deja en otra sala, lejos
## de lo que iba a hacer, y le cuesta otro salto volver.
func _avoid_mouths(frame: InputFrame) -> void:
	var forward: Vector3 = _flat(-_runner.global_basis.z).normalized()
	var speed: float = _flat(_runner.velocity).length()
	var travel: Vector3 = _flat(_runner.velocity) * MOUTH_GUARD_S
	if travel.length() < MOUTH_GUARD_MIN_M:
		travel = forward * MOUTH_GUARD_MIN_M
	var mouth: Vector3 = director.navigation.mouth_ahead(_runner.global_position, travel,
			_mouth_goal)
	if mouth == Vector3.INF:
		return
	var to_mouth: Vector3 = _flat(mouth - _runner.global_position).normalized()
	var side: Vector3 = to_mouth.rotated(Vector3.UP, PI / 2.0)
	if forward.dot(side) < 0.0:
		side = -side
	frame.steering = _steer_to(_runner.global_position + side * 4.0 - to_mouth * 2.0)
	frame.throttle = minf(frame.throttle, 0.4)
	frame.brake = maxf(frame.brake, 0.6 if speed > CORNER_SPEED_MPS else 0.0)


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
	_air_cooldown = 0.0
	_barrier_left = 0.0
	_barrier_cooldown = 0.0
	target = null
	_reacted_to = 0
	director.set_target(_runner, null)
	_drop_pickup()
	director.plates.release(_runner)
	_focus = Vector3.INF
	_focus_left = 0.0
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
			goal = director.scout.meeting_point(_runner, room) if room > 0 else (
					director.hub_center())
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
		next = _hub_state()
	if next == -1:
		next = _detour_state()
	if next == -1:
		next = _combat_state()
	if next == -1:
		next = _roam_state()
	if next == -2:
		_set_state(State.LEAVE_HUB, true)
	elif next >= 0:
		_set_state(next as State)


## En el hub (zona franca) nadie hace daño: combatir o cazar desde ahí era disparar al aire y
## los bots pasaban un 14 % del tiempo dando vueltas por el hub. Sale hacia su sala.
func _hub_state() -> int:
	if director.area_at(_runner.global_position) != 0:
		return -1
	if state != State.LEAVE_HUB:
		target = null
		director.set_target(_runner, null)
		return -2
	return State.LEAVE_HUB


## Purga, cuota, esquiva y retirada mandan sobre el resto (−1: ninguna aplica). La retirada
## dura un orbe: camino de él sigue aunque se cure hasta `retreat_until_frac`; al recogerlo, o
## si se lo quitan, vuelve a mandar `retreat_below_frac`. Encadenar orbes hasta
## `retreat_until_frac` lo tenía el doble de tiempo fuera de la pelea, cruzando salas.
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
	var chasing: bool = state == State.RETREAT and _valid_pickup() and (
			_pickup.kind == &"health_orb")
	var limit: String = "retreat_until_frac" if chasing else "retreat_below_frac"
	var hurt: bool = integrity < Balance.get_f("ai.states." + limit) or (
			chasing and integrity <= Balance.get_f("ai.states." + limit))
	if hurt and _seek_pickup(&"health_orb"):
		return State.RETREAT
	return -1


## Suministros antes de seguir: un orbe de salud cercano si está tocado y un arma si le
## quedan slots libres (qué tan lejos va por ella lo decide _pick_weapon). Sin armas los
## bots pasaban la ronda casi solo con el láser.
func _detour_state() -> int:
	if director.area_at(_runner.global_position) <= 0:
		return -1
	var integrity: float = _runner.health.current / _runner.stats.max_integrity
	if integrity < Balance.get_f("ai.pickups.health_below_frac") and _seek_pickup(&"health_orb",
			Balance.get_f("ai.pickups.health_route_m")):
		return State.SEEK_WEAPONS
	if not _runner.inventory.is_full() and _seek_pickup(&"weapon"):
		return State.SEEK_WEAPONS
	_drop_pickup()
	return State.SEEK_WEAPONS if _seek_plate() else -1


## Placa de antigravedad que le queda de camino a la pelea a la que va (criterio en
## BotPlates): se desvía a pisarla y pone `goal` en ella. Después de salud y armas, y nunca
## por delante de la Purga, la cuota, la esquiva o la retirada (_priority_state). Con un
## rival a la vista, solo si la placa está más cerca que él y a `combat_route_m` de ruta.
func _seek_plate() -> bool:
	if not has_tactic("air_attack"):
		return false
	var plate: ZoneButton = director.plates.held(_runner)
	if float(_pickup_wait.get(&"plate", 0.0)) <= 0.0:
		_pickup_wait[&"plate"] = Balance.get_f("ai.pickups.rethink_s")
		var chasing: bool = is_instance_valid(target) and perception.remembers(target)
		var toward: Vector3 = perception.last_known(target) if chasing else _fight_spot()
		var rival_m: float = _rival_margin_m()
		var reach: String = "combat_route_m" if is_finite(rival_m) else "route_m"
		plate = director.plates.pick(_runner, toward,
				minf(rival_m, Balance.get_f("ai.antigrav." + reach)))
	if plate != null:
		goal = plate.global_position
	return plate != null


## COMBATIR se mantiene un momento tras perder la vista (otro Runner que cruza tapa el rayo):
## sin esa histéresis el bot saltaba a CAZAR y volvía varias veces por segundo.
func _combat_state() -> int:
	_update_target()
	if is_instance_valid(target) and (perception.can_see(target) or (state == State.COMBAT
			and perception.memory_age(target) < Balance.get_f("ai.states.combat_grace_s"))):
		return State.COMBAT
	if is_instance_valid(target) and perception.remembers(target):
		goal = perception.last_known(target)
		return State.HUNT
	return -1


## Sin rivales: va a la pelea que oye (CAZAR hacia el foco de ruido); si no se oye
## ninguna, termina la caza en curso y después sale hacia la sala con más rivales (−2).
func _roam_state() -> int:
	if state == State.LEAVE_HUB and director.area_at(_runner.global_position) == 0:
		return State.LEAVE_HUB
	var spot: Vector3 = _fight_spot()
	if spot != Vector3.INF:
		goal = spot
		return State.HUNT
	if state == State.HUNT and _state_time < Balance.get_f("ai.states.hunt_timeout_s") and (
			not _near(goal)):
		return State.HUNT
	if state != State.LEAVE_HUB or _near(goal):
		return -2
	return State.LEAVE_HUB


## Pelea en curso que más le conviene (calor / ruta). Se reconsidera cada
## `ai.heat.retarget_s`; al elegirla, pasa a contar como bot de esa sala.
func _fight_spot() -> Vector3:
	if _focus_left > 0.0:
		return _focus
	_focus_left = Balance.get_f("ai.heat.retarget_s")
	_focus = director.scout.fight_point(_runner, _focus)
	if _focus != Vector3.INF:
		director.assign_room(_runner, director.area_at(_focus))
	return _focus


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


## Reserva el pickup más conveniente por ruta (BotScout.pick) y lo conserva mientras siga
## siendo suyo: otro bot que llegue antes se lo quita. Reelige cada `ai.pickups.rethink_s`,
## o en el acto si pierde el que perseguía.
func _seek_pickup(kind: StringName, limit: float = INF) -> bool:
	var held: bool = _valid_pickup() and _pickup.kind == kind and director.scout.holds(
			_runner, _pickup)
	# Salvo en retirada (sin límite), un rival a la vista más cerca que el pickup manda.
	var rival_m: float = _rival_margin_m() if kind == &"weapon" or is_finite(limit) else INF
	# Si ya no está (lo recogió él u otro bot) o le quitaron la reserva, elige ya: esperar el
	# plazo lo dejaba hasta un segundo yendo a otra parte antes de volver por el siguiente.
	var lost: bool = is_instance_valid(_pickup) and _pickup.kind == kind and not held
	if float(_pickup_wait.get(kind, 0.0)) > 0.0 and not lost:
		return held and _runner.global_position.distance_to(_pickup.global_position) < rival_m
	_pickup_wait[kind] = Balance.get_f("ai.pickups.rethink_s")
	var previous: Pickup = _pickup
	_pickup = _pick_weapon(rival_m) if kind == &"weapon" else director.scout.pick(_runner, kind,
			minf(limit, rival_m))
	# No había de este tipo (un orbe para un bot tocado): sigue con el arma que perseguía.
	# Sin esto la soltaba en cada elección de orbe y pasaba a CAZAR hasta volver a elegir arma.
	if _pickup == null and is_instance_valid(previous) and previous.kind != kind and (
			director.scout.restore(_runner, previous)):
		_pickup = previous
		return false
	if _pickup != previous:
		_pickup_stall = 0.0
		_pickup_closest = INF
	return _pickup != null


## Hasta dónde va por un arma. Con un rival a la vista, solo dentro de `rival_reach`
## (_rival_margin_m). Sin rivales: desarmado va lejos; con slots libres recoge lo cercano o
## lo que le queda de camino a la pelea (o al rival que caza); sin nada mejor que hacer, se
## arma.
func _pick_weapon(rival_reach: float) -> Pickup:
	var scout: BotScout = director.scout
	var unarmed: bool = _runner.inventory.slots.is_empty()
	if is_finite(rival_reach):
		var close: String = "combat_unarmed_route_m" if unarmed else "combat_topup_route_m"
		return scout.pick(_runner, &"weapon", minf(rival_reach, Balance.get_f("ai.pickups." + close)))
	var far: float = Balance.get_f("ai.pickups.unarmed_route_m")
	if unarmed:
		return scout.pick(_runner, &"weapon", far)
	var near: Pickup = scout.pick(_runner, &"weapon", Balance.get_f("ai.pickups.topup_route_m"))
	if near != null:
		return near
	var toward: Vector3 = _fight_spot()
	if is_instance_valid(target) and perception.remembers(target):
		toward = perception.last_known(target)
	if toward == Vector3.INF:
		return scout.pick(_runner, &"weapon", far)
	return scout.pick(_runner, &"weapon", far, toward, Balance.get_f("ai.pickups.detour_extra_m"))


## Hasta dónde puede ir por un pickup con rivales a la vista (INF sin ninguno): no más
## lejos que el rival más cercano. Desarmado arriesga más (`combat_unarmed_rival_mult`
## veces esa distancia): solo con el láser lleva las de perder.
func _rival_margin_m() -> float:
	var nearest: float = INF
	for rival: Runner in perception.visible_rivals():
		nearest = minf(nearest, _runner.global_position.distance_to(rival.global_position))
	if _runner.inventory.slots.is_empty():
		nearest *= Balance.get_f("ai.pickups.combat_unarmed_rival_mult")
	return nearest


func _drop_pickup() -> void:
	director.scout.release(_runner)
	_pickup = null


## Yendo por un pickup: si pasa `ai.pickups.give_up_s` sin acercarse (no lo alcanza, está
## trabado), lo deja por imposible un rato en vez de dar vueltas a su alrededor.
func _chase_pickup(delta: float) -> void:
	if state not in [State.SEEK_WEAPONS, State.RETREAT] or not _valid_pickup():
		return
	var distance: float = _runner.global_position.distance_to(_pickup.global_position)
	if distance < _pickup_closest - PICKUP_PROGRESS_M:
		_pickup_closest = distance
		_pickup_stall = 0.0
		return
	_pickup_stall += delta
	if _pickup_stall > Balance.get_f("ai.pickups.give_up_s"):
		director.scout.give_up(_runner, _pickup)
		_pickup = null
		_pickup_wait.clear()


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
		_hold_if_blocked(frame)
	else:
		# Pegado al rival el rayo nace dentro de su casco: se abre de costado para separarse.
		frame.steering = _steer_to(_runner.global_position + to_target.rotated(Vector3.UP,
				PI / 2.0 * side))
		frame.throttle = 1.0
		_hold_if_blocked(frame)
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
	if selected != _wanted_secondary(distance):
		frame.cycle_secondary = 1
	elif _secondary_ready(selected, distance):
		frame.secondary = true


## Arma del inventario que conviene a esta distancia: la onda con el rival encima, el
## látigo a su alcance si el rival se puede aturdir, la embestida dentro de su alcance de
## fijación, el drenador a tiro contra quien no esté drenado y, si no, el misil. Sin nada
## mejor, se queda con la primera arma de ataque que
## lleve; &"" si solo lleva defensas.
func _wanted_secondary(distance: float) -> StringName:
	var slots: Array[StringName] = _runner.inventory.slots
	for id: StringName in SECONDARY_ORDER:
		if id in slots and _secondary_fits(id, distance):
			return id
	for id: StringName in slots:
		if id in SecondaryWeapon.FIREABLE:
			return id
	return &""


## Si el arma `id` conviene a esta distancia y contra este rival (el misil vale siempre).
func _secondary_fits(id: StringName, distance: float) -> bool:
	match id:
		&"shockwave":
			return distance < SHOCKWAVE_USE_M
		&"ion_whip":
			return _whip_worth(distance)
		&"ram":
			return distance < Balance.get_f("weapons.ram.lock_range_m")
		&"drainer":
			return _drainer_worth(distance)
	return id == &"missile"


## Condición de disparo propia de cada arma, ya seleccionada.
func _secondary_ready(selected: StringName, distance: float) -> bool:
	match selected:
		&"shockwave":
			return distance < SHOCKWAVE_USE_M
		&"missile":
			var locked: Runner = _runner.missile_lock.locked_target()
			return locked == target or _dumbfire_ready(distance)
		&"ram":
			# Solo embiste con el blanco fijado: fallar deja lento y vendido.
			return target != null and _runner.missile_lock.locked_target() == target
		&"ion_whip":
			# El rayo es corto y recto: con el rival a la vista y dentro del cono.
			return _whip_worth(distance) and perception.can_see(target) and absf(_angle_to(
					target.global_position)) < deg_to_rad(
					Balance.get_f("weapons.ion_whip.aim_half_angle_deg") * SECONDARY_AIM_FRAC)
		&"drainer":
			# Proyectil recto y lento: con el rival a la vista y dentro del cono de ayuda.
			return _drainer_worth(distance) and perception.can_see(target) and absf(_angle_to(
					target.global_position)) < deg_to_rad(
					Balance.get_f("weapons.drainer.aim_half_angle_deg") * SECONDARY_AIM_FRAC)
	return false


## El drenador se guarda para un rival a tiro que aún no esté drenado.
func _drainer_worth(distance: float) -> bool:
	return target != null and target.status.drain_left <= 0.0 and (
			distance < Balance.get_f("weapons.drainer.range_m") * DRAINER_RANGE_FRAC)


## El látigo solo compensa a su alcance y contra un rival al que pueda aturdir.
func _whip_worth(distance: float) -> bool:
	return target != null and target.status.stun_immune_left <= 0.0 and (
			distance < Balance.get_f("weapons.ion_whip.range_m") * WHIP_RANGE_FRAC)


func _dumbfire_ready(distance: float) -> bool:
	return distance < MISSILE_DUMBFIRE_M and perception.can_see(target) and (
			absf(_angle_to(target.global_position)) < MISSILE_DUMBFIRE_RAD)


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


## Saltos: por encima de barreras ajenas y, en combate, para disparar desde arriba. En el
## aire mantiene el salto para planear, salvo esquivando, donde conviene caer rápido.
func _air_moves(frame: InputFrame, delta: float) -> void:
	_air_cooldown = maxf(0.0, _air_cooldown - delta)
	if not _runner.is_on_floor():
		frame.glide = state != State.DODGE
		return
	var segment: BarrierSegment = _barrier_ahead()
	if segment != null:
		_avoid_barrier(frame, segment)
		return
	if state != State.COMBAT or _air_cooldown > 0.0 or not has_tactic("air_attack"):
		return
	if not is_instance_valid(target) or not perception.can_see(target):
		return
	var distance: float = _runner.global_position.distance_to(target.global_position)
	var in_band: bool = distance > AIR_ATTACK_MIN_M and distance < AIR_ATTACK_MAX_M
	if not in_band or _flat(_runner.velocity).length() < AIR_MIN_SPEED_MPS:
		return
	_air_cooldown = AIR_ATTACK_COOLDOWN_S
	if rng.randf() < profile("aggression"):
		frame.jump = true
		frame.glide = true


## Barrera cruzada: la salta. Barrera a lo largo del rumbo (persiguiendo a quien la suelta):
## saltar lo haría caer encima, así que se abre hacia su lado.
func _avoid_barrier(frame: InputFrame, segment: BarrierSegment) -> void:
	var line: Vector3 = _flat(segment.global_basis.z).normalized()
	var forward: Vector3 = _flat(-_runner.global_basis.z).normalized()
	if absf(line.dot(forward)) < BARRIER_PARALLEL_DOT:
		frame.jump = true
		frame.glide = true
		return
	var away: Vector3 = _flat(_runner.global_position - segment.global_position)
	var side: Vector3 = line.cross(Vector3.UP)
	side *= signf(side.dot(away)) if absf(side.dot(away)) > 0.01 else 1.0
	frame.steering = _steer_to(_runner.global_position + forward * 6.0 + side * 6.0)


## Barrera de otro Runner delante, a menos de BARRIER_HOP_S de llegar (null si no hay).
func _barrier_ahead() -> BarrierSegment:
	var speed: float = _flat(_runner.velocity).length()
	if speed < AIR_MIN_SPEED_MPS:
		return null
	var origin: Vector3 = _runner.global_position + Vector3.UP * 0.6
	var forward: Vector3 = _flat(-_runner.global_basis.z).normalized()
	var query := PhysicsRayQueryParameters3D.create(origin,
			origin + forward * (speed * BARRIER_HOP_S + 2.0), 32)
	var hit: Dictionary = _runner.get_world_3d().direct_space_state.intersect_ray(query)
	var segment := hit.get("collider") as BarrierSegment
	if segment == null or segment.source == null or segment.source.get_ref() == _runner:
		return null
	return segment


## Táctica "barrier": suelta la barrera BARRIER_HOLD_S si lo persiguen de cerca.
func _use_barrier(frame: InputFrame, delta: float) -> void:
	_barrier_cooldown = maxf(0.0, _barrier_cooldown - delta)
	if _barrier_left > 0.0:
		_barrier_left -= delta
		frame.barrier = true
		return
	# En COMBATIR mira al rival: la barrera queda detrás, donde no estorba a nadie útil.
	if state == State.COMBAT or _barrier_cooldown > 0.0 or not has_tactic("barrier"):
		return
	if _chaser() == null:
		return
	_barrier_left = BARRIER_HOLD_S
	_barrier_cooldown = BARRIER_COOLDOWN_S
	frame.barrier = true


## Rival que lo persigue: por detrás, cerca y acercándose. Solo cuenta si lo percibió (lo vio
## o lo oyó disparar); sin memoria de él no sabe que está ahí.
func _chaser() -> Runner:
	if _flat(_runner.velocity).length() < BARRIER_MIN_SPEED_MPS:
		return null
	var forward: Vector3 = _flat(-_runner.global_basis.z).normalized()
	for rival: Runner in director.rivals_of(_runner):
		if not perception.remembers(rival):
			continue
		var offset: Vector3 = _flat(perception.last_known(rival) - _runner.global_position)
		var behind: bool = forward.dot(offset.normalized()) < -0.5
		var closing: bool = _flat(rival.velocity).dot(-offset.normalized()) > 2.0
		if behind and closing and offset.length() < BARRIER_REAR_M:
			return rival
	return null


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
	if not _path.is_empty() and _path[-1].distance_to(destination) > ARRIVE_M:
		_mouth_goal = _path[-1]
	var waypoint: Vector3 = destination
	while _path_index < _path.size():
		waypoint = _path[_path_index]
		var last: bool = _path_index == _path.size() - 1
		if _flat(waypoint - _runner.global_position).length() > (ARRIVE_M if last else WAYPOINT_M):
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
	if absf(angle) > PIVOT_ANGLE:
		# Media vuelta en el sitio: a medio gas el radio de giro no cabe en un corredor de 8 m.
		frame.throttle = 0.0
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
