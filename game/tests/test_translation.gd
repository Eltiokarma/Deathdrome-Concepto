extends GutTest
## PUR-066: textos en `locale/purga.csv`. La frase en español es la clave (idioma base) y el
## inglés, el segundo idioma. Fuera quedan los bancos de práctica, que son de desarrollo.

const DOMAIN := preload("res://levels/domain_01/penal_altiplano_sandbox.tscn")
const MENU := preload("res://ui/menus/main_menu.tscn")
const CSV := "res://locale/purga.csv"
## Constantes que no son textos: símbolos, nombres de nodo o de botón y códigos.
const NOT_TEXT := ["—", "→", "%s RECOGIDO", "keyboard", "pad", "A", "B", "X", "Y", "LB", "RB",
		"LT", "RT", "Back", "Start", "←", "↑", "↓"]
const SPANISH := "[áéíóúÁÉÍÓÚ¡¿]|(?i)\\b(de|del|el|la|los|las|una|por|con|sin|ronda|baja|bajas|"\
		+ "volver|salir|elegir|cruceta|puntaje|dominio)\\b"

## Guiones con textos en constantes: todas tienen que estar en la tabla.
var _scripts: Array[GDScript] = [HudRoundPanel, HudVitalsPanel, HudWeaponSlots, CenterMessages,
		SoundSubtitles, KillFeed, MatchBoard, MatchResultsScreen, OptionRow, OptionsScreen,
		RunnerSelect, ControlBindings]
var _keys: Dictionary = {}
var _spanish := RegEx.create_from_string(SPANISH)


func before_all() -> void:
	var file: FileAccess = FileAccess.open(CSV, FileAccess.READ)
	assert_eq(Array(file.get_csv_line()), ["es", "en"])
	while not file.eof_reached():
		var line: PackedStringArray = file.get_csv_line()
		if line.size() == 2:
			_keys[line[0]] = line[1]


func before_each() -> void:
	MatchSetup.clear()
	GameState.reset()


func after_each() -> void:
	MatchSetup.clear()
	UserSettings.reset()
	UserSettings.apply()
	UserSettings.save()
	get_tree().paused = false


func test_every_row_is_translated_with_the_same_placeholders() -> void:
	assert_gt(_keys.size(), 150)
	var holes := RegEx.create_from_string("%[-+.0-9]*[dsf]")
	for key: String in _keys:
		assert_ne(_keys[key], "", key)
		var es: Array = holes.search_all(key).map(func(m: RegExMatch) -> String: return m.get_string())
		var en: Array = holes.search_all(_keys[key]).map(
				func(m: RegExMatch) -> String: return m.get_string())
		assert_eq(en, es, "Mismos huecos y en el mismo orden: %s" % key)


func test_every_text_constant_is_in_the_table() -> void:
	for script: GDScript in _scripts:
		_check_constant(script.get_script_constant_map(), script.get_global_name())
	for id: StringName in Balance.runner_ids():
		assert_has(_keys, Balance.runner_card(id).meaning)


func test_spanish_is_the_base_and_the_choice_is_saved() -> void:
	assert_eq(UserSettings.get_value(UserSettingsStore.LANGUAGE), "es")
	assert_eq(tr("Opciones"), "Opciones")
	UserSettings.set_value(UserSettingsStore.LANGUAGE, "en")
	assert_eq(tr("Opciones"), "Options")
	assert_eq(tr("Frase sin traducir"), "Frase sin traducir", "Lo que falte sale en español")
	UserSettings.set_value(UserSettingsStore.LANGUAGE, "xx")
	assert_eq(UserSettings.get_value(UserSettingsStore.LANGUAGE), "en")
	var store: UserSettingsStore = autofree(UserSettingsStore.new())
	store.path = UserSettings.path
	store.load_from_disk()
	assert_eq(store.get_value(UserSettingsStore.LANGUAGE), "en")


func test_menus_have_no_spanish_left_in_english() -> void:
	var menu: MainMenu = add_child_autofree(MENU.instantiate())
	await wait_process_frames(2)
	menu.open_options()
	menu.options.rows[-1].step(1)
	assert_eq(UserSettings.get_value(UserSettingsStore.LANGUAGE), "en")
	menu.close_options()
	assert_eq(menu.play_button.atr(menu.play_button.text), "Play · Domain 1: Altiplano Prison")
	menu.open_runner_select()
	_check_screen(menu.main)
	_check_screen(menu.select)
	menu.open_password()
	menu.password.submit()
	_check_screen(menu.password)
	menu.password.fill(DomainPassword.encode(2, 3))
	menu.password.submit()
	menu.options.controls.open()
	_check_screen(menu.options)
	_check_screen(menu.password)
	for row: OptionRow in menu.options.rows + menu.options.access.rows:
		if row.key != UserSettingsStore.LANGUAGE:
			_check_text(row.atr(row.help), "ayuda")


func test_match_has_no_spanish_left_in_english() -> void:
	UserSettings.set_value(UserSettingsStore.LANGUAGE, "en")
	MatchSetup.request(&"chikchi")
	var sandbox: Node3D = add_child_autofree(DOMAIN.instantiate())
	await wait_physics_frames(4)
	var hud: MatchHud = sandbox.get_node("MatchHud")
	var clock: RoundManager = sandbox.get_node("RoundManager")
	_check_text(hud.messages.message_text(), "intro")
	clock.tick(20.0)
	EventBus.runner_escaped.emit(sandbox.director.bots[0], 3.0)
	var panel: HudRoundPanel = hud.player_hud.round_panel
	for text: String in [panel.caption_text(), panel.status_text(), hud.board.row_text(0),
			hud.player_hud.vitals.integrity_note(), hud.feed.lines()[0]]:
		_check_text(text, "HUD")
	assert_string_contains(panel.status_text(), "KILLS TO GO")
	clock.tick(clock.seconds_left + 0.001)
	var hit := DamageInfo.new()
	hit.type = Enums.DamageType.PURGE
	hit.weapon_id = &"purge"
	hit.amount = sandbox.runner.health.current
	sandbox.runner.health.apply(hit)
	sandbox.fast_forward.refresh()
	_check_text(sandbox.fast_forward.hint.text, "espera")
	clock.finish({"reason": "all_resolved"})
	_check_screen(sandbox.results)
	sandbox.results.show_domain(sandbox.flow.domain_summary())
	_check_screen(sandbox.results)
	get_tree().paused = true
	await wait_process_frames(2)
	_check_screen(sandbox.get_node("PauseMenu"))


func _check_constant(value: Variant, where: String) -> void:
	if value is Dictionary:
		for key: Variant in value:
			_check_constant(value[key], where)
	elif value is Array:
		for item: Variant in value:
			_check_constant(item, where)
	elif value is String and value != RunnerLetters.LABEL_NAME and value not in NOT_TEXT:
		assert_has(_keys, value, "%s: «%s» falta en la tabla" % [where, value])


## Todo texto del árbol tal como se ve, con la traducción automática de Godot aplicada.
func _check_screen(root: Node) -> void:
	for node: Node in root.find_children("*", "", true, false):
		if node is Label or node is Button:
			_check_text(node.atr(node.text), str(node.get_path()))


func _check_text(text: String, where: String) -> void:
	assert_null(_spanish.search(text.replace("vicuña", "")), "En español (%s): %s" % [where, text])
