extends GutTest
## PUR-060: HUD del jugador. Cada elemento refleja su dato del juego y el HUD se oculta
## cuando la cámara activa no es la del jugador. La partida real: `test_player_hud_match.gd`.

const RUNNER := preload("res://entities/runner/runner.tscn")

var manager: RoundManager
var progress: RoundProgress
var player: Runner
var rival: Runner
var hud: PlayerHud


func before_each() -> void:
	manager = add_child_autofree(RoundManager.new())
	manager.set_physics_process(false)
	progress = RoundProgress.new()
	manager.add_child(progress)
	player = _runner(&"chikchi")
	rival = _runner(&"puma")
	progress.register(player)
	progress.register(rival)
	manager.begin(1, 1)
	manager.tick(Balance.get_f("round.intro_s") + Balance.get_f("round.countdown_s") + 0.001)
	hud = PlayerHud.new()
	hud.setup(player, manager, progress)
	add_child_autofree(hud)
	_player_camera().make_current()


func _runner(id: StringName) -> Runner:
	var runner: Runner = RUNNER.instantiate()
	runner.runner_id = id
	add_child_autofree(runner)
	runner.set_physics_process(false)
	return runner


func _player_camera() -> Camera3D:
	return player.get_node("RunnerCamera/SpringArm3D/Camera3D")


func _hit(
	victim: Runner, amount: float, source: Runner = null,
	type: Enums.DamageType = Enums.DamageType.MISSILE,
) -> void:
	var info := DamageInfo.new()
	info.type = type
	info.source = source
	info.amount = amount
	victim.health.apply(info)


func _kill(victim: Runner, killer: Runner) -> void:
	_hit(victim, victim.health.current, killer, Enums.DamageType.PURGE)
	assert_true(victim.health.destroyed)


func test_integrity_bar_and_figure_follow_damage() -> void:
	var vitals: HudVitalsPanel = hud.vitals
	var top: float = player.health.maximum
	assert_eq(vitals.integrity_text(), str(roundi(top)))
	assert_eq(vitals.integrity_max_text(), "/ %d" % roundi(top))
	assert_eq(vitals.integrity_fraction(), 1.0)
	assert_eq(vitals.integrity_state(), HudVitalsPanel.Integrity.OK)
	assert_eq(vitals.integrity_note(), "", "Entero no lleva aviso")
	assert_eq(vitals.integrity_color(), HudDraw.GOOD_COLOR)
	_hit(player, top * 0.5)
	assert_almost_eq(vitals.integrity_fraction(), 0.5, 0.001)
	assert_eq(vitals.integrity_text(), str(ceili(top * 0.5)))
	assert_eq(vitals.integrity_state(), HudVitalsPanel.Integrity.LOW)
	assert_eq(vitals.integrity_note(), HudVitalsPanel.LOW_TEXT, "El color no avisa solo")
	assert_eq(vitals.integrity_color(), HudDraw.WARN_COLOR)
	_hit(player, top * 0.3)
	assert_almost_eq(vitals.integrity_fraction(), 0.2, 0.001)
	assert_eq(vitals.integrity_state(), HudVitalsPanel.Integrity.CRITICAL)
	assert_eq(vitals.integrity_note(), HudVitalsPanel.CRITICAL_TEXT)
	assert_eq(vitals.integrity_color(), HudDraw.BAD_COLOR)
	_hit(player, top)
	assert_eq(vitals.integrity_text(), "0")
	assert_eq(vitals.integrity_state(), HudVitalsPanel.Integrity.DESTROYED)
	assert_eq(vitals.integrity_note(), HudVitalsPanel.DESTROYED_TEXT)


func test_integrity_thresholds_come_from_balance() -> void:
	var vitals: HudVitalsPanel = hud.vitals
	var ok: float = Balance.get_f("hud.integrity_ok_fraction")
	var critical: float = Balance.get_f("hud.integrity_critical_fraction")
	assert_eq(ok, 0.6, "docs/05: verde por encima del 60 %")
	assert_eq(critical, 0.3, "docs/05: rojo por debajo del 30 %")
	player.health.current = player.health.maximum * (ok + 0.01)
	assert_eq(vitals.integrity_state(), HudVitalsPanel.Integrity.OK)
	player.health.current = player.health.maximum * (ok - 0.01)
	assert_eq(vitals.integrity_state(), HudVitalsPanel.Integrity.LOW)
	player.health.current = player.health.maximum * (critical + 0.01)
	assert_eq(vitals.integrity_state(), HudVitalsPanel.Integrity.LOW)
	player.health.current = player.health.maximum * (critical - 0.01)
	assert_eq(vitals.integrity_state(), HudVitalsPanel.Integrity.CRITICAL)


func test_spawn_shield_is_noted_while_integrity_is_fine() -> void:
	player.health.spawn_shield_s = 1.25
	assert_eq(hud.vitals.integrity_note(), HudVitalsPanel.SHIELD_TEXT % 1.25)
	player.health.spawn_shield_s = 0.0
	assert_eq(hud.vitals.integrity_note(), "")


func test_barrier_bar_follows_spent_energy_and_drainer_block() -> void:
	var vitals: HudVitalsPanel = hud.vitals
	var top: float = player.stats.barrier_energy
	assert_eq(vitals.barrier_fraction(), 1.0)
	assert_eq(vitals.barrier_text(), str(roundi(top)))
	assert_eq(vitals.barrier_max_text(), "/ %d" % roundi(top))
	assert_eq(vitals.barrier_note(), "")
	player.barrier.energy = top * 0.25
	assert_almost_eq(vitals.barrier_fraction(), 0.25, 0.001)
	assert_eq(vitals.barrier_text(), str(floori(top * 0.25)))
	player.status.barrier_block_left = 2.0
	assert_true(vitals.barrier_blocked())
	assert_eq(vitals.barrier_note(), HudVitalsPanel.BLOCKED_TEXT)
	player.status.barrier_block_left = 0.0
	player.barrier.energy = 0.4
	assert_eq(vitals.barrier_text(), "0")
	assert_eq(vitals.barrier_note(), HudVitalsPanel.EMPTY_TEXT)


func test_slots_follow_pickup_cycle_and_fire() -> void:
	var slots: HudWeaponSlots = hud.slots
	var empty: String = HudWeaponSlots.EMPTY_TEXT
	assert_eq(slots.slot_names().size(), Balance.get_i("inventory.secondary_slots"))
	assert_eq(slots.slot_names(), [empty, empty, empty] as Array[String])
	assert_eq(slots.selected_slot(), -1, "Sin armas no hay ranura seleccionada")
	player.inventory.add(&"missile")
	player.inventory.add(&"shockwave")
	assert_eq(slots.slot_names(), ["MISIL", "ONDA DE CHOQUE", empty] as Array[String])
	assert_eq(slots.selected_slot(), 0)
	player.inventory.cycle(1)
	assert_eq(slots.selected_slot(), 1)
	player.inventory.cycle(1)
	assert_eq(slots.selected_slot(), 0, "El ciclo vuelve a la primera ocupada")
	assert_eq(player.inventory.take_selected(), &"missile")
	assert_eq(slots.slot_names(), ["ONDA DE CHOQUE", empty, empty] as Array[String])
	assert_eq(slots.selected_slot(), 0)
	player.inventory.take_selected()
	assert_eq(slots.selected_slot(), -1)
	# Los nombres salen de la tabla del registro de bajas: una sola tabla para todo el HUD.
	for weapon: StringName in [&"missile", &"shockwave", &"ram", &"drainer", &"ion_whip"]:
		player.inventory.clear()
		player.inventory.add(weapon)
		assert_eq(hud.slots.slot_names()[0], KillFeed.weapon_name(weapon).to_upper())


func test_long_slot_names_wrap_in_two_lines() -> void:
	var slots: HudWeaponSlots = hud.slots
	var room: float = slots.slot_rect(0).size.x - HudWeaponSlots.SLOT_PAD_PX * 2.0
	assert_eq(slots.name_lines("MISIL", room), PackedStringArray(["MISIL"]))
	assert_eq(slots.name_lines("ONDA DE CHOQUE", room), PackedStringArray(["ONDA DE", "CHOQUE"]))
	for line: String in slots.name_lines("ONDA DE CHOQUE", room):
		assert_lte(HudDraw.text_width(line, HudWeaponSlots.WRAPPED_SIZE), room, line)
	var last: Rect2 = slots.slot_rect(player.inventory.capacity() - 1)
	assert_almost_eq(last.end.x, HudWeaponSlots.WIDTH_PX - HudWeaponSlots.PAD_PX, 0.01)


func test_own_lock_progress_is_shown_with_the_slots() -> void:
	assert_eq(hud.slots.lock_text(), "")
	player.missile_lock.target = rival
	player.missile_lock.progress = 0.4
	assert_eq(hud.slots.lock_text(), HudWeaponSlots.LOCKING_TEXT % 40)
	player.missile_lock.progress = 1.0
	assert_eq(hud.slots.lock_text(), HudWeaponSlots.LOCKED_TEXT)


func test_clock_shows_tenths_and_changes_color_at_balance_marks() -> void:
	var panel: HudRoundPanel = hud.round_panel
	manager.seconds_left = 294.37
	assert_eq(panel.clock_text(), "4:54.3")
	assert_eq(panel.clock_color(), HudDraw.TEXT_COLOR)
	assert_eq(panel.caption_text(), HudRoundPanel.ROUND_TEXT % 1)
	manager.seconds_left = 9.0
	assert_eq(panel.clock_text(), "0:09.0")
	var yellow: float = Balance.get_f("round.clock_yellow_at_s")
	var warning: float = Balance.get_f("round.warning_at_s")
	manager.seconds_left = yellow + 0.1
	assert_eq(panel.clock_color(), HudDraw.TEXT_COLOR)
	manager.seconds_left = yellow
	assert_eq(panel.clock_text(), "1:00.0")
	assert_eq(panel.clock_color(), HudDraw.WARN_COLOR)
	assert_false(panel.is_warning())
	manager.seconds_left = warning + 0.1
	assert_eq(panel.clock_color(), HudDraw.WARN_COLOR)
	manager.seconds_left = warning
	assert_true(panel.is_warning())
	assert_eq(panel.clock_color(), HudDraw.BAD_COLOR)
	assert_eq(panel.caption_text(), HudRoundPanel.WARNING_TEXT, "El aviso también se lee")


func test_purge_phase_replaces_the_clock() -> void:
	var panel: HudRoundPanel = hud.round_panel
	manager.tick(manager.seconds_left + 0.001)
	assert_eq(manager.state, RoundManager.State.PURGE)
	assert_eq(panel.clock_text(), HudRoundPanel.PURGE_TEXT)
	assert_eq(panel.clock_color(), HudDraw.BAD_COLOR)
	assert_false(panel.is_warning(), "En la Purga ya no es un aviso")
	_kill(player, null)
	assert_eq(panel.status_text(), HudRoundPanel.PURGED_TEXT)


func test_quota_counts_kills_and_announces_the_open_portal() -> void:
	var panel: HudRoundPanel = hud.round_panel
	assert_eq(manager.quota, 2)
	assert_eq(panel.kills_text(), "0 / 2")
	assert_eq(panel.status_text(), HudRoundPanel.MISSING_TEXT % 2)
	assert_false(panel.portal_open())
	_kill(rival, player)
	assert_eq(panel.kills_text(), "1 / 2")
	assert_eq(panel.status_text(), HudRoundPanel.MISSING_ONE_TEXT)
	assert_eq(panel.status_color(), HudDraw.MUTED_COLOR)
	rival.reset_at(Vector3.ZERO)
	_kill(rival, player)
	assert_eq(panel.kills_text(), "2 / 2")
	assert_true(panel.portal_open())
	assert_eq(panel.status_text(), HudRoundPanel.PORTAL_TEXT)
	assert_eq(panel.status_color(), player.stats.color, "En el color del Runner")


func test_lives_drop_with_each_death_and_last_one_is_out() -> void:
	var panel: HudRoundPanel = hud.round_panel
	var lives: int = Balance.get_i("round.lives_per_round")
	assert_eq(panel.lives_text(), str(lives))
	_kill(player, rival)
	assert_eq(panel.lives_text(), str(lives - 1))
	assert_eq(panel.status_text(), HudRoundPanel.DESTROYED_TEXT)
	assert_eq(panel.status_color(), HudDraw.BAD_COLOR)
	for life: int in range(lives - 1):
		player.reset_at(Vector3.ZERO)
		_kill(player, rival)
	assert_eq(panel.lives_text(), "0")
	assert_eq(panel.status_text(), HudRoundPanel.NO_LIVES_TEXT)


func test_area_follows_the_players_crossings_only() -> void:
	var panel: HudRoundPanel = hud.round_panel
	EventBus.area_changed.emit(rival, 3)
	assert_eq(panel.caption_text(), HudRoundPanel.ROUND_TEXT % 1)
	EventBus.area_changed.emit(player, 2)
	assert_eq(panel.caption_text(), "RONDA 1 · ÁREA 2")
	panel._area = 8
	assert_eq(panel.caption_text(), "RONDA 1 · PATIO 4–1")
	panel._area = 2


func test_score_groups_thousands() -> void:
	assert_eq(HudRoundPanel.group_thousands(0), "0")
	assert_eq(HudRoundPanel.group_thousands(950), "950")
	assert_eq(HudRoundPanel.group_thousands(7770), "7 770")
	assert_eq(HudRoundPanel.group_thousands(12580), "12 580")
	assert_eq(HudRoundPanel.group_thousands(1234567), "1 234 567")
	assert_eq(hud.round_panel.score_text(), "", "Sin puntaje no hay celda")


func test_figures_use_fixed_cells_so_they_do_not_dance() -> void:
	assert_eq(HudDraw.figure_width("1:11.1", 40), HudDraw.figure_width("8:08.8", 40))
	assert_eq(HudDraw.figure_width("111", 18), HudDraw.figure_width("240", 18))
	assert_gt(HudDraw.figure_width("1000", 18), HudDraw.figure_width("100", 18))


func test_another_camera_hides_vitals_and_slots_but_the_round_panel_stays_while_playing() -> void:
	hud.refresh()
	assert_true(hud.should_show())
	assert_true(hud.round_panel.visible and hud.vitals.visible and hud.slots.visible)
	var other: Camera3D = add_child_autofree(Camera3D.new())
	other.make_current()
	hud.refresh()
	assert_false(hud.should_show(), "Otra cámara manda: vista general o espectador")
	assert_false(hud.vitals.visible or hud.slots.visible)
	assert_true(hud.round_panel.visible, "Quien espera fuera de la ronda sigue viendo el reloj")
	# Antes de que la ronda corra (presentación con la vista general) no hay panel.
	assert_true(manager.finish({"reason": "all_resolved"}))
	manager.begin(1, 2)
	assert_eq(manager.state, RoundManager.State.INTRO)
	hud.refresh()
	assert_false(hud.round_panel.visible or hud.vitals.visible or hud.slots.visible)
	_player_camera().make_current()
	hud.refresh()
	assert_true(hud.round_panel.visible and hud.vitals.visible and hud.slots.visible)


func test_status_says_the_player_escaped_until_the_next_round() -> void:
	var panel: HudRoundPanel = hud.round_panel
	EventBus.runner_escaped.emit(rival, 200.0)
	assert_ne(panel.status_text(), HudRoundPanel.ESCAPED_TEXT, "Solo cuenta el jugador")
	EventBus.area_changed.emit(player, 2)
	assert_string_contains(panel.caption_text(), "ÁREA 2")
	EventBus.runner_escaped.emit(player, 180.0)
	assert_eq(panel.status_text(), HudRoundPanel.ESCAPED_TEXT)
	assert_eq(panel.caption_text(), "RONDA 1", "Quien escapó ya no está en ningún área")
	assert_eq(panel.status_color(), player.stats.color)
	EventBus.round_intro_started.emit(1, 2, 3)
	assert_ne(panel.status_text(), HudRoundPanel.ESCAPED_TEXT, "Cada ronda empieza de cero")


func test_destroyed_player_keeps_only_the_round_panel() -> void:
	_kill(player, rival)
	hud.refresh()
	assert_true(hud.round_panel.visible, "El reloj y la reaparición siguen a la vista")
	assert_false(hud.vitals.visible)
	assert_false(hud.slots.visible)


func test_hud_hides_outside_a_round() -> void:
	assert_true(manager.finish({"reason": "all_resolved"}))
	assert_eq(manager.state, RoundManager.State.RESULTS)
	hud.refresh()
	assert_false(hud.round_panel.visible or hud.vitals.visible or hud.slots.visible)
	var orphan := PlayerHud.new()
	add_child_autofree(orphan)
	assert_false(orphan.should_show(), "Sin jugador no se muestra")


func test_panels_do_not_overlap_each_other_nor_the_fast_forward_hint() -> void:
	var view: Vector2 = hud.get_viewport_rect().size
	var top: Rect2 = hud.round_panel.get_global_rect()
	var vitals: Rect2 = hud.vitals.get_global_rect()
	var slots: Rect2 = hud.slots.get_global_rect()
	assert_false(vitals.intersects(slots))
	assert_false(top.intersects(slots) or top.intersects(vitals))
	assert_almost_eq(top.get_center().x, view.x * 0.5, 0.01, "Centrado arriba")
	assert_eq(slots.position.x, vitals.position.x, "Misma columna izquierda")
	assert_eq(slots.size.x, vitals.size.x)
	assert_almost_eq(vitals.end.y, view.y - PlayerHud.MARGIN_PX, 0.01)
	# El aviso de espera acelerada va centrado; su texto más largo mide unos 540 px.
	var hint := Rect2(view.x * 0.5 - 280.0, view.y - RoundFastForward.BOTTOM_MARGIN_PX, 560.0,
			RoundFastForward.FONT_PX * 1.6)
	assert_false(hint.intersects(vitals) or hint.intersects(slots))
	var radar := Rect2(view - Vector2.ONE * (Radar.MARGIN_PX + 256.0), Vector2.ONE * 256.0)
	assert_false(radar.intersects(vitals) or radar.intersects(slots), "Ni ampliado")
	var board_left: float = view.x - MatchHud.MARGIN_PX - MatchBoard.WIDTH_PX
	assert_lt(top.end.x, board_left, "El marcador queda a la derecha")
	assert_lt(top.end.y, view.y * CenterMessages.MESSAGE_ANCHOR_Y - 40.0)
