class_name PauseMenu
extends CanvasLayer
## Panel de pausa mínimo: «Continuar» y «Salir al menú». No pausa por su cuenta: aparece
## mientras el árbol está en pausa (cada escena sigue alternándola con la acción `pause`),
## así que no cambia el estado de la partida más que para reanudarla o abandonarla.
## Argumento de revisión: --pause-preview (pausa sola a los 3 s para capturar el panel).

const MENU_SCENE := "res://ui/menus/main_menu.tscn"
const PREVIEW_DELAY_S := 3.0

var panel: Control
var resume_button: Button
var menu_button: Button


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
	menu_button = MenuStyle.button("Salir al menú")
	menu_button.pressed.connect(quit_to_menu)
	column.add_child(menu_button)
	resume_button.focus_neighbor_top = resume_button.get_path_to(menu_button)
	menu_button.focus_neighbor_bottom = menu_button.get_path_to(resume_button)
	var hint: Label = MenuStyle.label("Esc / Start: continuar", MenuStyle.HINT_SIZE,
			MenuStyle.DIM)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(hint)
	panel.hide()
	if "--pause-preview" in OS.get_cmdline_user_args():
		get_tree().create_timer(PREVIEW_DELAY_S).timeout.connect(
				func() -> void: get_tree().paused = true)


func _process(_delta: float) -> void:
	var paused: bool = get_tree().paused
	if paused == panel.visible:
		return
	panel.visible = paused
	if paused:
		resume_button.grab_focus()
	else:
		resume_button.release_focus()
		menu_button.release_focus()


func resume() -> void:
	get_tree().paused = false


func quit_to_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(MENU_SCENE)
