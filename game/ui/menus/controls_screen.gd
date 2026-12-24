class_name ControlsScreen
extends Control
## Página «Controles» de las opciones: una fila por acción, con una casilla para teclado y
## ratón y otra para el mando. Aceptar en una casilla espera el control nuevo; si otra acción
## lo usaba, lo suelta y se avisa. Los cambios valen y se guardan al instante.

signal closed

const ORIGIN := Vector2(110, 18)
const ROW_HEIGHT := 32.0
const NAME_WIDTH := 300.0
const CELL_WIDTH := 330.0
const FONT_SIZE: int = 17
const TITLE_SIZE: int = 30
## Se deja de esperar sola: con solo mando no habría cómo cancelar.
const CAPTURE_S := 6.0

## Acción y dispositivo que esperan control; &"" si no se espera nada.
var waiting: StringName = &""
var device: ControlBindings.Device
var cells: Dictionary = {}
var message: Label
var back_button: Button
var reset_button: Button
var _left_s: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	column.position = ORIGIN
	column.add_theme_constant_override("separation", 4)
	add_child(column)
	column.add_child(MenuStyle.label("CONTROLES", TITLE_SIZE, MenuStyle.ACCENT))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 2)
	column.add_child(grid)
	for title: String in ["ACCIÓN", "TECLADO Y RATÓN", "MANDO"]:
		grid.add_child(MenuStyle.label(title, MenuStyle.HINT_SIZE, MenuStyle.DIM))
	for action: StringName in ControlBindings.ACTIONS:
		var caption: Label = MenuStyle.label(ControlBindings.ACTIONS[action], FONT_SIZE)
		caption.custom_minimum_size = Vector2(NAME_WIDTH, ROW_HEIGHT)
		caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		grid.add_child(caption)
		cells[action] = [_cell(grid, action, ControlBindings.Device.KEYBOARD),
				_cell(grid, action, ControlBindings.Device.PAD)]
	message = MenuStyle.label("", FONT_SIZE)
	column.add_child(message)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 14)
	column.add_child(buttons)
	back_button = MenuStyle.button("Volver", FONT_SIZE)
	back_button.pressed.connect(close)
	buttons.add_child(back_button)
	reset_button = MenuStyle.button("Restaurar los de fábrica", FONT_SIZE)
	reset_button.pressed.connect(restore_defaults)
	buttons.add_child(reset_button)
	set_process(false)
	hide()


func open() -> void:
	waiting = &""
	message.text = "Elige una casilla y pulsa el control nuevo."
	refresh()
	show()
	first_cell().grab_focus()


func close() -> void:
	if visible:
		_stop()
		hide()
		closed.emit()


func first_cell() -> Button:
	return cells.values()[0][0]


func refresh() -> void:
	for action: StringName in cells:
		for index: int in range(2):
			var button: Button = cells[action][index]
			button.text = ControlBindings.label(action, index as ControlBindings.Device)
			if button.text == "":
				button.text = "—"


func capture(action: StringName, for_device: ControlBindings.Device) -> void:
	_stop()
	waiting = action
	device = for_device
	_left_s = CAPTURE_S
	cells[action][device].text = "…"
	message.text = "Pulsa una tecla o un botón del ratón. Esc: dejarlo como estaba." \
			if device == ControlBindings.Device.KEYBOARD \
			else "Pulsa un botón o mueve un gatillo o stick del mando."
	set_process(true)


func restore_defaults() -> void:
	_stop()
	UserSettings.set_value(UserSettingsStore.CONTROLS, {})
	refresh()
	message.text = "Controles de fábrica restaurados."


func _process(delta: float) -> void:
	_left_s -= delta / maxf(Engine.time_scale, 0.01)
	if _left_s <= 0.0:
		_stop()
		message.text = "Sin cambios."


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if waiting == &"":
		if event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			close()
		return
	if event is InputEventMouseMotion:
		return
	get_viewport().set_input_as_handled()
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		_stop()
		message.text = "Sin cambios."
	elif event is InputEventJoypadMotion or (event.is_pressed() and not event.is_echo()):
		_take(ControlBindings.code_of(event))


func _take(code: String) -> void:
	if code == "" or ControlBindings.device_of(code) != device:
		return
	var action: StringName = waiting
	var previous: StringName = ControlBindings.owner_of(code)
	var changes: Dictionary = UserSettings.get_value(UserSettingsStore.CONTROLS)
	UserSettings.set_value(UserSettingsStore.CONTROLS,
			ControlBindings.rebound(changes, action, code))
	_stop()
	message.text = "%s: %s" % [tr(ControlBindings.ACTIONS[action]), ControlBindings.code_name(code)]
	if previous != &"" and previous != action:
		message.text += "   ·   " + tr("Lo usaba «%s», que pasa a %s.") % [
				tr(ControlBindings.ACTIONS[previous]), ControlBindings.label(previous, device)]


func _stop() -> void:
	waiting = &""
	set_process(false)
	refresh()


func _cell(parent: Control, action: StringName, for_device: ControlBindings.Device) -> Button:
	var button: Button = MenuStyle.button("", FONT_SIZE)
	button.custom_minimum_size = Vector2(CELL_WIDTH, ROW_HEIGHT)
	button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	for state: String in ["normal", "hover", "pressed", "focus"]:
		var box: StyleBoxFlat = button.get_theme_stylebox(state)
		box.content_margin_top = 2.0
		box.content_margin_bottom = 2.0
	button.pressed.connect(capture.bind(action, for_device))
	parent.add_child(button)
	return button
