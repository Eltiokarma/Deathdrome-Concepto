class_name BotSimulation
extends Node
## Banco de medición (`--bots-sim=N`): juega N rondas seguidas solo con bots y resume
## cuántos cumplieron la cuota, cuántos de ellos escaparon y cuántas bajas hubo.
## Meta de PUR-055: escapa ≥ 90 % de los bots que cumplen la cuota.
## Pensado para `godot --headless --fixed-fps 60`: la física avanza sin esperar al reloj.

signal finished(summary: Dictionary)

var rounds_total: int = 1
var rounds: Array[Dictionary] = []
var _current: Dictionary = {}
## Bots con cuota en la ronda: si mueren antes del portal, se anota por qué.
var _with_quota: Dictionary = {}
var _sandbox: Node
var _clock: RoundManager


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
	EventBus.runner_damaged.connect(func(_victim: Runner, info: DamageInfo, _left: float) -> void:
		if not _current.is_empty():
			var key: String = String(info.weapon_id)
			_current.damage[key] = snappedf(float(_current.damage.get(key, 0.0)) + info.amount, 1.0))
	EventBus.secondary_fired.connect(func(_runner: Runner, id: StringName) -> void:
		if not _current.is_empty():
			_current.fired[id] = int(_current.fired.get(id, 0)) + 1)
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


func _on_destroyed(victim: Runner, killer: Runner, _weapon: StringName) -> void:
	if _current.is_empty():
		return
	_current.deaths += 1
	if _with_quota.has(victim.get_instance_id()):
		var reason: String = "purge" if _clock.state == RoundManager.State.PURGE else "kill"
		_current.lost_with_quota.append(reason)
	if killer != null and killer.controller is BotBrain:
		_current.kills += 1


func _on_state(state: int) -> void:
	if _clock.state != state:
		return
	if state == RoundManager.State.PLAYING:
		_current = {"round": rounds.size() + 1, "index": _clock.round_index,
				"quota_needed": _clock.quota, "quota": 0, "escaped": 0, "kills": 0,
				"deaths": 0, "eliminated": 0, "defenses": {}, "damage": {}, "fired": {},
				"shields_broken": 0, "waves_canceled": 0, "quota_at": [], "lost_with_quota": []}
		_with_quota.clear()
	elif state == RoundManager.State.RESULTS and not _current.is_empty():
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
			"bots_eliminated": eliminated}
