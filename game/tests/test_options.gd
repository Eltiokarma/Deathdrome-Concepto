extends GutTest
## PUR-063: ajustes del usuario (UserSettings) y pantalla de opciones, desde el menú
## principal y desde la pausa. Todo va contra un archivo temporal y con la ventana
## simulada; al terminar, el autoload vuelve a leer el archivo real y lo aplica.

const MENU := preload("res://ui/menus/main_menu.tscn")
const DOMAIN := preload("res://levels/domain_01/penal_altiplano_sandbox.tscn")
const TEMP_PATH := "user://test_options_settings.json"
const KEYS := preload("res://autoload/user_settings.gd")

var window_requests: Array[bool] = []
var _real_applier: Callable
## Archivo de ajustes con el que corre la tanda de pruebas (tests/support).
var _suite_path: String


func before_each() -> void:
	MatchSetup.clear()
	window_requests.clear()
	_real_applier = UserSettings.window_mode_applier
	UserSettings.window_mode_applier = func(on: bool) -> void: window_requests.append(on)
	_suite_path = UserSettings.path
	UserSettings.path = TEMP_PATH
	_remove_temp()
	UserSettings.reset()
	UserSettings.apply()
	window_requests.clear()


func after_each() -> void:
	MatchSetup.clear()
	get_tree().paused = false
	_remove_temp()
	UserSettings.window_mode_applier = _real_applier
	UserSettings.path = _suite_path
	UserSettings.load_from_disk()
	UserSettings.apply()


func _remove_temp() -> void:
	if FileAccess.file_exists(TEMP_PATH):
		DirAccess.remove_absolute(TEMP_PATH)


func _write(text: String) -> void:
	var file: FileAccess = FileAccess.open(TEMP_PATH, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _bus_db(bus: StringName) -> float:
	return AudioServer.get_bus_volume_db(AudioServer.get_bus_index(bus))


func _press(action: String) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	Input.parse_input_event(event)
	await wait_process_frames(2)
	var release := InputEventAction.new()
	release.action = action
	Input.parse_input_event(release)
	await wait_process_frames(1)


func _press_escape() -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_ESCAPE
		event.physical_keycode = KEY_ESCAPE
		event.pressed = pressed
		Input.parse_input_event(event)
		await wait_process_frames(2)


func _fresh_store() -> UserSettingsStore:
	var store: UserSettingsStore = autofree(UserSettingsStore.new())
	store.path = TEMP_PATH
	store.window_mode_applier = func(on: bool) -> void: window_requests.append(on)
	return store


# --- Ajustes -------------------------------------------------------------------------------

func test_autoload_exists_and_defaults_are_sane() -> void:
	assert_true(ProjectSettings.has_setting("autoload/UserSettings"))
	assert_eq(UserSettingsStore.DEFAULT_PATH, "user://settings.json")
	var store: UserSettingsStore = _fresh_store()
	assert_eq(store.volume(KEYS.MASTER_VOLUME), 100)
	assert_eq(store.volume(KEYS.SFX_VOLUME), 100)
	assert_eq(store.volume(KEYS.MUSIC_VOLUME), 100)
	assert_false(store.flag(KEYS.FULLSCREEN))
	assert_eq(store.flag(KEYS.MERCY_ASSIST), Balance.get_b("ai.mercy_assist_enabled"))
	assert_false(store.load_from_disk(), "Sin archivo no hay nada que leer")
	assert_eq(store.volume(KEYS.MASTER_VOLUME), 100, "Y quedan los valores por defecto")
	assert_false(FileAccess.file_exists(TEMP_PATH), "Leer no crea el archivo")


func test_save_and_reload_round_trip() -> void:
	var store: UserSettingsStore = _fresh_store()
	store.set_value(KEYS.MASTER_VOLUME, 35)
	store.set_value(KEYS.MUSIC_VOLUME, 0)
	store.set_value(KEYS.FULLSCREEN, true)
	store.set_value(KEYS.MERCY_ASSIST, false)
	assert_true(FileAccess.file_exists(TEMP_PATH), "Cambiar un ajuste lo guarda")
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TEMP_PATH))
	assert_eq(int(saved.version), UserSettingsStore.SCHEMA_VERSION, "Esquema versionado")
	var other: UserSettingsStore = _fresh_store()
	assert_true(other.load_from_disk())
	assert_eq(other.volume(KEYS.MASTER_VOLUME), 35)
	assert_eq(other.volume(KEYS.SFX_VOLUME), 100, "Lo no tocado sigue por defecto")
	assert_eq(other.volume(KEYS.MUSIC_VOLUME), 0)
	assert_true(other.flag(KEYS.FULLSCREEN))
	assert_false(other.flag(KEYS.MERCY_ASSIST))


func test_corrupt_or_foreign_files_fall_back_to_defaults() -> void:
	var broken: Array[String] = [
		"", "{ esto no es json", "[1, 2, 3]", "\"texto\"",
		"{\"master_volume\": 10}",
		"{\"version\": 2, \"master_volume\": 10, \"fullscreen\": true}",
		"{\"version\": \"1\", \"master_volume\": 10}",
	]
	for text: String in broken:
		_write(text)
		var store: UserSettingsStore = _fresh_store()
		store.set_value(KEYS.MASTER_VOLUME, 55)
		_write(text)
		assert_false(store.load_from_disk(), "Se rechaza: %s" % text)
		assert_eq(store.volume(KEYS.MASTER_VOLUME), 100, "Por defecto tras: %s" % text)
		assert_false(store.flag(KEYS.FULLSCREEN))
	assert_engine_error_count(0)


func test_bad_values_keep_their_default_and_volumes_are_clamped() -> void:
	_write("{\"version\": 1, \"master_volume\": \"alto\", \"sfx_volume\": 250,"
			+ " \"music_volume\": -4, \"fullscreen\": 1, \"mercy_assist\": false,"
			+ " \"desconocido\": 7}")
	var store: UserSettingsStore = _fresh_store()
	assert_true(store.load_from_disk())
	assert_eq(store.volume(KEYS.MASTER_VOLUME), 100, "Texto donde va un número")
	assert_eq(store.volume(KEYS.SFX_VOLUME), 100, "Recortado por arriba")
	assert_eq(store.volume(KEYS.MUSIC_VOLUME), 0, "Recortado por abajo")
	assert_false(store.flag(KEYS.FULLSCREEN), "Un número no es un interruptor")
	assert_false(store.flag(KEYS.MERCY_ASSIST))
	store.set_value(KEYS.MASTER_VOLUME, 180)
	assert_eq(store.volume(KEYS.MASTER_VOLUME), 100)
	store.set_value(KEYS.FULLSCREEN, "sí")
	assert_false(store.flag(KEYS.FULLSCREEN))
	store.set_value(&"no_existe", 3)
	assert_eq(window_requests.size(), 0, "Nada inválido llega a la ventana")


func test_volume_reaches_the_right_buses() -> void:
	watch_signals(UserSettings)
	UserSettings.set_value(KEYS.SFX_VOLUME, 50)
	var half: float = UserSettingsStore.volume_db(50)
	assert_almost_eq(half, -12.04, 0.01, "Curva cuadrática: 50 % ≈ -12 dB")
	for bus: StringName in [AudioDirector.BUS_SFX, AudioDirector.BUS_WARNINGS,
			AudioDirector.BUS_UI]:
		assert_almost_eq(_bus_db(bus), half, 0.001, "Efectos mueve %s" % bus)
	assert_almost_eq(_bus_db(AudioDirector.BUS_MUSIC), 0.0, 0.001, "La música no se toca")
	assert_almost_eq(_bus_db(&"Master"), 0.0, 0.001, "Ni el general")
	assert_signal_emitted_with_parameters(UserSettings, "changed", [KEYS.SFX_VOLUME])
	UserSettings.set_value(KEYS.MUSIC_VOLUME, 20)
	assert_almost_eq(_bus_db(AudioDirector.BUS_MUSIC), UserSettingsStore.volume_db(20), 0.001)
	assert_almost_eq(_bus_db(AudioDirector.BUS_SFX), half, 0.001)
	UserSettings.set_value(KEYS.MASTER_VOLUME, 0)
	var master: int = AudioServer.get_bus_index(&"Master")
	assert_true(AudioServer.is_bus_mute(master), "A cero, el bus queda en silencio")
	UserSettings.set_value(KEYS.MASTER_VOLUME, 100)
	assert_false(AudioServer.is_bus_mute(master))
	assert_almost_eq(_bus_db(&"Master"), 0.0, 0.001, "100 % es la mezcla de siempre")


func test_existing_audio_plays_on_buses_the_settings_control() -> void:
	var covered: Array[StringName] = []
	for buses: Array in UserSettingsStore.VOLUME_BUSES.values():
		covered.append_array(buses)
	for bus: StringName in AudioDirector.BUSES:
		assert_has(covered, bus, "El bus %s tiene volumen en opciones" % bus)
		var index: int = AudioServer.get_bus_index(bus)
		assert_true(index > 0, "El bus %s existe" % bus)
		assert_eq(AudioServer.get_bus_send(index), &"Master", "%s sale por el general" % bus)
	assert_eq(GameAudio.music.bus, AudioDirector.BUS_MUSIC)
	var voice: AudioStreamPlayer = GameAudio.play_ui(SfxSynth.COUNTDOWN_BEEP)
	assert_eq(voice.bus, AudioDirector.BUS_UI)


func test_fullscreen_asks_for_the_right_window_mode() -> void:
	UserSettings.set_value(KEYS.FULLSCREEN, true)
	UserSettings.set_value(KEYS.FULLSCREEN, true)
	UserSettings.set_value(KEYS.FULLSCREEN, false)
	assert_eq(window_requests, [true, false] as Array[bool], "Un pedido por cambio real")
	var full := DisplayServer.WINDOW_MODE_FULLSCREEN
	var exclusive := DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	var windowed := DisplayServer.WINDOW_MODE_WINDOWED
	var maximized := DisplayServer.WINDOW_MODE_MAXIMIZED
	assert_eq(UserSettingsStore.window_mode_for(true, windowed), full)
	assert_eq(UserSettingsStore.window_mode_for(true, maximized), full)
	assert_eq(UserSettingsStore.window_mode_for(true, exclusive), exclusive)
	assert_eq(UserSettingsStore.window_mode_for(false, full), windowed)
	assert_eq(UserSettingsStore.window_mode_for(false, exclusive), windowed)
	assert_eq(UserSettingsStore.window_mode_for(false, maximized), maximized,
			"Una ventana maximizada no se encoge")
	assert_eq(UserSettingsStore.window_mode_for(false, windowed), windowed)


func test_settings_apply_at_startup() -> void:
	_write("{\"version\": 1, \"master_volume\": 40, \"fullscreen\": true}")
	var store: UserSettingsStore = _fresh_store()
	add_child_autofree(store)
	assert_almost_eq(_bus_db(&"Master"), UserSettingsStore.volume_db(40), 0.001,
			"Al entrar en el árbol lee el archivo y lo aplica")
	assert_eq(window_requests, [true] as Array[bool])


func test_mercy_switch_reaches_the_director_of_a_new_match() -> void:
	UserSettings.set_value(KEYS.MERCY_ASSIST, false)
	MatchSetup.request(&"chikchi")
	var sandbox: Node3D = add_child_autofree(DOMAIN.instantiate())
	await wait_physics_frames(4)
	var director: BotDirector = sandbox.director
	assert_false(director.mercy_assist_enabled, "La partida nueva nace sin ayuda")
	UserSettings.set_value(KEYS.MERCY_ASSIST, true)
	assert_true(director.mercy_assist_enabled, "Y a media partida obedece al cambio")
	UserSettings.set_value(KEYS.MASTER_VOLUME, 90)
	assert_true(director.mercy_assist_enabled)


# --- Pantalla desde el menú principal ---------------------------------------------------------

func test_options_open_from_main_menu_and_back_restores_focus() -> void:
	var menu: MainMenu = add_child_autofree(MENU.instantiate())
	await wait_process_frames(2)
	assert_false(menu.options.visible)
	menu.options_button.grab_focus()
	await _press("ui_accept")
	assert_true(menu.options.visible, "Aceptar en «Opciones» abre la pantalla")
	assert_false(menu.main.visible)
	var rows: Array[OptionRow] = menu.options.rows
	assert_eq(rows.size(), 8)
	assert_true(rows[0].has_focus(), "El foco inicial cae en la primera fila")
	assert_eq(rows[0].key, KEYS.MASTER_VOLUME)
	await _press("ui_cancel")
	assert_false(menu.options.visible, "Cancelar cierra")
	assert_true(menu.main.visible)
	assert_true(menu.options_button.has_focus(), "El foco vuelve a «Opciones»")
	await _press("ui_accept")
	menu.options.back_button.pressed.emit()
	assert_false(menu.options.visible, "«Volver» cierra")
	assert_true(menu.options_button.has_focus())


func test_rows_navigate_and_change_values_with_actions() -> void:
	var menu: MainMenu = add_child_autofree(MENU.instantiate())
	await wait_process_frames(2)
	menu.open_options()
	var screen: OptionsScreen = menu.options
	var rows: Array[OptionRow] = screen.rows
	assert_eq(rows[0].value_text(), "100 %")
	await _press("ui_left")
	assert_eq(UserSettings.volume(KEYS.MASTER_VOLUME), 95, "Izquierda baja un paso")
	assert_eq(rows[0].value_label.text, "95 %")
	assert_eq(rows[0].bar.value, 95.0)
	assert_true(rows[0].has_focus(), "Izquierda no mueve el foco")
	await _press("ui_right")
	await _press("ui_right")
	assert_eq(UserSettings.volume(KEYS.MASTER_VOLUME), 100, "Derecha sube y se detiene en 100")
	assert_eq(screen.help_label.text, rows[0].help)
	await _press("ui_down")
	assert_true(rows[1].has_focus(), "Abajo cambia de fila")
	assert_eq(screen.help_label.text, rows[1].help)
	await _press("ui_left")
	assert_eq(UserSettings.volume(KEYS.SFX_VOLUME), 95)
	assert_eq(UserSettings.volume(KEYS.MASTER_VOLUME), 100, "Solo cambia la fila con foco")
	await _press("ui_down")
	await _press("ui_down")
	assert_true(rows[3].has_focus())
	assert_eq(rows[3].key, KEYS.FULLSCREEN)
	assert_eq(rows[3].value_label.text, "Desactivada")
	await _press("ui_right")
	assert_eq(rows[3].value_label.text, "Activada", "El estado se lee en texto")
	assert_eq(window_requests, [true] as Array[bool])
	await _press("ui_accept")
	assert_eq(rows[3].value_label.text, "Desactivada", "Aceptar también alterna")
	await _press("ui_down")
	await _press("ui_down")
	assert_eq(rows[5].key, KEYS.DETAILED_TEXTURES)
	await _press("ui_down")
	var before: bool = UserSettings.flag(KEYS.MERCY_ASSIST)
	await _press("ui_left")
	assert_eq(UserSettings.flag(KEYS.MERCY_ASSIST), not before)
	await _press("ui_down")
	assert_eq(rows[7].value_label.text, "Español")
	await _press("ui_down")
	assert_true(screen.back_button.has_focus(), "Tras la última fila viene «Volver»")
	await _press("ui_down")
	assert_true(rows[0].has_focus(), "Y da la vuelta")
	await _press("ui_up")
	assert_true(screen.back_button.has_focus())
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TEMP_PATH))
	assert_eq(int(saved.sfx_volume), 95, "Lo cambiado en pantalla quedó guardado")


func test_mouse_arrows_and_bar_change_the_value() -> void:
	var menu: MainMenu = add_child_autofree(MENU.instantiate())
	await wait_process_frames(2)
	menu.open_options()
	var row: OptionRow = menu.options.rows[2]
	var arrows: Array[Node] = row.find_children("*", "Button", true, false)
	assert_eq(arrows.size(), 2)
	(arrows[0] as Button).pressed.emit()
	assert_eq(UserSettings.volume(KEYS.MUSIC_VOLUME), 95)
	assert_true(row.has_focus(), "El clic lleva el foco a la fila")
	(arrows[1] as Button).pressed.emit()
	assert_eq(UserSettings.volume(KEYS.MUSIC_VOLUME), 100)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = Vector2(row.bar.size.x * 0.41, 4.0)
	row.bar.gui_input.emit(click)
	assert_eq(UserSettings.volume(KEYS.MUSIC_VOLUME), 40, "Clic en la barra, al paso cercano")
	assert_eq(row.value_label.text, "40 %")


func test_value_column_has_fixed_width_and_readable_contrast() -> void:
	var menu: MainMenu = add_child_autofree(MENU.instantiate())
	await wait_process_frames(2)
	menu.open_options()
	await wait_process_frames(2)
	var rows: Array[OptionRow] = menu.options.rows
	var right_edge: float = rows[0].value_label.get_global_rect().end.x
	var width: float = rows[0].value_label.size.x
	UserSettings.set_value(KEYS.MASTER_VOLUME, 5)
	rows[0].refresh()
	await wait_process_frames(2)
	assert_eq(rows[0].value_label.size.x, width, "«5 %» ocupa lo mismo que «100 %»")
	for row: OptionRow in rows:
		row.grab_focus()
		await wait_process_frames(2)
		assert_eq(menu.options.column.size.x, OptionsScreen.CONTENT_WIDTH,
				"La ayuda de «%s» no ensancha la columna" % row.title_label.text)
		assert_eq(menu.options.help_label.get_line_count(), 1, "Y cabe en una línea")
		assert_eq(row.title_label.get_global_rect().position.x,
				rows[0].title_label.get_global_rect().position.x, "Etiquetas alineadas")
		assert_eq(row.value_label.get_global_rect().end.x, right_edge, "Valores alineados")
		assert_eq(row.size.y, rows[0].size.y, "Mismo ritmo en todas las filas")
		assert_true(row.value_label.get_minimum_size().x <= row.value_label.size.x)
	for pair: Array in [[MenuStyle.TEXT, MenuStyle.PANEL], [MenuStyle.ACCENT, MenuStyle.PANEL],
			[MenuStyle.DIM, MenuStyle.BACKGROUND], [MenuStyle.DIM, MenuStyle.PANEL],
			[MenuStyle.TEXT, MenuStyle.BACKGROUND]]:
		assert_gt(_contrast(pair[0], pair[1]), 4.5, "Contraste %s" % [pair])


func _contrast(a: Color, b: Color) -> float:
	var la: float = _luminance(a)
	var lb: float = _luminance(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


func _luminance(color: Color) -> float:
	var linear: Color = color.srgb_to_linear()
	return 0.2126 * linear.r + 0.7152 * linear.g + 0.0722 * linear.b


func test_changing_volume_gives_audible_reference() -> void:
	var menu: MainMenu = add_child_autofree(MENU.instantiate())
	await wait_process_frames(2)
	menu.open_options()
	var born: Array[StringName] = []
	var listen: Callable = func(node: Node) -> void:
		if node is AudioStreamPlayer:
			born.append((node as AudioStreamPlayer).bus)
	GameAudio.child_entered_tree.connect(listen)
	await _press("ui_left")
	await _press("ui_down")
	await _press("ui_down")
	await _press("ui_left")
	GameAudio.child_entered_tree.disconnect(listen)
	assert_eq(born, [AudioDirector.BUS_UI] as Array[StringName],
			"Cambiar el volumen general suena por el bus UI; el de música no pita")


# --- Pantalla desde la pausa ------------------------------------------------------------------

func test_options_open_from_pause_with_the_tree_paused() -> void:
	MatchSetup.request(&"chikchi")
	var sandbox: Node3D = add_child_autofree(DOMAIN.instantiate())
	await wait_physics_frames(4)
	var pause: PauseMenu = sandbox.get_node("PauseMenu")
	get_tree().paused = true
	await wait_process_frames(2)
	assert_true(pause.panel.visible)
	assert_false(pause.options.visible)
	pause.options_button.grab_focus()
	await _press("ui_accept")
	assert_true(pause.options.visible, "«Opciones» abre la pantalla sobre la pausa")
	assert_false(pause.panel.visible, "Y oculta el panel de pausa")
	assert_true(get_tree().paused)
	assert_true(pause.options.rows[0].has_focus())
	await _press("ui_left")
	assert_eq(UserSettings.volume(KEYS.MASTER_VOLUME), 95, "Funciona con el árbol en pausa")
	assert_almost_eq(_bus_db(&"Master"), UserSettingsStore.volume_db(95), 0.001)
	await _press("ui_down")
	assert_true(pause.options.rows[1].has_focus())
	# Esc es a la vez `ui_cancel` y la acción `pause` de la escena: solo debe volver.
	await _press_escape()
	assert_false(pause.options.visible, "Esc cierra las opciones")
	assert_true(get_tree().paused, "Sin reanudar la partida")
	assert_true(pause.panel.visible, "Vuelve el panel de pausa")
	assert_true(pause.options_button.has_focus(), "Con el foco en «Opciones»")
	await _press_escape()
	assert_false(get_tree().paused, "Un segundo Esc ya sí reanuda")
	await wait_process_frames(2)
	assert_false(pause.panel.visible)


func test_resuming_with_options_open_closes_them() -> void:
	MatchSetup.request(&"chikchi")
	var sandbox: Node3D = add_child_autofree(DOMAIN.instantiate())
	await wait_physics_frames(4)
	var pause: PauseMenu = sandbox.get_node("PauseMenu")
	get_tree().paused = true
	await wait_process_frames(2)
	pause.open_options()
	get_tree().paused = false
	await wait_process_frames(2)
	assert_false(pause.options.visible, "Reanudar (Start) cierra también las opciones")
	assert_false(pause.panel.visible)
	assert_null(get_viewport().gui_get_focus_owner(), "Sin foco colgando sobre la partida")
	get_tree().paused = true
	await wait_process_frames(2)
	assert_true(pause.panel.visible, "La pausa siguiente abre el panel, no las opciones")
	assert_true(pause.resume_button.has_focus())
