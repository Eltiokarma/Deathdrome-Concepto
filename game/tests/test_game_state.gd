extends GutTest
## PUR-065: partida guardada, créditos y casillas de contraseña.

const DOMAIN := preload("res://levels/domain_01/penal_altiplano_sandbox.tscn")
const MENU := preload("res://ui/menus/main_menu.tscn")
const FILE := "user://test_save_case.json"

var store: GameStateStore
var start: int


func before_each() -> void:
	MatchSetup.clear()
	_clean()
	start = Balance.get_i("campaign.start_credits")
	store = _store()
	GameState.reset()


func after_each() -> void:
	MatchSetup.clear()
	get_tree().paused = false
	_clean()
	GameState.reset()
	GameState.save()


func test_a_new_player_starts_with_the_campaign_credits() -> void:
	assert_eq(store.credits, start)
	assert_true(store.is_unlocked(1))
	assert_false(store.is_unlocked(2))
	assert_eq(store.best_score(1), 0)
	assert_eq(GameState.path, "user://test_save.json", "Las pruebas no tocan la partida real")


func test_progress_survives_closing_the_game() -> void:
	store.spend_failed_round()
	store.complete_domain(1, 21950)
	store.complete_domain(1, 100)
	var again: GameStateStore = _store()
	assert_eq(again.credits, start - 1)
	assert_true(again.is_unlocked(2))
	assert_eq(again.best_score(1), 21950, "Un puntaje peor no pisa al mejor")
	assert_eq(JSON.parse_string(FileAccess.get_file_as_string(FILE)).schema,
			float(GameStateStore.SCHEMA_VERSION))
	assert_false(FileAccess.file_exists(FILE + GameStateStore.TEMP_SUFFIX))


func test_broken_files_start_over_and_keep_a_copy() -> void:
	for text: String in ["{\"schema\": 1, \"cred", "[]", "{\"schema\": 99, \"credits\": 3}",
			"{\"schema\": 1, \"credits\": 500, \"highest_domain\": 1}",
			"{\"schema\": 1, \"credits\": 2.5, \"highest_domain\": 1}",
			"{\"schema\": 1, \"credits\": 2, \"highest_domain\": 40}"]:
		_clean()
		_write(text)
		var loaded: GameStateStore = _store()
		assert_eq(loaded.credits, start, text)
		assert_eq(loaded.highest_domain, 1, text)
		loaded.save()
		assert_eq(FileAccess.get_file_as_string(FILE + GameStateStore.BACKUP_SUFFIX), text,
				"Lo ilegible se aparta antes de escribir encima")


func test_password_restores_domain_and_credits_and_a_bad_one_changes_nothing() -> void:
	assert_eq(store.restore(DomainPassword.encode(3, 5)), {"domain": 3, "credits": 5})
	assert_eq(store.credits, 5)
	assert_true(store.is_unlocked(3))
	assert_eq(store.restore("AAA-AAA"), {})
	assert_eq(store.credits, 5)
	store.restore(DomainPassword.encode(2, 1))
	assert_true(store.is_unlocked(3), "Una clave anterior no cierra lo ya abierto")
	assert_eq(_store().credits, 1)


func test_failing_rounds_spends_credits_until_game_over() -> void:
	var sandbox: Node3D = await _match()
	var clock: RoundManager = sandbox.get_node("RoundManager")
	var results: MatchResultsScreen = sandbox.results
	sandbox.flow._cleared[1] = {sandbox.runner.get_instance_id(): 500}
	for left: int in range(start - 1, -1, -1):
		sandbox.start_round(2)
		_fail(sandbox)
		assert_eq(GameState.credits, left)
		assert_has(results.stat_texts, "CRÉDITOS %d" % left)
		assert_eq(sandbox.flow.last_round.next, MatchFlow.Next.RETRY if left > 0
				else MatchFlow.Next.GAME_OVER)
	assert_string_contains(results.title_label.text, "GAME OVER")
	assert_eq(results.primary_button.text, "Volver al inicio del Dominio")
	results.primary_button.pressed.emit()
	assert_eq(clock.round_index, 1, "Vuelve al inicio del Dominio, no a la ronda fallida")
	assert_eq(clock.state, RoundManager.State.INTRO)
	assert_eq(GameState.credits, start)
	assert_eq(sandbox.flow.domain_summary().rounds_cleared, 0, "Se pierde lo superado")


func test_dying_or_restarting_in_time_is_free_but_a_lost_round_is_not() -> void:
	var sandbox: Node3D = await _match()
	var clock: RoundManager = sandbox.get_node("RoundManager")
	_play(clock)
	_kill(sandbox.runner)
	assert_false(sandbox.flow.is_lost(), "Morir con vidas no pierde la ronda")
	sandbox.flow.restart_round()
	assert_eq(GameState.credits, start)
	_play(clock)
	clock.tick(clock.seconds_left + 0.001)
	_kill(sandbox.runner)
	assert_true(sandbox.flow.is_lost())
	get_tree().paused = true
	assert_true(sandbox.flow.restart_round())
	assert_false(get_tree().paused)
	assert_eq(GameState.credits, start - 1, "Reiniciar una ronda perdida cobra igual")
	assert_true(sandbox.results.is_open(), "Y muestra el fin de ronda")
	assert_false(sandbox.flow.is_lost(), "Una vez cobrada no se cobra otra vez")


func test_closing_the_game_on_game_over_does_not_lock_the_player_out() -> void:
	GameState.credits = 0
	var sandbox: Node3D = await _match()
	assert_eq(GameState.credits, start)
	assert_true(sandbox.flow.active)


func test_domain_password_carries_the_credits_left() -> void:
	var sandbox: Node3D = await _match()
	GameState.spend_failed_round()
	assert_eq(sandbox.flow.domain_summary().password, DomainPassword.encode(2, start - 1))


func test_benches_without_a_match_never_touch_the_save() -> void:
	var sandbox: Node3D = add_child_autofree(DOMAIN.instantiate())
	await wait_physics_frames(4)
	sandbox.add_bots(7)
	sandbox.start_round(1)
	_fail(sandbox)
	assert_eq(GameState.credits, start)


func test_password_screen_types_checks_and_goes_back() -> void:
	var menu: MainMenu = add_child_autofree(MENU.instantiate())
	await wait_process_frames(2)
	assert_string_contains(menu.progress_label.text, "Créditos: %d" % start)
	menu.password_button.pressed.emit()
	var screen: PasswordScreen = menu.password
	assert_true(screen.visible)
	assert_false(menu.main.visible)
	assert_true(screen.accept_button.has_focus())
	screen.accept_button.pressed.emit()
	assert_string_contains(screen.message.text, "Faltan signos")
	for letter: String in "aaa-aaa":
		_type(screen, letter)
	assert_eq(screen.text(), "AAAAAA", "Minúsculas valen y el guion se salta")
	screen.accept_button.pressed.emit()
	assert_string_contains(screen.message.text, "no existe")
	assert_eq(GameState.credits, start, "Una clave mala no cambia nada")
	screen.fill(DomainPassword.encode(2, 7))
	screen.accept_button.pressed.emit()
	assert_string_contains(screen.message.text, "Dominio 2 abierto. Créditos: 7.")
	assert_string_contains(screen.message.text, "todavía no existe")
	screen._input(_action("ui_cancel"))
	assert_false(screen.visible)
	assert_true(menu.password_button.has_focus())
	assert_string_contains(menu.progress_label.text, "Créditos: 7")


func test_password_can_be_entered_with_a_gamepad() -> void:
	var menu: MainMenu = add_child_autofree(MENU.instantiate())
	await wait_process_frames(2)
	menu.open_password()
	var screen: PasswordScreen = menu.password
	for wanted: String in DomainPassword.encode(2, 3).replace("-", ""):
		while screen.cells[screen.cursor] != wanted:
			screen._input(_action("ui_up"))
		screen._input(_action("ui_right"))
	assert_eq(screen.cursor, 0, "Tras la última vuelve a la primera")
	screen.submit()
	assert_true(GameState.is_unlocked(2))


func _store() -> GameStateStore:
	var result := GameStateStore.new()
	result.path = FILE
	add_child_autofree(result)
	return result


func _write(text: String) -> void:
	var file: FileAccess = FileAccess.open(FILE, FileAccess.WRITE)
	file.store_string(text)


func _clean() -> void:
	for suffix: String in ["", GameStateStore.BACKUP_SUFFIX, GameStateStore.TEMP_SUFFIX]:
		if FileAccess.file_exists(FILE + suffix):
			DirAccess.remove_absolute(FILE + suffix)


func _match() -> Node3D:
	MatchSetup.request(&"chikchi")
	var sandbox: Node3D = add_child_autofree(DOMAIN.instantiate())
	await wait_physics_frames(4)
	return sandbox


func _play(clock: RoundManager) -> void:
	clock.tick(Balance.get_f("round.intro_s") + Balance.get_f("round.countdown_s") + 0.001)
	assert_eq(clock.state, RoundManager.State.PLAYING)


func _kill(victim: Runner) -> void:
	var hit := DamageInfo.new()
	hit.type = Enums.DamageType.PURGE
	hit.weapon_id = &"purge"
	hit.amount = victim.health.current
	victim.health.apply(hit)
	assert_true(victim.health.destroyed)


func _fail(sandbox: Node3D) -> void:
	var clock: RoundManager = sandbox.get_node("RoundManager")
	_play(clock)
	_kill(sandbox.runner)
	assert_true(clock.finish({"reason": "all_resolved"}))


func _action(name: String) -> InputEventAction:
	var event := InputEventAction.new()
	event.action = name
	event.pressed = true
	return event


func _type(screen: PasswordScreen, letter: String) -> void:
	var key := InputEventKey.new()
	key.unicode = letter.unicode_at(0)
	key.pressed = true
	screen._input(key)
