class_name BotPerception
extends RefCounted
## Percepción con información limitada (docs/06 §1): el bot ve rivales en su cono con línea
## de visión, oye disparos cercanos y recuerda la última posición conocida unos segundos.
## No mira compuertas ni mapa: lo que no percibe no existe para él.

## Capas que tapan la vista: mundo (1), Runners (2) y torres (6), igual que láser y misil.
const SIGHT_MASK := 35

var runner: Runner
var _visible: Array[Runner] = []
## instance_id -> {ref: WeakRef, position: Vector3, age: float, life: int}
var _memory: Dictionary = {}
## instance_id de quienes dispararon una secundaria desde el último update.
var _shots: Dictionary = {}


func _init(owner_runner: Runner) -> void:
	runner = owner_runner
	EventBus.secondary_fired.connect(_on_secondary_fired)


func update(delta: float, rivals: Array[Runner]) -> void:
	_visible.clear()
	var step: float = delta if is_finite(delta) and delta > 0.0 else 0.0
	for key: int in _memory.keys():
		_memory[key].age += step
	if not is_instance_valid(runner) or runner.health.destroyed:
		_shots.clear()
		return
	var hearing: float = Balance.get_f("ai.hearing_range_m")
	for rival: Runner in rivals:
		if not _is_candidate(rival):
			continue
		var key: int = rival.get_instance_id()
		var entry: Dictionary = _memory.get(key, {})
		if not entry.is_empty() and entry.life != rival.health.life_id:
			_memory.erase(key)
		if _sees(rival):
			_visible.append(rival)
			_remember(rival)
		elif _fired(rival) and _eye().distance_to(_center(rival)) < hearing:
			_remember(rival)
	_shots.clear()
	_prune()


func can_see(rival: Runner) -> bool:
	return rival in _visible and _is_candidate(rival)


func visible_rivals() -> Array[Runner]:
	var result: Array[Runner] = []
	for rival: Runner in _visible:
		if _is_candidate(rival):
			result.append(rival)
	return result


func remembers(rival: Runner) -> bool:
	if not _is_candidate(rival):
		return false
	var entry: Dictionary = _memory.get(rival.get_instance_id(), {})
	return not entry.is_empty() and entry.life == rival.health.life_id and (
			entry.age <= Balance.get_f("ai.memory_s"))


## Segundos desde la última vez que lo vio u oyó (INF si no lo recuerda).
func memory_age(rival: Runner) -> float:
	if not remembers(rival):
		return INF
	return _memory[rival.get_instance_id()].age


func last_known(rival: Runner) -> Vector3:
	if not remembers(rival):
		return Vector3.INF
	return _memory[rival.get_instance_id()].position


## Visible más cercano; si no hay, el recordado más reciente; null si nada.
func best_target() -> Runner:
	var best: Runner
	var best_distance: float = INF
	for rival: Runner in visible_rivals():
		var distance: float = runner.global_position.distance_squared_to(rival.global_position)
		if distance < best_distance:
			best = rival
			best_distance = distance
	if best != null:
		return best
	var best_age: float = INF
	for key: int in _memory:
		var rival: Runner = _memory[key].ref.get_ref() as Runner
		if remembers(rival) and _memory[key].age < best_age:
			best = rival
			best_age = _memory[key].age
	return best


## Misil guiado que persigue a este Runner (el más cercano si hay varios), o null.
func incoming_missile() -> Node3D:
	if not is_instance_valid(runner) or not runner.is_inside_tree():
		return null
	var best: MissileProjectile
	var best_distance: float = INF
	for node: Node in runner.get_tree().get_nodes_in_group("weapon_projectiles"):
		var missile := node as MissileProjectile
		if missile == null or missile.homing_target() != runner:
			continue
		var distance: float = missile.global_position.distance_squared_to(runner.global_position)
		if distance < best_distance:
			best = missile
			best_distance = distance
	return best


func forget_all() -> void:
	_visible.clear()
	_memory.clear()
	_shots.clear()


func _is_candidate(rival: Runner) -> bool:
	# Fuera del grupo «runners» = escapó por el portal (o no está en juego).
	return is_instance_valid(rival) and rival != runner and not rival.is_queued_for_deletion() and (
			rival.is_inside_tree() and rival.is_in_group("runners")
			and not rival.health.destroyed and not rival.health.cloaked)


func _sees(rival: Runner) -> bool:
	var origin: Vector3 = _eye()
	var offset: Vector3 = _center(rival) - origin
	if offset.length() > Balance.get_f("ai.vision_range_m"):
		return false
	var limit: float = deg_to_rad(Balance.get_f("ai.vision_half_angle_deg"))
	if (-runner.global_basis.z).angle_to(offset) > limit:
		return false
	var query := PhysicsRayQueryParameters3D.create(
			origin, _center(rival), SIGHT_MASK, [runner.get_rid()])
	var hit: Dictionary = runner.get_world_3d().direct_space_state.intersect_ray(query)
	return hit.get("collider") == rival


## Disparo audible: láser apretado fuera de la zona franca o secundaria lanzada.
func _fired(rival: Runner) -> bool:
	if _shots.has(rival.get_instance_id()):
		return true
	return rival.last_input != null and rival.last_input.laser and not rival.health.in_safe_zone


func _remember(rival: Runner) -> void:
	_memory[rival.get_instance_id()] = {
		"ref": weakref(rival), "position": rival.global_position, "age": 0.0,
		"life": rival.health.life_id,
	}


func _prune() -> void:
	var limit: float = Balance.get_f("ai.memory_s")
	for key: int in _memory.keys():
		var rival: Runner = _memory[key].ref.get_ref() as Runner
		if _memory[key].age > limit or not _is_candidate(rival) or (
				rival.health.life_id != _memory[key].life):
			_memory.erase(key)


func _eye() -> Vector3:
	return (runner.get_node("LaserWeapon") as Node3D).global_position


func _center(rival: Runner) -> Vector3:
	return (rival.get_node("CollisionShape3D") as CollisionShape3D).global_position


func _on_secondary_fired(shooter: Runner, _weapon_id: StringName) -> void:
	if is_instance_valid(shooter):
		_shots[shooter.get_instance_id()] = true
