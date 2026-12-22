extends GutTest
## HUD de partida: los Control se instancian solos y se alimentan de señales de EventBus.

const RUNNER := preload("res://entities/runner/runner.tscn")
const QUOTA := 2

var player: Runner
var kuntur: Runner
var chikchi: Runner


func before_each() -> void:
	player = _runner(&"puma")
	kuntur = _runner(&"kuntur")
	chikchi = _runner(&"chikchi")


func _runner(id: StringName) -> Runner:
	var runner: Runner = RUNNER.instantiate()
	runner.runner_id = id
	add_child_autofree(runner)
	runner.set_physics_process(false)
	return runner


func _board() -> MatchBoard:
	var board := MatchBoard.new()
	add_child_autofree(board)
	board.player = player
	return board


func _feed() -> KillFeed:
	var feed := KillFeed.new()
	add_child_autofree(feed)
	return feed


func _messages() -> CenterMessages:
	var messages := CenterMessages.new()
	add_child_autofree(messages)
	messages.player = player
	return messages


func _join(runners: Array[Runner], lives: int = 3) -> void:
	for runner: Runner in runners:
		EventBus.quota_progress_changed.emit(runner, 0, QUOTA)
		EventBus.lives_changed.emit(runner, lives)


func _names(board: MatchBoard) -> Array[String]:
	var names: Array[String] = []
	for row: Dictionary in board.rows():
		names.append(row.name)
	return names


func test_board_hides_without_rivals() -> void:
	var board: MatchBoard = _board()
	assert_false(board.visible, "sin señales no se muestra")
	_join([player])
	assert_eq(board.participant_count(), 1)
	assert_false(board.visible, "el jugador solo no es una partida")
	_join([kuntur])
	assert_true(board.visible)


func test_board_rows_show_name_color_quota_and_lives() -> void:
	var board: MatchBoard = _board()
	_join([player, kuntur])
	var rows: Array[Dictionary] = board.rows()
	assert_eq(rows.size(), 2)
	assert_eq(rows[0].name, "Puma")
	assert_eq(rows[0].color, player.stats.color)
	assert_true(rows[0].is_player)
	assert_false(rows[1].is_player)
	assert_eq(rows[1].color, kuntur.stats.color)
	assert_eq(board.row_text(0), "Puma   0/2   3   EN JUEGO")
	EventBus.quota_progress_changed.emit(player, 1, QUOTA)
	EventBus.lives_changed.emit(player, 2)
	assert_eq(board.row_text(0), "Puma   1/2   2   EN JUEGO")


func test_board_orders_by_kills_and_keeps_arrival_order_on_ties() -> void:
	var board: MatchBoard = _board()
	_join([player, kuntur, chikchi])
	assert_eq(_names(board), ["Puma", "Kuntur", "Chikchi"] as Array[String])
	EventBus.quota_progress_changed.emit(chikchi, 2, QUOTA)
	EventBus.quota_progress_changed.emit(kuntur, 1, QUOTA)
	assert_eq(_names(board), ["Chikchi", "Kuntur", "Puma"] as Array[String])
	EventBus.quota_progress_changed.emit(player, 1, QUOTA)
	assert_eq(_names(board), ["Chikchi", "Puma", "Kuntur"] as Array[String])


func test_board_states_follow_signals() -> void:
	var board: MatchBoard = _board()
	_join([player, kuntur, chikchi])
	EventBus.runner_destroyed.emit(kuntur, player, &"missile")
	assert_eq(board.row_text(1), "Kuntur   0/2   3   CAÍDO")
	EventBus.runner_respawned.emit(kuntur)
	assert_eq(board.row_text(1), "Kuntur   0/2   3   EN JUEGO")
	EventBus.lives_changed.emit(kuntur, 0)
	EventBus.runner_eliminated.emit(kuntur)
	EventBus.runner_destroyed.emit(kuntur, player, &"laser")
	assert_eq(board.row_text(1), "Kuntur   0/2   0   ELIMINADO")
	EventBus.runner_escaped.emit(chikchi, 12.0)
	assert_eq(board.row_text(2), "Chikchi   0/2   3   ESCAPÓ")
	EventBus.round_state_changed.emit(RoundManager.State.RESULTS)
	assert_eq(board.row_text(0), "Puma   0/2   3   PURGADO")
	assert_eq(board.row_text(2), "Chikchi   0/2   3   ESCAPÓ", "quien escapó no se purga")


func test_board_resets_states_and_drops_freed_runners_on_intro() -> void:
	var board: MatchBoard = _board()
	var ghost: Runner = RUNNER.instantiate()
	add_child(ghost)
	_join([player, kuntur, ghost])
	EventBus.runner_eliminated.emit(kuntur)
	ghost.free()
	# Mismo orden que en el juego: RoundProgress publica cuotas y vidas antes que el marcador.
	_join([player, kuntur])
	EventBus.round_intro_started.emit(1, 2, 3)
	assert_eq(board.participant_count(), 2)
	assert_eq(board.row_text(1), "Kuntur   0/3   3   EN JUEGO")


func test_board_never_changes_game_state() -> void:
	var board: MatchBoard = _board()
	_join([player, kuntur])
	EventBus.runner_destroyed.emit(kuntur, player, &"missile")
	EventBus.runner_eliminated.emit(kuntur)
	assert_false(kuntur.health.destroyed)
	assert_eq(kuntur.current_integrity, kuntur.stats.max_integrity)
	assert_true(board.visible)


func test_feed_writes_kills_in_spanish() -> void:
	var feed: KillFeed = _feed()
	assert_false(feed.visible, "vacío no se muestra")
	EventBus.runner_destroyed.emit(player, kuntur, &"missile")
	assert_true(feed.visible)
	assert_eq(feed.lines(), ["Kuntur → Puma · misil"] as Array[String])
	kuntur.health.life_id += 1
	EventBus.runner_destroyed.emit(kuntur, chikchi, &"laser")
	chikchi.health.life_id += 1
	EventBus.runner_destroyed.emit(chikchi, player, &"shockwave")
	assert_eq(feed.lines()[1], "Chikchi → Kuntur · láser")
	assert_eq(feed.lines()[2], "Puma → Chikchi · onda de choque")
	assert_eq(KillFeed.weapon_name(&"ion_whip"), "látigo de iones")
	assert_eq(KillFeed.weapon_name(&"plasma_lance"), "plasma lance", "arma sin traducir")


func test_feed_counts_each_life_once() -> void:
	var feed: KillFeed = _feed()
	EventBus.runner_destroyed.emit(player, kuntur, &"missile")
	EventBus.runner_destroyed.emit(player, kuntur, &"missile")
	assert_eq(feed.lines().size(), 1)
	player.health.life_id += 1
	EventBus.runner_destroyed.emit(player, kuntur, &"missile")
	assert_eq(feed.lines().size(), 2)


func test_feed_unattributed_deaths_escapes_and_eliminations() -> void:
	var feed: KillFeed = _feed()
	EventBus.runner_destroyed.emit(player, null, &"purge")
	EventBus.runner_destroyed.emit(kuntur, null, &"tower")
	EventBus.runner_destroyed.emit(chikchi, chikchi, &"missile")
	EventBus.runner_escaped.emit(kuntur, 30.0)
	EventBus.runner_eliminated.emit(player)
	assert_eq(feed.lines(), ["Puma cayó en la Purga", "Kuntur fue alcanzado por una torre",
			"Chikchi se destruyó", "Kuntur escapó", "Puma eliminado"] as Array[String])
	chikchi.health.life_id += 1
	EventBus.runner_destroyed.emit(chikchi, null, &"unknown_hazard")
	assert_eq(feed.lines()[-1], "Chikchi fue destruido")
	EventBus.mercy_kill.emit(kuntur, player)
	assert_eq(feed.lines()[-1], "Kuntur remató al piloto de Puma")


func test_feed_keeps_last_lines_and_fades_them_out() -> void:
	var feed: KillFeed = _feed()
	for index: int in range(KillFeed.MAX_LINES + 2):
		EventBus.runner_escaped.emit(kuntur if index % 2 == 0 else chikchi, 1.0)
	assert_eq(feed.lines().size(), KillFeed.MAX_LINES)
	assert_eq(feed.line_alpha(0), 1.0)
	feed.advance(KillFeed.LINE_LIFETIME_S - KillFeed.FADE_S * 0.5)
	assert_almost_eq(feed.line_alpha(0), 0.5, 0.01)
	EventBus.runner_eliminated.emit(player)
	feed.advance(KillFeed.FADE_S)
	assert_eq(feed.lines(), ["Puma eliminado"] as Array[String], "las viejas vencen")
	feed.advance(KillFeed.LINE_LIFETIME_S)
	assert_true(feed.lines().is_empty())
	assert_false(feed.visible)
	assert_false(feed.is_processing(), "sin líneas no consume fotogramas")


func test_feed_clears_on_new_round() -> void:
	var feed: KillFeed = _feed()
	EventBus.runner_destroyed.emit(player, kuntur, &"missile")
	EventBus.round_intro_started.emit(1, 2, 2)
	assert_true(feed.lines().is_empty())
	EventBus.runner_destroyed.emit(player, kuntur, &"missile")
	assert_eq(feed.lines().size(), 1, "la vida ya vista no bloquea la ronda nueva")


func test_messages_round_flow_with_colors_and_durations() -> void:
	var messages: CenterMessages = _messages()
	assert_eq(messages.message_text(), "")
	assert_false(messages.is_processing(), "en reposo no consume fotogramas")
	EventBus.round_intro_started.emit(1, 2, 3)
	assert_eq(messages.message_text(), "RONDA 2 — 3 BAJAS PARA ESCAPAR")
	assert_eq(messages.message_color(), Color.WHITE)
	messages.advance(CenterMessages.INTRO_S - 0.1)
	assert_ne(messages.message_text(), "")
	messages.advance(0.2)
	assert_eq(messages.message_text(), "")
	EventBus.round_started.emit()
	assert_eq(messages.message_text(), "¡VAMOS!")
	assert_eq(messages.message_color(), player.stats.color)
	messages.advance(CenterMessages.GO_S)
	EventBus.purge_started.emit()
	assert_eq(messages.message_text(), "PURGA")
	assert_eq(messages.message_color(), CenterMessages.RED)
	messages.advance(CenterMessages.PURGE_S)
	assert_eq(messages.message_text(), "")
	EventBus.round_intro_started.emit(1, 1, 1)
	assert_eq(messages.message_text(), "RONDA 1 — 1 BAJA PARA ESCAPAR")


func test_messages_only_speak_about_the_player() -> void:
	var messages: CenterMessages = _messages()
	EventBus.quota_reached.emit(kuntur)
	EventBus.pickup_collected.emit(kuntur, &"missile")
	EventBus.score_changed.emit(kuntur, 500, &"mercy_kill")
	assert_eq(messages.message_text(), "")
	EventBus.pickup_collected.emit(player, &"missile")
	assert_eq(messages.message_text(), "MISIL RECOGIDO")
	messages.advance(CenterMessages.PICKUP_S)
	assert_eq(messages.message_text(), "")
	EventBus.score_changed.emit(player, 100, &"kill")
	assert_eq(messages.message_text(), "", "solo el remate tiene mensaje")
	EventBus.score_changed.emit(player, 500, &"mercy_kill")
	assert_eq(messages.message_text(), "REMATE +500")
	assert_eq(messages.message_color(), CenterMessages.GOLD)
	EventBus.quota_reached.emit(player)
	assert_eq(messages.message_text(), "CUOTA CUMPLIDA — VUELVE AL ÁREA 0")
	assert_eq(messages.message_color(), player.stats.color)
	EventBus.pickup_collected.emit(player, &"shockwave")
	assert_eq(messages.message_text(), "CUOTA CUMPLIDA — VUELVE AL ÁREA 0",
			"una recogida no tapa un aviso de ronda")
	assert_eq(CenterMessages.pickup_text(&"health_orb"), "SALUD RECOGIDA")


func test_messages_lock_alert_lasts_while_locked() -> void:
	var messages: CenterMessages = _messages()
	EventBus.lock_started.emit(player, kuntur, &"missile")
	assert_false(messages.is_locked(), "fijar a otro no avisa")
	kuntur.missile_lock.target = player
	EventBus.lock_started.emit(kuntur, player, &"missile")
	assert_true(messages.is_locked())
	assert_eq(messages.alert_text(), "⚠ TE TIENEN FIJADO ⚠")
	messages.advance(5.0)
	assert_true(messages.is_locked(), "dura lo que dure la fijación")
	kuntur.missile_lock.target = null
	EventBus.lock_lost.emit(kuntur, player)
	assert_false(messages.is_locked())
	assert_eq(messages.alert_text(), "")
	# Una fijación que se pierde sin señal (atacante destruido) no deja el aviso colgado.
	EventBus.lock_started.emit(chikchi, player, &"missile")
	messages.advance(0.1)
	assert_false(messages.is_locked())
	assert_false(messages.is_processing())


func test_match_hud_places_board_and_feed_top_right() -> void:
	var hud := MatchHud.new()
	add_child_autofree(hud)
	hud.player = player
	assert_eq(hud.board.player, player)
	assert_eq(hud.messages.player, player)
	assert_eq(hud.board.anchor_left, 1.0)
	assert_eq(hud.feed.anchor_left, 1.0)
	assert_gt(hud.feed.offset_top, hud.board.offset_bottom - 0.01, "el registro va debajo")
	var screen_h: float = ProjectSettings.get_setting("display/window/size/viewport_height")
	assert_lt(hud.feed.offset_bottom, screen_h * 0.75, "deja libre la franja inferior (radar)")
	assert_false(hud.board.visible)
	assert_false(hud.feed.visible)
	EventBus.purge_started.emit()
	var label: Label = hud.messages.get_child(0)
	var screen_w: float = ProjectSettings.get_setting("display/window/size/viewport_width")
	assert_almost_eq(label.get_global_rect().get_center().x, screen_w * 0.5, 1.0, "centrado")
	assert_gt(label.get_global_rect().position.y, screen_h * 0.25)


func test_sandbox_hud_follows_a_round_with_bots() -> void:
	var sandbox: Node3D = add_child_autofree(
			load("res://levels/domain_01/penal_altiplano_sandbox.tscn").instantiate())
	await wait_physics_frames(2)
	var hud: MatchHud = sandbox.get_node("MatchHud")
	assert_eq(hud.player, sandbox.runner)
	assert_false(hud.board.visible, "sin rivales el marcador no aparece")
	var bots: Array[Runner] = sandbox.add_bots(3)
	sandbox.start_round(1)
	assert_true(hud.board.visible)
	assert_eq(hud.board.participant_count(), 4)
	assert_eq(hud.messages.message_text(),
			"RONDA 1 — %d BAJAS PARA ESCAPAR" % sandbox.clock.quota)
	var lives: int = Balance.get_i("round.lives_per_round")
	for row: Dictionary in hud.board.rows():
		assert_eq(row.lives, lives)
		assert_eq(row.state, MatchBoard.RowState.IN_PLAY)
	sandbox.clock.tick(Balance.get_f("round.intro_s") + Balance.get_f("round.countdown_s"))
	assert_eq(sandbox.clock.state, RoundManager.State.PLAYING)
	var info := DamageInfo.new()
	info.type = Enums.DamageType.PURGE
	info.source = sandbox.runner
	info.weapon_id = &"missile"
	bots[0].health.apply(info)
	var top: Dictionary = hud.board.rows()[0]
	assert_true(top.is_player, "el jugador sube al primer puesto con su baja")
	assert_eq(top.kills, 1)
	assert_eq(hud.feed.lines()[-1], "%s → %s · misil" % [sandbox.runner.stats.display_name,
			bots[0].stats.display_name])
	sandbox.start_bots_preview()
	assert_true(hud.board.visible, "la vista de espectador conserva el marcador")
	assert_true(hud.feed.visible)
	assert_false(sandbox.status.visible)
