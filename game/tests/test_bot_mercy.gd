extends GutTest
## PUR-054: reglas anti-frustración de docs/06 §4. La regla de «como máximo dos bots contra
## el jugador» ya está en test_bot_brain.gd; aquí van la ayuda tras muertes sin baja, «no
## dispara a quien no percibe» y «quien escapa deja de ser rival».

const SANDBOX := preload("res://levels/domain_01/penal_altiplano_sandbox.tscn")
const PROFILE_KEYS: Array[String] = ["reaction_s", "aim_error_deg", "dodge_chance", "aggression"]

var sandbox: Node3D
var clock: RoundManager
var runner: Runner
var director: BotDirector
var bots: Array[Runner]
var threshold: int
var lowest: int


func before_each() -> void:
	sandbox = add_child_autofree(SANDBOX.instantiate())
	clock = sandbox.get_node("RoundManager")
	runner = sandbox.get_node("Runner")
	await wait_physics_frames(2)
	bots = sandbox.add_bots(2)
	director = sandbox.director
	threshold = Balance.get_i("ai.mercy_assist_deaths_without_kill")
	lowest = Balance.get_i("ai.min_difficulty")


func test_assist_starts_at_the_third_death_without_a_kill() -> void:
	var brain: BotBrain = bots[0].controller
	brain.difficulty = lowest + 1
	_player_dies(threshold - 1)
	assert_false(director.mercy_assist_active(), "Con una muerte menos aún no ayuda")
	assert_eq(director.effective_difficulty(brain.difficulty), brain.difficulty)
	_player_dies(1)
	assert_true(director.mercy_assist_active())
	assert_eq(director.effective_difficulty(brain.difficulty), lowest, "Baja un nivel")
	for key: String in PROFILE_KEYS:
		assert_eq(brain.profile(key), Balance.get_f("ai.difficulty.%d.%s" % [lowest, key]), key)
	assert_false(brain.has_tactic("flank"), "Pierde la táctica del nivel de arriba")
	assert_eq(brain.difficulty, lowest + 1, "La dificultad base no se toca")


func test_assist_ends_with_the_next_player_kill() -> void:
	var brain: BotBrain = bots[0].controller
	brain.difficulty = lowest + 1
	_player_dies(threshold)
	assert_true(director.mercy_assist_active())
	_start_playing()
	var victim: Runner = sandbox.spawn_targets([Vector2(30, 30)])[0]
	var point: Vector2 = sandbox.greybox.room_point(0, 30)
	# Desde la zona franca nadie daña: el jugador sale a la sala antes de la baja.
	runner.reset_at(Vector3(point.x, 0.1, point.y), 0.0)
	await wait_physics_frames(2)
	_kill(victim, runner)
	assert_false(director.mercy_assist_active(), "Una baja del jugador devuelve la base")
	assert_eq(director.effective_difficulty(brain.difficulty), brain.difficulty)
	assert_eq(brain.profile_path(), "ai.difficulty.%d" % brain.difficulty)
	_player_dies(threshold - 1)
	assert_false(director.mercy_assist_active(), "La cuenta vuelve a empezar de cero")


func test_bot_kills_and_bot_deaths_do_not_move_the_counter() -> void:
	_player_dies(threshold - 1)
	EventBus.runner_destroyed.emit(bots[0], bots[1], &"laser")
	assert_false(director.mercy_assist_active(), "La muerte de un bot no cuenta")
	_player_dies(1)
	EventBus.runner_destroyed.emit(bots[0], bots[1], &"laser")
	assert_true(director.mercy_assist_active(), "La baja de un bot no la apaga")


func test_assist_does_nothing_without_a_human_player() -> void:
	runner.controller = null
	_player_dies(threshold + 2)
	assert_false(director.mercy_assist_active(), "Jugador aparcado: partida solo de bots")
	assert_eq(director.effective_difficulty(lowest + 1), lowest + 1)
	# Tampoco cuando el «jugador» lo conduce un cerebro de bot.
	runner.controller = bots[0].controller
	_player_dies(threshold)
	assert_false(director.mercy_assist_active())


func test_assist_respects_the_switch() -> void:
	assert_eq(director.mercy_assist_enabled,
			UserSettings.flag(UserSettingsStore.MERCY_ASSIST))
	director.mercy_assist_enabled = false
	_player_dies(threshold)
	assert_false(director.mercy_assist_active())
	assert_eq(director.effective_difficulty(lowest + 1), lowest + 1)
	var brain: BotBrain = bots[0].controller
	brain.difficulty = lowest
	assert_eq(brain.profile_path(), "ai.difficulty.%d" % lowest)
	director.mercy_assist_enabled = true
	assert_true(director.mercy_assist_active(), "Al encenderla vale la cuenta acumulada")


func test_assist_never_goes_below_the_lowest_level() -> void:
	var brain: BotBrain = bots[0].controller
	brain.difficulty = lowest
	_player_dies(threshold + 3)
	assert_eq(director.effective_difficulty(lowest), lowest, "No baja de la dificultad mínima")
	# El bot que ya estaba abajo usa el perfil de asistencia, que no es más duro que el 1.
	assert_eq(brain.profile_path(), "ai.mercy_assist_profile")
	var base: String = "ai.difficulty.%d." % lowest
	assert_eq(brain.profile("reaction_s"), Balance.get_f("ai.mercy_assist_profile.reaction_s"))
	assert_gt(brain.profile("reaction_s"), Balance.get_f(base + "reaction_s"))
	assert_gt(brain.profile("aim_error_deg"), Balance.get_f(base + "aim_error_deg"))
	assert_lt(brain.profile("dodge_chance"), Balance.get_f(base + "dodge_chance"))
	assert_lte(brain.profile("aggression"), Balance.get_f(base + "aggression"))
	for tactic: String in Balance.get_a("ai.mercy_assist_profile.tactics"):
		assert_has(Balance.get_a(base + "tactics"), tactic, "Sin tácticas nuevas")


func test_counter_survives_a_round_change() -> void:
	_player_dies(threshold)
	sandbox.start_round(2)
	clock.tick(Balance.get_f("round.intro_s") + Balance.get_f("round.countdown_s"))
	assert_true(director.mercy_assist_active(), "La ayuda sigue en la ronda siguiente")


func test_every_difficulty_profile_comes_from_balance() -> void:
	var brain: BotBrain = bots[0].controller
	var seen: Dictionary = {}
	for domain: int in range(1, 9):
		for level: Variant in Balance.get_a("ai.difficulty_by_domain.%d" % domain):
			seen[int(level)] = true
	assert_eq(seen.size(), 5, "Los Dominios usan los cinco perfiles")
	for level: int in seen:
		brain.difficulty = level
		var path: String = "ai.difficulty.%d" % level
		assert_eq(brain.profile_path(), path)
		for key: String in PROFILE_KEYS:
			assert_eq(brain.profile(key), Balance.get_f("%s.%s" % [path, key]), path + key)
		for tactic: String in Balance.get_a(path + ".tactics"):
			assert_true(brain.has_tactic(tactic))


func test_bot_does_not_shoot_a_rival_it_does_not_perceive() -> void:
	var bot: Runner = bots[0]
	var brain: BotBrain = bot.controller
	_start_playing()
	bot.set_physics_process(false)
	bots[1].set_physics_process(false)
	var rival: Runner = sandbox.spawn_targets([Vector2(0, 45)])[0]
	var point: Vector2 = sandbox.greybox.room_point(0, 30)
	# Yaw PI: de espaldas al rival, que queda a 15 m, callado y fuera del cono de visión.
	bot.reset_at(Vector3(point.x, 0.1, point.y), PI)
	await wait_physics_frames(2)
	var fired: bool = false
	for i: int in range(60):
		var frame: InputFrame = brain.think(1.0 / 30.0)
		fired = fired or frame.laser or frame.secondary
	assert_false(brain.perception.remembers(rival))
	assert_null(brain.target, "Sin percibirlo no lo elige como objetivo")
	assert_false(fired, "Ni le dispara")
	# Control: de frente lo ve, reacciona y dispara.
	bot.reset_at(Vector3(point.x, 0.1, point.y), 0.0)
	await wait_physics_frames(2)
	for i: int in range(60):
		fired = fired or brain.think(1.0 / 30.0).laser
	assert_eq(brain.target, rival)
	assert_true(fired, "Cuando lo percibe sí dispara")


func test_escaped_bot_stops_counting_as_a_rival() -> void:
	_start_playing()
	var point: Vector2 = sandbox.greybox.room_point(0, 30)
	for bot: Runner in bots:
		bot.set_physics_process(false)
		bot.reset_at(Vector3(point.x + bots.find(bot) * 6.0, 0.1, point.y), 0.0)
	await wait_physics_frames(2)
	assert_has(director.rivals_of(bots[0]), bots[1])
	director.set_target(bots[0], bots[1])
	# Entrar al portal saca al Runner del grupo `runners` (ver RoundPortal).
	bots[1].remove_from_group("runners")
	assert_does_not_have(director.rivals_of(bots[0]), bots[1], "Quien escapó ya no es rival")
	var brain: BotBrain = bots[0].controller
	for i: int in range(5):
		brain.think(1.0 / 30.0)
	assert_ne(brain.target, bots[1], "Y nadie lo conserva como objetivo")


func _player_dies(times: int) -> void:
	for i: int in range(times):
		EventBus.runner_destroyed.emit(runner, bots[0], &"laser")


func _start_playing() -> void:
	sandbox.start_round(1)
	clock.tick(Balance.get_f("round.intro_s") + Balance.get_f("round.countdown_s"))


func _kill(victim: Runner, killer: Runner) -> void:
	var hit := DamageInfo.new()
	hit.type = Enums.DamageType.BARRIER
	hit.source = killer
	hit.weapon_id = &"barrier"
	hit.amount = victim.health.current
	victim.health.apply(hit)
