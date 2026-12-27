class_name BotSimulation
extends Node
## Banco de medición (`--bots-sim=N`): juega N rondas seguidas solo con bots y resume
## cuántos cumplieron la cuota, cuántos de ellos escaparon y cuántas bajas hubo.
## Meta de PUR-055: escapa ≥ 90 % de los bots que cumplen la cuota.
## Pensado para `godot --headless --fixed-fps 60`: la física avanza sin esperar al reloj.
## Cada ronda lleva además `metrics` (BotSimMetrics): tiempo en el hub sin motivo, bots
## amontonados por zona, choques por bot y minuto, impactos por segundo de láser y cuánto
## tardan en ver a un rival. Solo observa: no cambia lo que hacen los bots.

signal finished(summary: Dictionary)

const SUMMARY_METRICS: Array[String] = ["hub_idle_frac", "clumped_frac", "alone_in_room_frac",
		"sees_rival_frac", "has_target_frac", "search_s_per_life", "laser_hits_per_fire_s",
		"unarmed_frac", "fight_start_armed_frac", "fight_start_slots", "weapon_available_frac",
		"stalled_frac", "weapon_pickups_per_bot", "health_pickups_per_bot",
		"fight_join_s"]

var rounds_total: int = 1
var rounds: Array[Dictionary] = []
var _current: Dictionary = {}
## Bots con cuota en la ronda: si mueren antes del portal, se anota por qué.
var _with_quota: Dictionary = {}
var _sandbox: Node
var _clock: RoundManager
var _metrics: BotSimMetrics
## Por bot (instance_id): vida en curso, segundo de ronda en que empezó y choques en curso.
var _lives: Dictionary = {}
var _touching: Dictionary = {}
var _round_s: float = 0.0
## Puntos de arma del nivel con su área: [Pickup, área]. Se arma una vez (no cambian).
var _weapon_points: Array[Array] = []


func setup(sandbox: Node, total: int) -> void:
	_sandbox = sandbox
	_clock = sandbox.get_node("RoundManager")
	rounds_total = maxi(1, total)
	EventBus.round_state_changed.connect(_on_state)
	EventBus.quota_reached.connect(func(runner: Runner) -> void:
		if runner is Runner and runner.controller is BotBrain:
			_current.quota += 1
			_current.quota_at.append(snappedf(_clock.seconds_left, 1.0))
			_with_quota[runner.get_instance_id()] = true)
	EventBus.runner_escaped.connect(func(runner: Runner, _left: float) -> void:
		if runner.controller is BotBrain:
			_current.escaped += 1)
	EventBus.runner_destroyed.connect(_on_destroyed)
	# De dónde sale el daño (PI por arma) y cuántas secundarias se disparan.
	EventBus.runner_damaged.connect(func(victim: Runner, info: DamageInfo, _left: float) -> void:
		if not _current.is_empty():
			var key: String = String(info.weapon_id)
			_current.damage[key] = snappedf(float(_current.damage.get(key, 0.0)) + info.amount, 1.0)
			if info.weapon_id == &"laser" and _is_bot(info.source):
				_metrics.add_laser_hit()
			# El autodaño de la embestida y las dosis del drenador no son impactos nuevos.
			elif _is_bot(info.source) and info.source != victim and key != "drainer":
				_metrics.add_secondary_hit(key))
	EventBus.runner_drained.connect(func(_victim: Runner, source: Runner) -> void:
		if not _current.is_empty() and _is_bot(source):
			_metrics.add_secondary_hit("drainer"))
	EventBus.secondary_fired.connect(func(runner: Runner, id: StringName) -> void:
		if not _current.is_empty():
			_current.fired[id] = int(_current.fired.get(id, 0)) + 1
			if _is_bot(runner):
				_metrics.add_secondary_fired(String(id)))
	EventBus.pickup_collected.connect(func(runner: Runner, id: StringName) -> void:
		if not _current.is_empty() and _is_bot(runner):
			_metrics.add_pickup(runner.name, String(id)))
	EventBus.antigrav_started.connect(func(zone: Node3D, runner: Runner, _s: float) -> void:
		if not _current.is_empty() and _is_bot(runner):
			_metrics.add_plate(_sandbox.director.plates.is_seeking(runner, zone)))
	EventBus.defense_used.connect(func(_runner: Runner, id: StringName) -> void:
		if not _current.is_empty():
			_current.defenses[id] = int(_current.defenses.get(id, 0)) + 1)
	EventBus.shield_broken.connect(func(_runner: Runner) -> void:
		if not _current.is_empty():
			_current.shields_broken += 1)
	EventBus.shockwave_canceled.connect(func(_runner: Runner) -> void:
		if not _current.is_empty():
			_current.waves_canceled += 1)
	EventBus.runner_eliminated.connect(func(runner: Runner) -> void:
		if not _current.is_empty() and runner.controller is BotBrain:
			_current.eliminated += 1)


func _on_destroyed(victim: Runner, killer: Runner, weapon: StringName) -> void:
	if _current.is_empty():
		return
	_current.deaths += 1
	_metrics.add_finisher(String(weapon))
	if _with_quota.has(victim.get_instance_id()):
		var reason: String = "purge" if _clock.state == RoundManager.State.PURGE else "kill"
		_current.lost_with_quota.append(reason)
	if _is_bot(killer):
		_current.kills += 1
		_current.kills_by_bot[killer.name] = int(_current.kills_by_bot.get(killer.name, 0)) + 1


func _is_bot(runner: Runner) -> bool:
	return is_instance_valid(runner) and runner.controller is BotBrain


## Una muestra por fotograma de física mientras la ronda está en juego (la Purga no cuenta).
func _physics_process(delta: float) -> void:
	if _current.is_empty() or _clock.state != RoundManager.State.PLAYING:
		return
	_round_s += delta
	var director: BotDirector = _sandbox.director
	var samples: Array[Dictionary] = []
	var others: Array[Dictionary] = []
	for runner: Runner in director.progress.participants():
		if runner.health.destroyed or not runner.is_in_group("runners"):
			continue
		if _is_bot(runner):
			samples.append(_sample(runner, director))
			_note_crashes(runner)
		else:
			others.append({"area": director.area_at(runner.global_position), "firing": false})
	_metrics.add_sample(delta, _round_s, samples, others)
	_note_supply(delta, director)


## Armas sin recoger frente a puntos de arma, por área, contando solo las salas abiertas
## (las del hub son de quien aparece: no dicen si hay armas donde se pelea).
func _note_supply(delta: float, director: BotDirector) -> void:
	if _weapon_points.is_empty():
		for pickup: Pickup in get_tree().get_nodes_in_group("pickups"):
			if pickup.kind == &"weapon" and _sandbox.is_ancestor_of(pickup):
				_weapon_points.append([pickup, director.area_at(pickup.global_position)])
	var available: Dictionary = {}
	var total: Dictionary = {}
	for point: Array in _weapon_points:
		var pickup: Pickup = point[0]
		var area: int = point[1]
		if not is_instance_valid(pickup) or area == 0 or not director.is_reachable(
				pickup.global_position):
			continue
		total[area] = int(total.get(area, 0)) + 1
		if pickup.available:
			available[area] = int(available.get(area, 0)) + 1
	_metrics.add_supply(delta, available, total)


func _sample(bot: Runner, director: BotDirector) -> Dictionary:
	var brain: BotBrain = bot.controller
	var id: int = bot.get_instance_id()
	var life: Dictionary = _lives.get(id, {})
	if life.is_empty() or life.id != bot.health.life_id:
		life = {"id": bot.health.life_id, "since": _round_s}
		_lives[id] = life
	var area: int = director.area_at(bot.global_position)
	var zone: String = "hub" if area == 0 else (
			"corridor" if director.is_corridor(bot.global_position) else "room")
	return {"name": String(bot.name), "position": bot.global_position, "zone": zone,
			"area": area, "state": brain.state_name(), "life_s": _round_s - float(life.since),
			"purposeful": brain.state in [BotBrain.State.ESCAPE, BotBrain.State.FLEE_PURGE],
			"sees": not brain.perception.visible_rivals().is_empty(),
			"tracks": is_instance_valid(brain.target),
			"firing": bot.last_input.laser and not bot.health.in_safe_zone,
			"armed": not bot.inventory.slots.is_empty(), "slots": bot.inventory.slots.size(),
			"offense": _offense(bot)}


func _offense(bot: Runner) -> int:
	var count: int = 0
	for id: StringName in bot.inventory.slots:
		count += 0 if DefenseKit.is_defense(id) else 1
	return count


## Choque = contacto lateral nuevo (el suelo y las rampas de frente no cuentan). Rozar un
## muro varios fotogramas seguidos es un solo choque.
func _note_crashes(bot: Runner) -> void:
	var now: Dictionary = {}
	for index: int in range(bot.get_slide_collision_count()):
		var hit: KinematicCollision3D = bot.get_slide_collision(index)
		if absf(hit.get_normal().y) < 0.5:
			now["runner" if hit.get_collider() is Runner else "wall"] = true
	var before: Dictionary = _touching.get(bot.get_instance_id(), {})
	for kind: String in now:
		if not before.has(kind):
			_metrics.add_crash(bot.name, kind)
	_touching[bot.get_instance_id()] = now


func _on_state(state: int) -> void:
	if _clock.state != state:
		return
	if state == RoundManager.State.PLAYING:
		_current = {"round": rounds.size() + 1, "index": _clock.round_index,
				"quota_needed": _clock.quota, "quota": 0, "escaped": 0, "kills": 0,
				"deaths": 0, "eliminated": 0, "defenses": {}, "damage": {}, "fired": {},
				"shields_broken": 0, "waves_canceled": 0, "quota_at": [], "lost_with_quota": [],
				"kills_by_bot": {}, "open_rooms": _sandbox.director.open_rooms(),
				"bots": _sandbox.director.bots.size()}
		_with_quota.clear()
		_metrics = BotSimMetrics.new()
		_lives.clear()
		_touching.clear()
		_round_s = 0.0
	elif state == RoundManager.State.RESULTS and not _current.is_empty():
		_current["metrics"] = _metrics.report()
		rounds.append(_current)
		print("SIM %s" % JSON.stringify(_current))
		_current = {}
		if rounds.size() >= rounds_total:
			var result: Dictionary = summary()
			print("SIM_SUMMARY %s" % JSON.stringify(result))
			finished.emit(result)
		else:
			_sandbox.call_deferred("start_round", rounds.size() % 3 + 1)


func summary() -> Dictionary:
	var quota: int = 0
	var escaped: int = 0
	var kills: int = 0
	var eliminated: int = 0
	for entry: Dictionary in rounds:
		quota += entry.quota
		escaped += entry.escaped
		kills += entry.kills
		eliminated += entry.eliminated
	return {"rounds": rounds.size(), "bots_with_quota": quota, "bots_escaped": escaped,
			"escape_rate": float(escaped) / maxf(1.0, quota), "bot_kills": kills,
			"bots_eliminated": eliminated, "by_round_index": by_round_index(rounds)}


## Promedio de las métricas por número de ronda (1–3): la cuota y las salas abiertas cambian
## con la ronda, así que mezclar las tres esconde dónde falta tiempo o encuentros.
static func by_round_index(entries: Array[Dictionary]) -> Dictionary:
	var groups: Dictionary = {}
	for entry: Dictionary in entries:
		var key: String = str(entry.index)
		if not groups.has(key):
			groups[key] = []
		groups[key].append(entry)
	var result: Dictionary = {}
	for key: String in groups:
		var group: Array = groups[key]
		var row: Dictionary = {"rounds": group.size(), "quota_needed": group[0].quota_needed,
				"open_rooms": group[0].get("open_rooms", []).size(),
				"kills_per_bot": snappedf(_average(group, "kills") / maxf(1.0, group[0].get("bots", 1)), 0.01),
				"bots_with_quota": _average(group, "quota")}
		for metric: String in SUMMARY_METRICS:
			row[metric] = _average(group, metric, true)
		result[key] = row
	return result


static func _average(group: Array, key: String, in_metrics: bool = false) -> float:
	var total: float = 0.0
	for entry: Dictionary in group:
		var source: Dictionary = entry.get("metrics", {}) if in_metrics else entry
		total += float(source.get(key, 0.0))
	return snappedf(total / maxf(1.0, group.size()), 0.001)
