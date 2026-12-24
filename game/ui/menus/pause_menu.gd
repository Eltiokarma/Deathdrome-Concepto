class_name PauseMenu
extends CanvasLayer
## Panel de pausa: «Continuar», «Reiniciar ronda», «Opciones» y «Salir al menú principal».
## No pausa por
## su cuenta: aparece mientras el árbol está en pausa (cada escena sigue alternándola con la
## acción `pause`), así que no cambia el estado de la partida más que para reanudarla,
## abandonarla o pedir a MatchFlow que repita la ronda. Sin `flow` (bancos sin rondas) o sin
## ronda empezada, «Reiniciar ronda» no se ofrece.
## Argumento de revisión: --pause-preview (pausa sola a los 3 s para capturar el panel).

const MENU_SCENE := "res://ui/menus/main_menu.tscn"
const PREVIEW_DELAY_S := 3.0

## Quien manda en la ronda; lo asigna la escena que tiene rondas.
var flow: MatchFlow
var panel: Control
var resume_button: Button
var restart_button: Button
var options_button: Button
var menu_button: Button
var options: OptionsScreen
var hint: Label
var _shown: bool = false


func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	panel = Control.new()
	panel.name = "Panel"
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(panel)
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.6)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.add_child(center)
	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(420, 0)
	column.add_theme_constant_override("separation", 14)
	center.add_child(column)
	var title: Label = MenuStyle.label("PAUSA", MenuStyle.HEADING_SIZE, MenuStyle.ACCENT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	resume_button = MenuStyle.button("Continuar")
	resume_button.pressed.connect(resume)
	column.add_child(resume_button)
	restart_button = MenuStyle.button("Reiniciar ronda")
	restart_button.pressed.connect(restart_round)
	column.add_child(restart_button)
	options_button = MenuStyle.button("Opciones")
	options_button.pressed.connect(open_options)
	column.add_child(options_button)
	menu_button = MenuStyle.button("Salir al menú principal")
	menu_button.pressed.connect(quit_to_menu)
	column.add_child(menu_button)
	resume_button.focus_neighbor_top = resume_button.get_path_to(menu_button)
	menu_button.focus_neighbor_bottom = menu_button.get_path_to(resume_button)
	hint = MenuStyle.label("", MenuStyle.HINT_SIZE,
			MenuStyle.DIM)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(hint)
	panel.hide()
	options = OptionsScreen.new(true)
	options.name = "Options"
	add_child(options)
	options.closed.connect(close_options)
	if "--pause-preview" in OS.get_cmdline_user_args():
		get_tree().create_timer(PREVIEW_DELAY_S).timeout.connect(
				func() -> void: get_tree().paused = true)


func _process(_delta: float) -> void:
	var paused: bool = get_tree().paused
	if paused == _shown:
		return
	_shown = paused
	panel.visible = paused
	if paused:
		_refresh_hint()
		restart_button.visible = flow != null and flow.can_restart()
		resume_button.grab_focus()
	else:
		# Reanudar con las opciones abiertas (Start) las cierra también.
		options.hide()
		var focused: Control = get_viewport().gui_get_focus_owner()
		if focused != null and is_ancestor_of(focused):
			focused.release_focus()


func open_options() -> void:
	panel.hide()
	options.open()


func close_options() -> void:
	options.hide()
	if _shown:
		_refresh_hint()
		panel.show()
		options_button.grab_focus()


## La tecla de pausa y el idioma se pueden cambiar desde las propias opciones.
func _refresh_hint() -> void:
	hint.text = tr("%s / %s: continuar") % [ControlBindings.label(&"pause"),
			ControlBindings.label(&"pause", ControlBindings.Device.PAD)]


func resume() -> void:
	get_tree().paused = false


func restart_round() -> void:
	if flow != null:
		flow.restart_round()


func quit_to_menu() -> void:
	if flow != null:
		flow.quit_to_menu()
		return
	get_tree().paused = false
	get_tree().change_scene_to_file(MENU_SCENE)
