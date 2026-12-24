class_name OptionsScreen
extends Control
## Pantalla «Opciones» (PUR-063): volumen general, de efectos y de música, pantalla completa
## y la ayuda tras tres muertes. Se abre desde el menú principal y desde la pausa; no sabe
## quién la abrió: avisa con `closed` y el dueño devuelve el foco a su botón «Opciones».
## Los cambios valen al instante (UserSettings los aplica y los guarda).

signal closed

const CONTENT_WIDTH := 760.0
const MENU_ORIGIN := Vector2(110, 40)
const HELP_HEIGHT := 40.0
const HINT := ("↑ ↓: elegir   ·   ← →: cambiar   ·   Esc / B: volver   ·   "
		+ "Ratón: clic en las flechas o en la barra")

var rows: Array[OptionRow] = []
var back_button: Button
var help_label: Label
var column: VBoxContainer
var _over_game: bool


## `over_game`: abierta sobre la partida en pausa (centrada) en vez de en el menú. El fondo
## es opaco en los dos casos: detrás queda el HUD, y sus textos se cruzaban con los de aquí.
func _init(over_game: bool = false) -> void:
	_over_game = over_game


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var background := ColorRect.new()
	background.color = MenuStyle.BACKGROUND
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	column = VBoxContainer.new()
	column.custom_minimum_size = Vector2(CONTENT_WIDTH, 0)
	column.add_theme_constant_override("separation", 8)
	if _over_game:
		var center := CenterContainer.new()
		center.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(center)
		center.add_child(column)
	else:
		column.position = MENU_ORIGIN
		add_child(column)
	column.add_child(MenuStyle.label("OPCIONES", MenuStyle.HEADING_SIZE, MenuStyle.ACCENT))
	_section("SONIDO")
	_row(UserSettingsStore.MASTER_VOLUME, "Volumen general", OptionRow.Kind.VOLUME,
			"Sube o baja todo el sonido del juego.")
	_row(UserSettingsStore.SFX_VOLUME, "Volumen de efectos", OptionRow.Kind.VOLUME,
			"Motores, armas, explosiones, avisos e interfaz.")
	_row(UserSettingsStore.MUSIC_VOLUME, "Volumen de música", OptionRow.Kind.VOLUME,
			"La música que pongas en la carpeta «music» de los datos del juego.")
	_section("PANTALLA")
	_row(UserSettingsStore.FULLSCREEN, "Pantalla completa", OptionRow.Kind.TOGGLE,
			"Desactivada, el juego va en una ventana.")
	_section("PARTIDA")
	_row(UserSettingsStore.MERCY_ASSIST, "Ayuda tras tres muertes", OptionRow.Kind.TOGGLE,
			"Tras tres muertes seguidas sin baja, los rivales aflojan hasta tu siguiente baja.")
	help_label = MenuStyle.label("", MenuStyle.HINT_SIZE + 2, MenuStyle.TEXT)
	help_label.custom_minimum_size = Vector2(0, HELP_HEIGHT)
	help_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# Un texto largo salta de línea en vez de ensanchar la columna y mover las filas.
	help_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(help_label)
	back_button = MenuStyle.button("Volver")
	back_button.custom_minimum_size = Vector2(240, 0)
	back_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	back_button.pressed.connect(close)
	back_button.focus_entered.connect(func() -> void: help_label.text = "")
	column.add_child(back_button)
	rows[0].focus_neighbor_top = rows[0].get_path_to(back_button)
	back_button.focus_neighbor_bottom = back_button.get_path_to(rows[0])
	var hint: Label = MenuStyle.label(HINT, MenuStyle.HINT_SIZE, MenuStyle.DIM)
	if _over_game:
		column.add_child(hint)
	else:
		hint.position = Vector2(MENU_ORIGIN.x, 660)
		add_child(hint)
	UserSettings.changed.connect(_on_setting_changed)
	hide()


func _input(event: InputEvent) -> void:
	# Antes que nadie: en la pausa, Esc también es la acción `pause` de la escena, y aquí
	# solo debe cerrar esta pantalla.
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func open() -> void:
	for row: OptionRow in rows:
		row.refresh()
	show()
	rows[0].grab_focus()


func close() -> void:
	if not visible:
		return
	hide()
	closed.emit()


func _section(title: String) -> void:
	var heading: Label = MenuStyle.label(title, MenuStyle.HINT_SIZE, MenuStyle.DIM)
	heading.custom_minimum_size = Vector2(0, 28)
	heading.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	column.add_child(heading)


func _row(key: StringName, title: String, kind: OptionRow.Kind, help: String) -> void:
	var row := OptionRow.new(key, title, kind, help)
	row.focus_entered.connect(func() -> void: help_label.text = row.help)
	column.add_child(row)
	rows.append(row)


## Un volumen que cambia se oye: un pitido corto de interfaz sirve de referencia.
func _on_setting_changed(key: StringName) -> void:
	if visible and key in [UserSettingsStore.MASTER_VOLUME, UserSettingsStore.SFX_VOLUME]:
		GameAudio.play_ui(SfxSynth.COUNTDOWN_BEEP)
