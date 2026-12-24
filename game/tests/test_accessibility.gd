extends GutTest
## PUR-066: opciones de accesibilidad de docs/05 §5.

const DOMAIN := preload("res://levels/domain_01/penal_altiplano_sandbox.tscn")
const MENU := preload("res://ui/menus/main_menu.tscn")
const KEYS := preload("res://autoload/user_settings.gd")

var sandbox: Node3D


func before_each() -> void:
	MatchSetup.clear()
	GameState.reset()
	UserSettings.reset()


func after_each() -> void:
	MatchSetup.clear()
	UserSettings.reset()
	UserSettings.save()
	get_tree().paused = false


func _match() -> void:
	MatchSetup.request(&"chikchi")
	sandbox = add_child_autofree(DOMAIN.instantiate())
	await wait_physics_frames(4)
	var clock: RoundManager = sandbox.get_node("RoundManager")
	clock.tick(Balance.get_f("round.intro_s") + Balance.get_f("round.countdown_s") + 0.001)
	await wait_physics_frames(2)


func test_hud_scale_is_clamped_to_the_documented_range() -> void:
	for pair: Array in [[10, 75], [120, 120], [900, 150]]:
		UserSettings.set_value(KEYS.HUD_SCALE, pair[0])
		assert_eq(UserSettings.volume(KEYS.HUD_SCALE), pair[1])
	UserSettings.set_value(KEYS.HUD_SCALE, "grande")
	assert_eq(UserSettings.volume(KEYS.HUD_SCALE), 150)


func test_hud_groups_fit_the_screen_without_overlap_at_every_scale() -> void:
	await _match()
	var hud: MatchHud = sandbox.get_node("MatchHud")
	var radar: Radar = sandbox.get_node("UI/Radar")
	var groups: Array[Control] = [hud.board, hud.feed, hud.player_hud.round_panel,
			hud.player_hud.vitals, hud.player_hud.slots, radar]
	var natural: float = radar.size.x
	for percent: int in range(KEYS.HUD_SCALE_MIN, KEYS.HUD_SCALE_MAX + 1, 5):
		UserSettings.set_value(KEYS.HUD_SCALE, percent)
		await wait_process_frames(1)
		var screen: Rect2 = get_viewport().get_visible_rect()
		assert_almost_eq(radar.get_global_rect().size.x, natural * percent / 100.0, 0.5)
		for index: int in range(groups.size()):
			var rect: Rect2 = _drawn(groups[index], hud)
			assert_true(screen.grow(0.5).encloses(rect),
					"%s cabe al %d %%: %s" % [groups[index].name, percent, rect])
			for other: int in range(index):
				assert_false(rect.grow(-0.5).intersects(_drawn(groups[other], hud)),
						"%s y %s al %d %%" % [groups[index].name, groups[other].name, percent])


## Rectángulo que de verdad se pinta: el registro reserva margen bajo la última línea.
func _drawn(control: Control, hud: MatchHud) -> Rect2:
	var rect: Rect2 = control.get_global_rect()
	if control == hud.feed:
		rect.size.y -= KillFeed.PADDING_PX * 2.0 * control.scale.y
	return rect


func test_blinking_can_be_turned_off_everywhere() -> void:
	assert_lt(HudDraw.blink_alpha(0.25), 1.0)
	UserSettings.set_value(KEYS.BLINK, false)
	for step: int in range(40):
		assert_eq(HudDraw.blink_alpha(step * 0.05), 1.0)
	await _match()
	var messages: CenterMessages = sandbox.get_node("MatchHud").messages
	var rival: Runner = sandbox.director.bots[0]
	rival.missile_lock.target = sandbox.runner
	EventBus.lock_started.emit(rival, sandbox.runner, &"missile")
	for _step: int in range(12):
		messages.advance(0.05)
		assert_eq(messages._alert.modulate.a, 1.0, "El aviso de fijación queda fijo")


func test_every_runner_has_its_own_letter() -> void:
	var seen: Dictionary = {}
	for id: StringName in Balance.runner_ids():
		seen[Balance.runner(id).display_name.left(1).to_upper()] = true
	assert_eq(seen.size(), Balance.runner_ids().size())


func test_letters_mark_rivals_only_when_asked_and_never_the_hidden() -> void:
	await _match()
	var rival: Runner = sandbox.director.bots[0]
	assert_null(rival.get_node_or_null(RunnerLetters.LABEL_NAME), "Apagado no crea nada")
	UserSettings.set_value(KEYS.RUNNER_LETTERS, true)
	var letters: RunnerLetters = sandbox.get_node("MatchHud").letters
	letters.refresh()
	var label: Label3D = rival.get_node(RunnerLetters.LABEL_NAME)
	assert_true(label.visible)
	assert_eq(label.text, RunnerLetters.letter_of(rival))
	assert_false(label.no_depth_test, "No se ve a través de las paredes")
	assert_null(sandbox.runner.get_node_or_null(RunnerLetters.LABEL_NAME))
	rival.health.cloaked = true
	letters.refresh()
	assert_false(label.visible, "No delata a un camuflado")
	rival.health.cloaked = false
	UserSettings.set_value(KEYS.RUNNER_LETTERS, false)
	letters.refresh()
	assert_false(label.visible)
	var radar: Radar = sandbox.get_node("UI/Radar")
	for blip: Dictionary in radar.blips():
		if blip.kind == Radar.Kind.RUNNER:
			assert_eq(blip.letter.length(), 1)


func test_subtitles_write_what_sounds_and_expire() -> void:
	await _match()
	var subtitles: SoundSubtitles = sandbox.get_node("MatchHud").subtitles
	subtitles.advance(10.0)
	GameAudio.play_ui(SfxSynth.PURGE_SIREN, AudioDirector.BUS_WARNINGS)
	assert_eq(subtitles.lines(), [] as Array[String], "Apagados de fábrica")
	UserSettings.set_value(KEYS.SUBTITLES, true)
	GameAudio.play_ui(SfxSynth.PURGE_SIREN, AudioDirector.BUS_WARNINGS)
	GameAudio.play_ui(SfxSynth.LOCK_WARNING, AudioDirector.BUS_WARNINGS)
	GameAudio.play_ui(SfxSynth.LOCK_WARNING, AudioDirector.BUS_WARNINGS)
	assert_eq(subtitles.lines().size(), 2, "Un aviso repetido no apila líneas")
	assert_true(subtitles.label.visible)
	subtitles.advance(SoundSubtitles.HOLD_S + 0.1)
	assert_false(subtitles.label.visible)


func test_access_page_opens_changes_and_returns() -> void:
	var menu: MainMenu = add_child_autofree(MENU.instantiate())
	await wait_process_frames(2)
	menu.open_options()
	menu.options.access_button.pressed.emit()
	var page: OptionsScreen = menu.options.access
	assert_true(page.is_shown())
	assert_false(menu.options.column.visible, "Debajo no queda nada que reciba el foco")
	assert_true(page.rows[0].has_focus())
	page.rows[0].step(1)
	assert_eq(UserSettings.volume(KEYS.HUD_SCALE), 105)
	assert_eq(page.rows[0].bar.value, 105.0)
	await wait_process_frames(2)
	for row: OptionRow in page.rows:
		row.grab_focus()
		await wait_process_frames(2)
		assert_eq(page.help_label.get_line_count(), 1, "La ayuda cabe en una línea")
		assert_eq(page.column.size.x, OptionsScreen.CONTENT_WIDTH)
	var cancel := InputEventAction.new()
	cancel.action = "ui_cancel"
	cancel.pressed = true
	Input.parse_input_event(cancel)
	await wait_process_frames(2)
	assert_false(page.visible)
	assert_true(menu.options.is_shown(), "Un Esc vuelve a opciones, no al menú")
	assert_true(menu.options.access_button.has_focus())
