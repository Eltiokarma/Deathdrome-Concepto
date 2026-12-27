extends GutTest
## PUR-066: remapeo de controles, desde el InputMap hasta la pantalla.

const MENU := preload("res://ui/menus/main_menu.tscn")
const KEYBOARD := ControlBindings.Device.KEYBOARD
const PAD := ControlBindings.Device.PAD

var controls: ControlsScreen


func before_each() -> void:
	UserSettings.reset()
	UserSettings.apply()


func after_each() -> void:
	UserSettings.reset()
	UserSettings.apply()
	UserSettings.save()


func test_project_defaults_survive_the_round_trip() -> void:
	var before: Dictionary = {}
	for action: StringName in ControlBindings.ACTIONS:
		before[action] = ProjectSettings.get_setting("input/%s" % action).events.size()
	ControlBindings.apply({})
	for action: StringName in ControlBindings.ACTIONS:
		assert_eq(InputMap.action_get_events(action).size(), before[action], action)
	assert_eq(ControlBindings.label(&"laser"), "J / Clic izq.")
	assert_eq(ControlBindings.label(&"accelerate", PAD), "RT")
	assert_eq(ControlBindings.label(&"steer_left", PAD), "Stick izq. ←")


func test_a_new_key_replaces_the_old_and_reaches_the_game() -> void:
	_bind(&"accelerate", "key:%d" % KEY_UP)
	assert_true(_key(KEY_UP).is_action("accelerate"))
	assert_false(_key(KEY_W).is_action("accelerate"))
	assert_eq(ControlBindings.label(&"accelerate", PAD), "RT", "El mando no se toca")


func test_taking_a_control_never_leaves_an_action_without_one() -> void:
	_bind(&"jump", "key:%d" % KEY_W)
	assert_eq(ControlBindings.label(&"jump"), "W")
	assert_eq(ControlBindings.label(&"accelerate"), "Espacio", "Se cambian entre sí")
	_bind(&"jump", "key:%d" % KEY_J)
	assert_eq(ControlBindings.label(&"laser"), "Clic izq.", "Al láser le queda el ratón")
	for action: StringName in ControlBindings.ACTIONS:
		for device: ControlBindings.Device in [KEYBOARD, PAD]:
			if not ControlBindings.default_codes(action, device).is_empty():
				assert_false(ControlBindings.codes(action, device).is_empty(), action)


func test_pad_axes_and_buttons_can_swap() -> void:
	_bind(&"jump", "axis:5:1")
	assert_eq(ControlBindings.label(&"jump", PAD), "RT")
	assert_eq(ControlBindings.label(&"accelerate", PAD), "A")
	var weak := InputEventJoypadMotion.new()
	weak.axis = JOY_AXIS_TRIGGER_RIGHT
	weak.axis_value = 0.2
	assert_eq(ControlBindings.code_of(weak), "", "Un roce del gatillo no asigna")


func test_changes_are_saved_and_bad_ones_discarded() -> void:
	_bind(&"barrier", "key:%d" % KEY_B)
	var store: UserSettingsStore = autofree(UserSettingsStore.new())
	store.path = UserSettings.path
	assert_true(store.load_from_disk())
	assert_eq(store.get_value(UserSettingsStore.CONTROLS),
			{"barrier": {"keyboard": ["key:%d" % KEY_B]}})
	assert_eq(ControlBindings.sanitize({"jump": {"keyboard": ["key:x", "button:0", 7, "key:0"],
			"pad": []}, "volar": {"keyboard": ["key:65"]}, "laser": 3}), {})
	assert_null(ControlBindings.sanitize("nada"))


func test_screen_captures_cancels_and_restores() -> void:
	await _open_screen()
	assert_true(controls.first_cell().has_focus())
	controls.capture(&"accelerate", KEYBOARD)
	await _send(_key(KEY_F5))
	assert_eq(controls.waiting, &"accelerate", "Las teclas de función no se asignan")
	await _send(_key(KEY_I))
	assert_eq(controls.waiting, &"")
	assert_eq(controls.cells[&"accelerate"][0].text, "I")
	controls.capture(&"brake", KEYBOARD)
	await _send(_key(KEY_ESCAPE))
	assert_true(controls.visible, "Esc deja de esperar sin salir de la página")
	assert_eq(controls.cells[&"brake"][0].text, "S")
	controls.capture(&"brake", KEYBOARD)
	await _send(_key(KEY_I))
	assert_string_contains(controls.message.text, "Lo usaba «Acelerar»")
	controls.capture(&"jump", PAD)
	controls._process(ControlsScreen.CAPTURE_S + 0.1)
	assert_eq(controls.waiting, &"", "Se deja de esperar sola")
	controls.reset_button.pressed.emit()
	assert_eq(controls.cells[&"accelerate"][0].text, "W")
	assert_eq(UserSettings.get_value(UserSettingsStore.CONTROLS), {})


func test_screen_fits_and_returns_to_options() -> void:
	var menu: MainMenu = await _open_screen()
	assert_lt(controls.back_button.get_global_rect().end.y, 720.0)
	for pair: Array in controls.cells.values():
		for button: Button in pair:
			assert_true(button.get_minimum_size().x <= ControlsScreen.CELL_WIDTH, button.text)
	var cancel := InputEventAction.new()
	cancel.action = "ui_cancel"
	cancel.pressed = true
	await _send(cancel)
	assert_false(controls.visible)
	assert_true(menu.options.is_shown())
	assert_true(menu.options.controls_button.has_focus())


func _open_screen() -> MainMenu:
	var menu: MainMenu = add_child_autofree(MENU.instantiate())
	await wait_process_frames(2)
	menu.open_options()
	menu.options.controls_button.pressed.emit()
	controls = menu.options.controls
	await wait_process_frames(2)
	return menu


func _bind(action: StringName, code: String) -> void:
	UserSettings.set_value(UserSettingsStore.CONTROLS, ControlBindings.rebound(
			UserSettings.get_value(UserSettingsStore.CONTROLS), action, code))


func _key(code: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = true
	return event


func _send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	await wait_process_frames(2)


func test_the_browser_never_asks_for_ctrl() -> void:
	var all: Array[String] = []
	for action: StringName in ControlBindings.ACTIONS:
		all.append_array(ControlBindings.browser_safe(
				ControlBindings.default_codes(action, ControlBindings.Device.KEYBOARD), true))
	assert_does_not_have(all, "key:%d" % KEY_CTRL)
	assert_eq(all.count("key:%d" % KEY_SHIFT), 1, "Barrera pasa a Mayús, que estaba libre")
