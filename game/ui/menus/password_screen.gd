class_name PasswordScreen
extends Control
## Casillas de contraseña (PUR-065): seis signos que se escriben con el teclado o se eligen
## con flechas o cruceta, para que también sirva el mando. Solo le pide a GameState que
## restaure la clave; el menú decide qué hacer al cerrar.

signal closed

const ERROR_COLOR := Color(1.0, 0.36, 0.3)
const CELL_SIZE := Vector2(72, 92)
const EMPTY := ""
const ORIGIN := Vector2(110, 60)
const TEXT_WIDTH := 900.0

var cells: Array[String] = []
var cursor: int = 0
var message: Label
var accept_button: Button
var back_button: Button
var _labels: Array[Label] = []
var _frames: Array[PanelContainer] = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	column.position = ORIGIN
	column.add_theme_constant_override("separation", 20)
	add_child(column)
	column.add_child(MenuStyle.label("CONTRASEÑA", MenuStyle.HEADING_SIZE, MenuStyle.ACCENT))
	column.add_child(MenuStyle.label("La que sale al completar un Dominio.",
			MenuStyle.BUTTON_SIZE, MenuStyle.DIM))
	column.add_child(_build_cells())
	message = MenuStyle.label("", MenuStyle.BUTTON_SIZE)
	message.custom_minimum_size = Vector2(TEXT_WIDTH, 72)
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(message)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 14)
	column.add_child(actions)
	accept_button = MenuStyle.button("Usar contraseña")
	accept_button.pressed.connect(submit)
	actions.add_child(accept_button)
	# Solo de ratón: el foco se queda en «Usar» y las flechas mueven las casillas.
	back_button = MenuStyle.button("Volver")
	back_button.focus_mode = Control.FOCUS_NONE
	back_button.pressed.connect(close)
	actions.add_child(back_button)
	var hint: Label = MenuStyle.label("Escribe la clave, o ← →: casilla y ↑ ↓: signo   ·   "
			+ "Ctrl+V: pegar   ·   Enter / A: usar   ·   Esc / B: volver",
			MenuStyle.HINT_SIZE, MenuStyle.DIM)
	hint.position = Vector2(ORIGIN.x, 660)
	add_child(hint)
	hide()


func open() -> void:
	cells.assign([])
	cells.resize(DomainPassword.LENGTH)
	cells.fill(EMPTY)
	cursor = 0
	_say("", MenuStyle.TEXT)
	_refresh()
	show()
	accept_button.grab_focus()


func close() -> void:
	if visible:
		hide()
		closed.emit()


func text() -> String:
	return "".join(cells)


## Rellena las casillas con lo que valga de `value`, desde la primera.
func fill(value: String) -> void:
	cells.fill(EMPTY)
	cursor = 0
	for sign_text: String in value.to_upper():
		type_sign(sign_text)


## Escribe un signo en la casilla actual y pasa a la siguiente. Ignora los que no existen.
func type_sign(sign_text: String) -> bool:
	if sign_text.length() != 1 or not DomainPassword.ALPHABET.contains(sign_text):
		return false
	cells[cursor] = sign_text
	cursor = mini(cursor + 1, cells.size() - 1)
	_say("", MenuStyle.TEXT)
	_refresh()
	return true


func submit() -> void:
	if text().length() < cells.size():
		_say(tr("Faltan signos: la contraseña tiene %d.") % cells.size(), ERROR_COLOR)
		return
	var data: Dictionary = GameState.restore(text())
	if data.is_empty():
		_say("Esa contraseña no existe. Revisa que esté bien copiada.", ERROR_COLOR)
		return
	var line: String = tr("Dominio %d abierto. Créditos: %d.") % [data.domain, data.credits]
	if data.domain > MainMenu.LAST_BUILT_DOMAIN:
		line += " " + tr("Ese Dominio todavía no existe: queda guardado para cuando esté.")
	_say(line, MenuStyle.ACCENT)


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_paste"):
		fill(DisplayServer.clipboard_get())
	elif event.is_action_pressed("ui_cancel"):
		close()
	elif event.is_action_pressed("ui_left", true):
		_move(-1)
	elif event.is_action_pressed("ui_right", true):
		_move(1)
	elif event.is_action_pressed("ui_up", true):
		_cycle(1)
	elif event.is_action_pressed("ui_down", true):
		_cycle(-1)
	elif not _type_key(event as InputEventKey):
		return
	get_viewport().set_input_as_handled()


func _type_key(key: InputEventKey) -> bool:
	if key == null or not key.pressed or key.ctrl_pressed or key.alt_pressed:
		return false
	if key.keycode == KEY_BACKSPACE:
		if cells[cursor] == EMPTY:
			cursor = maxi(cursor - 1, 0)
		cells[cursor] = EMPTY
		_refresh()
		return true
	return key.unicode > 32 and type_sign(String.chr(key.unicode).to_upper())


func _move(direction: int) -> void:
	cursor = posmod(cursor + direction, cells.size())
	_refresh()


func _cycle(direction: int) -> void:
	var size: int = DomainPassword.ALPHABET.length()
	var at: int = DomainPassword.ALPHABET.find(cells[cursor]) if cells[cursor] != EMPTY else (
			-1 if direction > 0 else size)
	cells[cursor] = DomainPassword.ALPHABET[posmod(at + direction, size)]
	_say("", MenuStyle.TEXT)
	_refresh()


func _say(line: String, color: Color) -> void:
	message.text = line
	message.add_theme_color_override("font_color", color)


func _build_cells() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	for index: int in range(DomainPassword.LENGTH):
		if index == DomainPassword.LENGTH / 2:
			row.add_child(MenuStyle.label("–", MenuStyle.HEADING_SIZE, MenuStyle.DIM))
		var frame := PanelContainer.new()
		frame.custom_minimum_size = CELL_SIZE
		frame.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton and event.pressed:
				cursor = index
				_refresh())
		var label: Label = MenuStyle.label("", MenuStyle.HEADING_SIZE)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.add_child(label)
		row.add_child(frame)
		_frames.append(frame)
		_labels.append(label)
	return row


func _refresh() -> void:
	for index: int in range(cells.size()):
		_labels[index].text = cells[index] if cells[index] != EMPTY else "·"
		var here: bool = index == cursor
		var box := StyleBoxFlat.new()
		box.bg_color = MenuStyle.PANEL.lightened(0.08) if here else MenuStyle.PANEL
		box.border_color = MenuStyle.ACCENT if here else MenuStyle.PANEL.lightened(0.15)
		box.set_border_width_all(3 if here else 1)
		box.set_corner_radius_all(3)
		_frames[index].add_theme_stylebox_override("panel", box)
