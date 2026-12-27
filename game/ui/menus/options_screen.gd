class_name OptionsScreen
extends Control
## Pantalla «Opciones» (PUR-063): volumen general, de efectos y de música, pantalla completa
## y la ayuda tras tres muertes. Se abre desde el menú principal y desde la pausa; no sabe
## quién la abrió: avisa con `closed` y el dueño devuelve el foco a su botón «Opciones».
## Los cambios valen al instante (UserSettings los aplica y los guarda).

signal closed

## Páginas: la principal y la de accesibilidad (docs/05 §5), que se abre desde ella.
enum Page { MAIN, ACCESS }

const CONTENT_WIDTH := 760.0
const MENU_ORIGIN := Vector2(110, 40)
const HELP_HEIGHT := 40.0
const HINT := ("↑ ↓: elegir   ·   ← →: cambiar   ·   Esc / B: volver   ·   "
		+ "Ratón: clic en las flechas o en la barra")

var rows: Array[OptionRow] = []
var back_button: Button
var help_label: Label
var column: VBoxContainer
var access_button: Button
## Página de accesibilidad; solo la tiene la principal.
var access: OptionsScreen
var controls_button: Button
var controls: ControlsScreen
var _over_game: bool
var _page: Page
var _content: Array[CanvasItem] = []


## `over_game`: abierta sobre la partida en pausa (centrada) en vez de en el menú. El fondo
## es opaco en los dos casos: detrás queda el HUD, y sus textos se cruzaban con los de aquí.
func _init(over_game: bool = false, page: Page = Page.MAIN) -> void:
	_over_game = over_game
	_page = page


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
	if _page == Page.ACCESS:
		_build_access_rows()
	else:
		_build_main_rows()
	_build_footer()
	UserSettings.changed.connect(_on_setting_changed)
	hide()
	if _page == Page.MAIN:
		access = OptionsScreen.new(_over_game, Page.ACCESS)
		access.name = "Access"
		add_child(access)
		access.closed.connect(_close_page.bind(access_button))
		controls = ControlsScreen.new()
		controls.name = "Controls"
		add_child(controls)
		controls.closed.connect(_close_page.bind(controls_button))


func _build_access_rows() -> void:
	column.add_child(MenuStyle.label("ACCESIBILIDAD", MenuStyle.HEADING_SIZE, MenuStyle.ACCENT))
	_section("IMAGEN")
	_row(UserSettingsStore.HUD_SCALE, "Tamaño del HUD", OptionRow.Kind.HUD_SCALE,
			"Marcadores, radar y mensajes de la partida, del 75 % al 150 %.")
	_row(UserSettingsStore.RUNNER_LETTERS, "Letras en los rivales", OptionRow.Kind.TOGGLE,
			"La inicial de cada Runner, sobre él y en el radar, para no depender del color.")
	_row(UserSettingsStore.BLINK, "Parpadeo de avisos", OptionRow.Kind.TOGGLE,
			"Desactivado, los avisos urgentes se quedan fijos en pantalla.")
	_row(UserSettingsStore.CAMERA_SHAKE, "Sacudida de cámara", OptionRow.Kind.TOGGLE,
			"Un temblor corto al chocar, caer fuerte o recibir daño.")
	_row(UserSettingsStore.VIBRATION, "Vibración del mando", OptionRow.Kind.TOGGLE,
			"Fuerte en choques y caídas, fina en derrapes.")
	_section("SONIDO")
	_row(UserSettingsStore.SUBTITLES, "Subtítulos de avisos", OptionRow.Kind.TOGGLE,
			"Escribe en pantalla los avisos sonoros: fijación, cuota, sirena y cuenta atrás.")


func _build_main_rows() -> void:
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
	_row(UserSettingsStore.REFLECTIONS, "Reflejos en el piso", OptionRow.Kind.TOGGLE,
			"El piso mojado refleja la escena. Apágalo si el juego va lento.")
	if DomainArt.has_detailed_sheets():
		_row(UserSettingsStore.DETAILED_TEXTURES, "Texturas detalladas", OptionRow.Kind.TOGGLE,
				"Apágalas con gráficos integrados. Vale desde la próxima partida.")
	_section("PARTIDA")
	_row(UserSettingsStore.MERCY_ASSIST, "Ayuda tras tres muertes", OptionRow.Kind.TOGGLE,
			"Tras tres muertes seguidas sin baja, los rivales aflojan hasta tu siguiente baja.")
	_row(UserSettingsStore.LANGUAGE, "Idioma / Language", OptionRow.Kind.LANGUAGE,
			"Menús y textos de la partida. / Menus and in-game text.")


func _build_footer() -> void:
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
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 14)
	buttons.add_child(back_button)
	column.add_child(buttons)
	if _page == Page.MAIN:
		access_button = _page_button(buttons, "Accesibilidad", open_access)
		controls_button = _page_button(buttons, "Controles", open_controls)
	rows[0].focus_neighbor_top = rows[0].get_path_to(back_button)
	rows[-1].focus_neighbor_bottom = rows[-1].get_path_to(back_button)
	back_button.focus_neighbor_bottom = back_button.get_path_to(rows[0])
	var hint: Label = MenuStyle.label(HINT, MenuStyle.HINT_SIZE, MenuStyle.DIM)
	if _over_game:
		column.add_child(hint)
	else:
		hint.position = Vector2(MENU_ORIGIN.x, 660)
		add_child(hint)
	_content = [column, hint]


func _input(event: InputEvent) -> void:
	# Antes que nadie: en la pausa, Esc también es la acción `pause` de la escena, y aquí
	# solo debe cerrar esta pantalla.
	if is_shown() and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


## Visible y sin otra página encima.
func is_shown() -> bool:
	return visible and column.visible


func open() -> void:
	if access != null:
		access.hide()
		controls.hide()
	_show_content(true)
	for row: OptionRow in rows:
		row.refresh()
	show()
	rows[0].grab_focus()


func open_access() -> void:
	_show_content(false)
	access.open()


func open_controls() -> void:
	_show_content(false)
	controls.open()


func close() -> void:
	if not visible:
		return
	hide()
	closed.emit()


func _show_content(shown: bool) -> void:
	for item: CanvasItem in _content:
		item.visible = shown


func _close_page(button: Button) -> void:
	_show_content(true)
	button.grab_focus()


func _page_button(parent: Control, text: String, action: Callable) -> Button:
	var button: Button = MenuStyle.button(text)
	button.pressed.connect(action)
	button.focus_entered.connect(func() -> void: help_label.text = "")
	button.focus_neighbor_bottom = NodePath("../../" + String(rows[0].name))
	parent.add_child(button)
	return button


func _section(title: String) -> void:
	var heading: Label = MenuStyle.label(title, MenuStyle.HINT_SIZE, MenuStyle.DIM)
	heading.custom_minimum_size = Vector2(0, 28)
	heading.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	column.add_child(heading)


func _row(key: StringName, title: String, kind: OptionRow.Kind, help: String) -> void:
	var row := OptionRow.new(key, title, kind, help)
	row.focus_entered.connect(func() -> void: help_label.text = row.help)
	row.name = String(key)
	column.add_child(row)
	rows.append(row)


## Un volumen que cambia se oye: un pitido corto de interfaz sirve de referencia.
func _on_setting_changed(key: StringName) -> void:
	if is_shown() and key in [UserSettingsStore.MASTER_VOLUME, UserSettingsStore.SFX_VOLUME]:
		GameAudio.play_ui(SfxSynth.COUNTDOWN_BEEP)
