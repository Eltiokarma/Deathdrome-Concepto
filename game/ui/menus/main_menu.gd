class_name MainMenu
extends Control
## Menú principal (PUR-063, primera parte): Jugar → selección de Runner → Dominio 1 con bots,
## y las dos prácticas. Solo deja un encargo en MatchSetup y cambia de escena.
## Argumentos de revisión: --menu-preview=select (abre la selección y recorre los Runners) y
## --menu-preview=play (encarga la partida sin tocar nada).

const DOMAIN_SCENE := "res://levels/domain_01/penal_altiplano_sandbox.tscn"
const DRIVING_SCENE := "res://levels/_test/driving_sandbox.tscn"
const WEAPONS_SCENE := "res://levels/_test/weapons_sandbox.tscn"
const PREVIEW_STEP_S := 1.5

var buttons: Array[Button] = []
var play_button: Button
var quit_button: Button
var main: Control
var select: RunnerSelect
var _preview_left: float = PREVIEW_STEP_S
var _previewing: bool = false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	get_tree().paused = false
	var background := ColorRect.new()
	background.color = MenuStyle.BACKGROUND
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	_build_main()
	select = RunnerSelect.new()
	select.name = "RunnerSelect"
	add_child(select)
	select.hide()
	select.confirmed.connect(start_match)
	select.cancelled.connect(close_runner_select)
	play_button.grab_focus()
	for arg: String in OS.get_cmdline_user_args():
		if arg == "--menu-preview=select":
			open_runner_select()
			_previewing = true
		elif arg == "--menu-preview=play":
			start_match.call_deferred(Balance.runner_ids()[2])


func _process(delta: float) -> void:
	if not _previewing:
		return
	_preview_left -= delta
	if _preview_left <= 0.0:
		_preview_left = PREVIEW_STEP_S
		select.step(1)


func _unhandled_input(event: InputEvent) -> void:
	# Cancelar en el menú principal no cierra el juego: lleva el foco a «Salir».
	if main.visible and event.is_action_pressed("ui_cancel"):
		quit_button.grab_focus()
		accept_event()


func open_runner_select() -> void:
	main.hide()
	select.open(MatchSetup.runner_id)


func close_runner_select() -> void:
	select.hide()
	main.show()
	play_button.grab_focus()


func start_match(runner_id: StringName) -> void:
	MatchSetup.request(runner_id)
	go_to(DOMAIN_SCENE)


func go_to(scene_path: String) -> void:
	get_tree().change_scene_to_file(scene_path)


func _build_main() -> void:
	main = Control.new()
	main.name = "Main"
	main.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(main)
	var column := VBoxContainer.new()
	column.position = Vector2(110, 70)
	column.custom_minimum_size = Vector2(620, 0)
	column.add_theme_constant_override("separation", 14)
	main.add_child(column)
	column.add_child(MenuStyle.label("PURGA", MenuStyle.TITLE_SIZE, MenuStyle.ACCENT))
	column.add_child(MenuStyle.label("COMBATE VEHICULAR DE ARENA · PROTOTIPO",
			MenuStyle.BUTTON_SIZE, MenuStyle.DIM))
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 34)
	column.add_child(gap)
	play_button = _option(column, "Jugar · Dominio 1: Penal Altiplano", open_runner_select)
	_option(column, "Práctica de conducción", go_to.bind(DRIVING_SCENE))
	_option(column, "Práctica de armas", go_to.bind(WEAPONS_SCENE))
	quit_button = _option(column, "Salir", func() -> void: get_tree().quit())
	buttons[0].focus_neighbor_top = buttons[0].get_path_to(buttons[-1])
	buttons[-1].focus_neighbor_bottom = buttons[-1].get_path_to(buttons[0])
	var hint: Label = MenuStyle.label(
			"↑ ↓ / cruceta: elegir   ·   Enter / A: aceptar   ·   Ratón: clic",
			MenuStyle.HINT_SIZE, MenuStyle.DIM)
	hint.position = Vector2(110, 660)
	main.add_child(hint)


func _option(parent: Container, text: String, action: Callable) -> Button:
	var button: Button = MenuStyle.button(text)
	button.pressed.connect(action)
	parent.add_child(button)
	buttons.append(button)
	return button
