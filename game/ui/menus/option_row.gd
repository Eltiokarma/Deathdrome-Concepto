class_name OptionRow
extends PanelContainer
## Fila de la pantalla de opciones: etiqueta a la izquierda y, a la derecha, el control con
## su valor en texto. La fila entera recibe el foco; izquierda y derecha cambian el valor.
## Lee y escribe el ajuste `key` de UserSettings, así que no guarda estado propio.

enum Kind { VOLUME, TOGGLE, HUD_SCALE, LANGUAGE }

const VOLUME_STEP: int = 5
const ROW_HEIGHT := 46.0
const ARROW_WIDTH := 44.0
const BAR_SIZE := Vector2(190, 12)
## Ancho fijo del valor: el más largo («Desactivada», «100 %») cabe sin mover nada.
const VOLUME_TEXT_WIDTH := 92.0
const TOGGLE_TEXT_WIDTH := BAR_SIZE.x + 16.0 + VOLUME_TEXT_WIDTH
const BAR_OFF := Color(0.2, 0.24, 0.31)
const TEXT_ON := "Activada"
const TEXT_OFF := "Desactivada"

var key: StringName
var kind: Kind
## Explicación que la pantalla muestra mientras la fila tiene el foco.
var help: String
var title_label: Label
var value_label: Label
var bar: ProgressBar
var _focused_box: StyleBoxFlat
var _idle_box: StyleBoxFlat


func _init(setting: StringName, title: String, row_kind: Kind, help_text: String) -> void:
	key = setting
	kind = row_kind
	help = help_text
	focus_mode = Control.FOCUS_ALL
	custom_minimum_size = Vector2(0, ROW_HEIGHT)
	_idle_box = MenuStyle.box(MenuStyle.PANEL, MenuStyle.PANEL)
	_focused_box = MenuStyle.box(MenuStyle.PANEL.lightened(0.06), MenuStyle.ACCENT)
	for box: StyleBoxFlat in [_idle_box, _focused_box]:
		box.content_margin_top = 0.0
		box.content_margin_bottom = 0.0
		box.content_margin_right = 8.0
	add_theme_stylebox_override("panel", _idle_box)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 0)
	add_child(line)
	title_label = MenuStyle.label(title, MenuStyle.BUTTON_SIZE)
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(title_label)
	line.add_child(_arrow("<", -1))
	if has_bar():
		line.add_child(_build_bar())
		var gap := Control.new()
		gap.custom_minimum_size = Vector2(16, 0)
		line.add_child(gap)
	value_label = MenuStyle.label("", MenuStyle.BUTTON_SIZE)
	value_label.custom_minimum_size = Vector2(
			VOLUME_TEXT_WIDTH if has_bar() else TOGGLE_TEXT_WIDTH, 0)
	value_label.horizontal_alignment = (HORIZONTAL_ALIGNMENT_RIGHT if has_bar()
			else HORIZONTAL_ALIGNMENT_CENTER)
	line.add_child(value_label)
	line.add_child(_arrow(">", 1))
	focus_entered.connect(_on_focus_changed)
	focus_exited.connect(_on_focus_changed)
	mouse_entered.connect(grab_focus)
	refresh()


func _gui_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_left", true):
		step(-1)
	elif event.is_action_pressed("ui_right", true):
		step(1)
	elif event.is_action_pressed("ui_accept") and not has_bar():
		step(1)
	else:
		return
	accept_event()


## Porcentaje con barra (volúmenes y tamaño del HUD) en vez de interruptor.
func has_bar() -> bool:
	return kind in [Kind.VOLUME, Kind.HUD_SCALE]


## Un paso a la izquierda (-1) o a la derecha (+1): ±5 %, o alternar.
func step(direction: int) -> void:
	if has_bar():
		UserSettings.set_value(key, UserSettings.volume(key) + direction * VOLUME_STEP)
	elif kind == Kind.LANGUAGE:
		var codes: Array = UserSettingsStore.LANGUAGES.keys()
		var at: int = codes.find(UserSettings.get_value(key))
		UserSettings.set_value(key, codes[posmod(at + direction, codes.size())])
	else:
		UserSettings.set_value(key, not UserSettings.flag(key))
	refresh()


## Texto del valor actual: «80 %», «Activada» o «Desactivada».
func value_text() -> String:
	if has_bar():
		return "%d %%" % UserSettings.volume(key)
	if kind == Kind.LANGUAGE:
		return UserSettingsStore.LANGUAGES[UserSettings.get_value(key)]
	return TEXT_ON if UserSettings.flag(key) else TEXT_OFF


func refresh() -> void:
	value_label.text = value_text()
	if bar != null:
		bar.value = UserSettings.volume(key)


func _on_focus_changed() -> void:
	var focused: bool = has_focus()
	add_theme_stylebox_override("panel", _focused_box if focused else _idle_box)
	var color: Color = MenuStyle.ACCENT if focused else MenuStyle.TEXT
	title_label.add_theme_color_override("font_color", color)
	value_label.add_theme_color_override("font_color", color)


## Flecha solo de ratón: el foco se queda en la fila.
func _arrow(text: String, direction: int) -> Button:
	var button := Button.new()
	button.text = text
	button.flat = true
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(ARROW_WIDTH, 0)
	button.add_theme_font_size_override("font_size", MenuStyle.BUTTON_SIZE)
	button.add_theme_color_override("font_color", MenuStyle.DIM)
	button.add_theme_color_override("font_hover_color", MenuStyle.ACCENT)
	button.add_theme_color_override("font_pressed_color", MenuStyle.ACCENT)
	button.pressed.connect(func() -> void:
		grab_focus()
		step(direction))
	return button


func _build_bar() -> Control:
	bar = ProgressBar.new()
	var scaling: bool = kind == Kind.HUD_SCALE
	bar.min_value = UserSettingsStore.HUD_SCALE_MIN if scaling else 0
	bar.max_value = (UserSettingsStore.HUD_SCALE_MAX if scaling
			else UserSettingsStore.VOLUME_MAX)
	bar.show_percentage = false
	bar.custom_minimum_size = BAR_SIZE
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var back := StyleBoxFlat.new()
	back.bg_color = BAR_OFF
	back.set_corner_radius_all(2)
	var fill := StyleBoxFlat.new()
	fill.bg_color = MenuStyle.ACCENT
	fill.set_corner_radius_all(2)
	bar.add_theme_stylebox_override("background", back)
	bar.add_theme_stylebox_override("fill", fill)
	bar.gui_input.connect(_on_bar_input)
	return bar


## Clic o arrastre sobre la barra: el valor va a ese punto, al paso más cercano.
func _on_bar_input(event: InputEvent) -> void:
	var pressing: bool = (event is InputEventMouseButton and event.pressed
			and event.button_index == MOUSE_BUTTON_LEFT)
	var dragging: bool = (event is InputEventMouseMotion
			and event.button_mask & MOUSE_BUTTON_MASK_LEFT != 0)
	if not pressing and not dragging:
		return
	var ratio: float = clampf(event.position.x / maxf(bar.size.x, 1.0), 0.0, 1.0)
	var steps: int = roundi(lerpf(bar.min_value, bar.max_value, ratio) / VOLUME_STEP)
	grab_focus()
	UserSettings.set_value(key, steps * VOLUME_STEP)
	refresh()
