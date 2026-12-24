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
	# Cuenta a quien llegó a una sala aunque después muera y reaparezca en el hub.
	var reached: Dictionary = {}
	var on_area := func(who: Runner, area: int) -> void:
		if area > 0 and who in bots:
			reached[who] = true
			assert_true(sandbox.greybox.is_gate_open(area), "%s en sala cerrada" % who.name)
	EventBus.area_changed.connect(on_area)
	_start_playing()
	await wait_physics_frames(5)
	# Reparto inicial (nadie ha salido aún): ronda 1 abre dos salas y siete bots van 4 + 3.
	# Después cada bot va a donde hay pelea o más rivales, y una sala puede pasar del tope.
	var director: BotDirector = sandbox.director
	var per_room: Dictionary = {}
	for bot: Runner in bots:
		var room: int = director.room_of(bot)
		per_room[room] = per_room.get(room, 0) + 1
	var fair: int = maxi(Balance.get_i("ai.states.max_bots_per_room"),
			ceili(bots.size() / float(director.open_rooms().size())))
	for room: int in per_room:
		assert_true(sandbox.greybox.is_gate_open(room), "Sala %d cerrada" % room)
		assert_lte(per_room[room], fair)
	await wait_physics_frames(60 * 25)
	EventBus.area_changed.disconnect(on_area)
	assert_gte(reached.size(), 6, "Casi todos dejan el hub en 25 s")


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


func test_bot_drops_barrier_when_chased_from_behind() -> void:
	var bot: Runner = sandbox.add_bots(1)[0]
	var brain: BotBrain = bot.controller
	_start_playing()
	var chaser: Runner = sandbox.spawn_targets([Vector2(0, 50)])[0]
	await wait_physics_frames(2)
	var point: Vector2 = sandbox.greybox.room_point(0, 60)
	bot.reset_at(Vector3(point.x, 0.1, point.y), 0.0)
	await wait_physics_frames(2)
	# Va hacia −Z a 20 m/s; el perseguidor, 10 m detrás, se acerca disparando (lo oye).
	bot.velocity = -bot.global_basis.z * 20.0
	chaser.velocity = bot.velocity * 1.3
	chaser.last_input.laser = true
	var frame: InputFrame = brain.think(1.0 / 30.0)
	assert_ne(brain.state, BotBrain.State.COMBAT)
	assert_true(frame.barrier, "Suelta la barrera al perseguidor")
	assert_true(brain.think(1.0 / 30.0).barrier, "La mantiene un momento")


func test_bot_jumps_and_glides_to_fight_from_the_air() -> void:
	var bot: Runner = sandbox.add_bots(1)[0]
	var brain: BotBrain = bot.controller
	_start_playing()
	var rival: Runner = sandbox.spawn_targets([Vector2(0, 55)])[0]
	var point: Vector2 = sandbox.greybox.room_point(0, 30)
	# Sin física propia el bot no salta por su cuenta: cada pensamiento se prueba a mano.
	bot.set_physics_process(false)
	bot.reset_at(Vector3(point.x, 0.1, point.y), 0.0)
	await wait_physics_frames(2)
	# Armado hasta arriba: desarmado iría antes por un arma cercana (ver _rival_margin_m).
	for slot: int in range(Balance.get_i("inventory.secondary_slots")):
		bot.inventory.add(&"decoy")
	bot.velocity = Vector3.DOWN * 30.0
	bot.move_and_slide()
	assert_true(bot.is_on_floor())
	var jumped: bool = false
	for attempt: int in range(30):
		brain._air_cooldown = 0.0
		brain._reaction_left = 0.0
		bot.velocity = -bot.global_basis.z * 10.0
		var frame: InputFrame = brain.think(1.0 / 30.0)
		if frame.jump:
			assert_true(frame.glide)
			assert_eq(brain.state, BotBrain.State.COMBAT)
			jumped = true
			break
	assert_true(jumped, "Con un rival a media distancia salta para atacar desde arriba")
	bot.reset_at(bot.global_position + Vector3.UP * 6.0, 0.0)
	bot.velocity = Vector3.DOWN * 30.0
	bot.move_and_slide()
	assert_true(brain.think(1.0 / 30.0).glide, "En el aire mantiene el planeo")
	assert_true(is_instance_valid(rival))


func test_bot_switches_to_shockwave_when_rival_is_close() -> void:
	var bot: Runner = sandbox.add_bots(1)[0]
	var brain: BotBrain = bot.controller
	bot.inventory.add(&"missile")
	bot.inventory.add(&"shockwave")
	var frame := InputFrame.new()
	brain.arsenal.use(frame, brain.target, BotArsenal.SHOCKWAVE_USE_M - 2.0)
	assert_eq(frame.cycle_secondary, 1, "Cambia del misil a la onda")
	bot.inventory.cycle(1)
	frame = InputFrame.new()
	brain.arsenal.use(frame, brain.target, BotArsenal.SHOCKWAVE_USE_M - 2.0)
	assert_true(frame.secondary, "Y la dispara")




func test_bot_fires_missile_straight_at_short_range_without_lock() -> void:
	var bot: Runner = sandbox.add_bots(1)[0]
	var brain: BotBrain = bot.controller
	_start_playing()
	bot.set_physics_process(false)
	var rival: Runner = sandbox.spawn_targets([Vector2(0, 40)])[0]
	var point: Vector2 = sandbox.greybox.room_point(0, 25)
	bot.reset_at(Vector3(point.x, 0.1, point.y), 0.0)
	await wait_physics_frames(2)
	brain.perception.update(0.1, brain.director.rivals_of(bot))
	brain.target = rival
	bot.inventory.add(&"missile")
	assert_null(bot.missile_lock.locked_target(), "Sin fijación")
	var frame := InputFrame.new()
	brain.arsenal.use(frame, brain.target, 15.0)
	assert_true(frame.secondary, "De frente y cerca, lo lanza recto")
	frame = InputFrame.new()
	brain.arsenal.use(frame, brain.target, BotArsenal.MISSILE_DUMBFIRE_M + 10.0)
	assert_false(frame.secondary, "Lejos espera la fijación")


func test_armed_bot_still_tops_up_with_a_nearby_weapon() -> void:
	var bot: Runner = sandbox.add_bots(1)[0]
	var brain: BotBrain = bot.controller
	_start_playing()
	bot.set_physics_process(false)
	var pickup: Pickup = get_tree().get_nodes_in_group(&"pickups").filter(
			func(node: Pickup) -> bool: return node.kind == &"weapon" and (
				sandbox.greybox.area_at(node.global_position) == 1))[0]
	var near: float = Balance.get_f("ai.pickups.topup_route_m") * 0.5
	bot.reset_at(pickup.global_position + Vector3(near, 0.1, 0), 0.0)
	await wait_physics_frames(2)
	bot.inventory.add(&"missile")
	assert_eq(brain._detour_state(), BotBrain.State.SEEK_WEAPONS, "Con un slot libre, recarga")
	bot.inventory.add(&"missile")
	bot.inventory.add(&"missile")
	assert_eq(brain._detour_state(), -1, "Lleno, no se desvía")

func test_bot_uses_decoy_against_incoming_missile_and_kit_when_hurt() -> void:
	var bots: Array[Runner] = sandbox.add_bots(2)
	var bot: Runner = bots[0]
	var brain: BotBrain = bot.controller
	bot.inventory.add(&"missile")
	bot.inventory.add(&"decoy")
	bot.inventory.add(&"repair_kit")
	var frame := InputFrame.new()
	brain._use_defense(frame)
	assert_false(frame.secondary, "Sano y sin amenaza, no gasta defensas")
	assert_eq(frame.cycle_secondary, 0)
	bot.health.current = bot.health.maximum * 0.4
	brain._use_defense(frame)
	assert_eq(frame.cycle_secondary, 1, "Busca el kit")
	bot.inventory.selected = 2
	frame = InputFrame.new()
	brain._use_defense(frame)
	assert_true(frame.secondary, "Y lo usa")
	bots[1].missile_lock.target = bot
	bots[1].missile_lock.progress = 1.0
	bot.inventory.selected = 1
	frame = InputFrame.new()
	brain._use_defense(frame)
	assert_true(frame.secondary, "Con una fijación encima, primero el señuelo")

func test_bot_turns_around_in_place_without_throttle() -> void:
	var bot: Runner = sandbox.add_bots(1)[0]
	var brain: BotBrain = bot.controller
	bot.set_physics_process(false)
	var point: Vector2 = sandbox.greybox.room_point(0, 30)
	bot.reset_at(Vector3(point.x, 0.1, point.y), 0.0)
	await wait_physics_frames(2)
	# Destino justo detrás: media vuelta quieto, sin empujar contra nada.
	var behind: Vector3 = bot.global_position + bot.global_basis.z * 20.0
	var frame := InputFrame.new()
	brain._drive(frame, behind)
	assert_eq(frame.throttle, 0.0)
	assert_ne(frame.steering, 0.0)


func test_bot_in_hub_does_not_fight_from_the_safe_zone() -> void:
	var bot: Runner = sandbox.add_bots(1)[0]
	var brain: BotBrain = bot.controller
	_start_playing()
	bot.set_physics_process(false)
	# Rival en el corredor 1, a la vista desde el borde del hub (que mira hacia −Z).
	var rival: Runner = sandbox.spawn_targets([Vector2(0, 10)])[0]
	await wait_physics_frames(2)
	bot.reset_at(Vector3(0, 0.1, -45), 0.0)
	rival.global_position = Vector3(0, 0.1, -90)
	await wait_physics_frames(2)
	assert_eq(sandbox.director.area_at(bot.global_position), 0)
	for i: int in range(10):
		brain.think(1.0 / 30.0)
	assert_eq(brain.state, BotBrain.State.LEAVE_HUB, "Desde la zona franca no combate")
	assert_null(brain.target)


func test_duel_side_comes_from_bot_order_and_opens_the_close_fight() -> void:
	var bots: Array[Runner] = sandbox.add_bots(4)
	var sides: Array[float] = []
	for bot: Runner in bots:
		sides.append((bot.controller as BotBrain).duel_side)
	# Por orden de bot, no por el identificador de instancia: así una simulación con la misma
	# semilla se repite aunque el motor cree más objetos antes.
	assert_eq(sides, [1.0, -1.0, 1.0, -1.0] as Array[float])
	var bot: Runner = bots[0]
	var brain: BotBrain = bot.controller
	_start_playing()
	bot.set_physics_process(false)
	var rival: Runner = sandbox.spawn_targets([Vector2(0, 31)])[0]
	var point: Vector2 = sandbox.greybox.room_point(0, 25)
	bot.reset_at(Vector3(point.x, 0.1, point.y), 0.0)
	await wait_physics_frames(2)
	brain.perception.update(0.1, brain.director.rivals_of(bot))
	brain.target = rival
	assert_lt(bot.global_position.distance_to(rival.global_position), BotBrain.CLOSE_M)
	# Pegado a un rival que no es un bot (aquí un blanco; en partida, el jugador) se abre de
	# costado hacia su propio lado: cada lado gira el volante al contrario.
	var steering: Array[float] = []
	for side: float in [1.0, -1.0]:
		brain.duel_side = side
		var frame := InputFrame.new()
		brain._combat(frame)
		steering.append(frame.steering)
	assert_gt(absf(steering[0]), 0.5)
	assert_almost_eq(steering[0], -steering[1], 0.001)


func test_two_bots_glued_face_to_face_open_the_fight_instead_of_leaving_together() -> void:
	var bots: Array[Runner] = await _face_to_face(25.0, 30.0)
	var brains: Array[BotBrain] = [bots[0].controller, bots[1].controller]
	assert_lt(_gap(bots), BotBrain.CLOSE_M)
	var first_steering: Array[float] = []
	var widest_m: float = 0.0
	for step: int in range(90):
		for index: int in range(2):
			# Solo la maniobra de pelea: el cerebro no piensa y repite el fotograma que le
			# deja la prueba, con el otro bot como blanco.
			brains[index]._think_left = INF
			brains[index].target = bots[1 - index]
			brains[index].perception.update(1.0 / 60.0, brains[index].director.rivals_of(
					bots[index]))
			var frame := InputFrame.new()
			brains[index]._combat(frame)
			brains[index]._held = frame
			if step == 0:
				first_steering.append(frame.steering)
		await wait_physics_frames(1)
		widest_m = maxf(widest_m, _gap(bots))
	# Cara a cara giran los dos hacia su mismo lado, que en el mundo son lados opuestos.
	assert_gt(absf(first_steering[0]), 0.5)
	assert_almost_eq(first_steering[0], first_steering[1], 0.001)
	assert_gt(widest_m, BotBrain.CLOSE_M, "En segundo y medio la pelea se abre")


func test_two_bots_flanking_each_other_pass_on_opposite_sides() -> void:
	var bots: Array[Runner] = await _face_to_face(4.0, 34.0)
	assert_gt(_gap(bots), BotBrain.COMBAT_STANDOFF_M)
	var line: Vector3 = (bots[1].global_position - bots[0].global_position).normalized()
	var across: Vector3 = line.cross(Vector3.UP)
	var lateral: Array[float] = []
	for index: int in range(2):
		var brain: BotBrain = bots[index].controller
		# Sin haberse visto todavía y con el rival de frente: es el caso en que flanquea.
		brain.difficulty = 2
		brain.target = bots[1 - index]
		assert_true(brain.has_tactic("flank"))
		brain._combat(InputFrame.new())
		lateral.append((brain._path_goal - bots[index].global_position).dot(across))
	assert_gt(absf(lateral[0]), 5.0, "El destino se abre de la línea que une a los dos")
	# Con el mismo signo se desviarían hacia el mismo lado del mundo: rumbo de choque.
	assert_almost_eq(lateral[0], -lateral[1], 0.5)


## Los dos primeros bots, que tienen lados propios opuestos (la pareja que no se abría),
## frente a frente en la sala 1, a `near_d` y `far_d` metros de su entrada.
func _face_to_face(near_d: float, far_d: float) -> Array[Runner]:
	var bots: Array[Runner] = sandbox.add_bots(2)
	assert_eq((bots[0].controller as BotBrain).duel_side,
			-(bots[1].controller as BotBrain).duel_side)
	_start_playing()
	var spots: Array[Vector2] = [sandbox.greybox.room_point(0, near_d),
			sandbox.greybox.room_point(0, far_d)]
	for index: int in range(2):
		var toward: Vector2 = spots[1 - index] - spots[index]
		bots[index].reset_at(Vector3(spots[index].x, 0.1, spots[index].y),
				atan2(-toward.x, -toward.y))
	await wait_physics_frames(2)
	var line: Vector3 = (bots[1].global_position - bots[0].global_position).normalized()
	assert_gt((-bots[0].global_basis.z).dot(line), 0.9, "El primero mira al segundo")
	assert_lt((-bots[1].global_basis.z).dot(line), -0.9, "El segundo mira al primero")
	return bots


func _gap(pair: Array[Runner]) -> float:
	return pair[0].global_position.distance_to(pair[1].global_position)


func _start_playing() -> void:
	sandbox.start_round(1)
	clock.tick(Balance.get_f("round.intro_s") + Balance.get_f("round.countdown_s"))


func _kill(victim: Runner, killer: Runner) -> void:
	var hit := DamageInfo.new()
	hit.type = Enums.DamageType.BARRIER
	hit.source = killer
	hit.weapon_id = &"barrier"
	# La barrera ya no es letal: el golpe trae toda la vida que le queda.
	hit.amount = victim.health.current
	victim.health.apply(hit)
