extends GutTest
## PUR-051/052/055: bots en el Penal Altiplano. Física real a 60 Hz fijos (--fixed-fps).

const SANDBOX := preload("res://levels/domain_01/penal_altiplano_sandbox.tscn")

var sandbox: Node3D
var clock: RoundManager
var progress: RoundProgress
var runner: Runner


func before_each() -> void:
	sandbox = add_child_autofree(SANDBOX.instantiate())
	clock = sandbox.get_node("RoundManager")
	progress = sandbox.get_node("RoundManager/RoundProgress")
	runner = sandbox.get_node("Runner")
	await wait_physics_frames(2)


func test_bots_use_brain_controller_and_mixed_domain_difficulty() -> void:
	var bots: Array[Runner] = sandbox.add_bots(7)
	assert_eq(bots.size(), 7)
	var difficulties: Dictionary = {}
	var ids: Dictionary = {runner.runner_id: true}
	for bot: Runner in bots:
		assert_true(bot.controller is BotBrain)
		assert_true(progress.is_participant(bot))
		difficulties[(bot.controller as BotBrain).difficulty] = true
		ids[bot.runner_id] = true
	assert_eq(difficulties.keys().size(), 2, "Dominio 1 mezcla dificultades 1 y 2")
	assert_eq(ids.size(), 8, "Ocho Runners distintos en la arena")
	assert_eq(sandbox.add_bots(7).size(), 7, "No se pasa de siete bots")


func test_one_shot_orders_are_not_repeated_between_thoughts() -> void:
	var bot: Runner = sandbox.add_bots(1)[0]
	var brain: BotBrain = bot.controller
	_start_playing()
	brain.sample()
	brain._held.jump = true
	brain._held.secondary = true
	brain._held.cycle_secondary = 1
	brain._held.throttle = 0.7
	brain._think_left = 1.0
	var repeat: InputFrame = brain.sample()
	assert_false(repeat.jump)
	assert_false(repeat.secondary)
	assert_eq(repeat.cycle_secondary, 0)
	assert_almost_eq(repeat.throttle, 0.7, 0.001, "Volante y acelerador sí se mantienen")


func test_bots_leave_hub_into_open_rooms_only() -> void:
	var bots: Array[Runner] = sandbox.add_bots(7)
	_start_playing()
	await wait_physics_frames(60 * 25)
	var director: BotDirector = sandbox.director
	var outside: int = 0
	for bot: Runner in bots:
		var area: int = director.area_at(bot.global_position)
		if area > 0:
			outside += 1
			assert_true(sandbox.greybox.is_gate_open(area), "%s en sala cerrada" % bot.name)
	assert_gte(outside, 6, "Casi todos dejan el hub en 25 s")
	# Ronda 1 abre dos salas: con siete bots el reparto más parejo es 4 + 3.
	var per_room: Dictionary = {}
	for bot: Runner in bots:
		var room: int = director.room_of(bot)
		per_room[room] = per_room.get(room, 0) + 1
	var fair: int = maxi(Balance.get_i("ai.states.max_bots_per_room"),
			ceili(bots.size() / float(director.open_rooms().size())))
	for room: int in per_room:
		assert_lte(per_room[room], fair)


func test_bot_with_quota_drives_to_portal_and_escapes() -> void:
	var bot: Runner = sandbox.add_bots(1)[0]
	_start_playing()
	var victim: Runner = sandbox.spawn_targets([Vector2(30, 30)])[0]
	var point: Vector2 = sandbox.greybox.room_point(0, 30)
	bot.reset_at(Vector3(point.x, 0.1, point.y), 0.0)
	# La zona franca se recalcula en física: sin esto el bot aún figura protegido y no daña.
	await wait_physics_frames(2)
	for _kill_index: int in range(clock.quota):
		_kill(victim, bot)
		victim.reset_at(Vector3(30, 0.1, -80))
	assert_true(progress.has_quota(bot))
	watch_signals(EventBus)
	for _second: int in range(40):
		await wait_physics_frames(60)
		if not bot.is_in_group("runners"):
			break
	assert_eq((bot.controller as BotBrain).state, BotBrain.State.ESCAPE)
	assert_false(bot.is_in_group("runners"), "Entra al portal antes de 40 s")


func test_purge_makes_bots_flee_toward_hub() -> void:
	var bots: Array[Runner] = sandbox.add_bots(3)
	_start_playing()
	await wait_physics_frames(60 * 12)
	clock.tick(clock.seconds_left + 0.01)
	assert_eq(clock.state, RoundManager.State.PURGE)
	await wait_physics_frames(2)
	for bot: Runner in bots:
		if not bot.health.destroyed:
			assert_eq((bot.controller as BotBrain).state, BotBrain.State.FLEE_PURGE)


func test_at_most_two_bots_target_the_player() -> void:
	var bots: Array[Runner] = sandbox.add_bots(3)
	var director: BotDirector = sandbox.director
	director.set_target(bots[0], runner)
	director.set_target(bots[1], runner)
	assert_false(director.may_target(bots[2], runner))
	assert_true(director.may_target(bots[0], runner), "Quien ya lo tiene lo conserva")
	assert_true(director.may_target(bots[2], bots[0]))


func test_bot_fights_a_visible_rival_with_the_laser() -> void:
	var bot: Runner = sandbox.add_bots(1)[0]
	var brain: BotBrain = bot.controller
	_start_playing()
	var rival: Runner = sandbox.spawn_targets([Vector2(0, 50)])[0]
	var point: Vector2 = sandbox.greybox.room_point(0, 25)
	# En la sala 1, d crece hacia −Z: yaw 0 mira hacia el fondo, donde está el blanco.
	bot.reset_at(Vector3(point.x, 0.1, point.y), 0.0)
	var start: float = rival.health.current
	await wait_physics_frames(60 * 4)
	assert_true(brain.transitions.any(func(entry: Dictionary) -> bool:
		return entry.to == "COMBATIR" and entry.target == rival.name), "Entra en combate")
	assert_lt(rival.health.current, start, "Le hace daño con el láser")


func _start_playing() -> void:
	sandbox.start_round(1)
	clock.tick(Balance.get_f("round.intro_s") + Balance.get_f("round.countdown_s"))


func _kill(victim: Runner, killer: Runner) -> void:
	var hit := DamageInfo.new()
	hit.type = Enums.DamageType.BARRIER
	hit.source = killer
	hit.weapon_id = &"barrier"
	victim.health.apply(hit)
