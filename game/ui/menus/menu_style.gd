class_name MenuStyle
extends RefCounted
## Aspecto común de los menús (colores y botones). Provisional hasta el tema de M6.

const BACKGROUND := Color(0.045, 0.055, 0.075)
const PANEL := Color(0.09, 0.11, 0.15)
const ACCENT := Color(1.0, 0.8, 0.35)
const TEXT := Color(0.86, 0.9, 0.94)
const DIM := Color(0.56, 0.63, 0.71)
const TITLE_SIZE: int = 120
const HEADING_SIZE: int = 40
const BUTTON_SIZE: int = 24
const HINT_SIZE: int = 16


static func label(text: String, size: int, color: Color = TEXT) -> Label:
	var result := Label.new()
	result.text = text
	result.add_theme_font_size_override("font_size", size)
	result.add_theme_color_override("font_color", color)
	return result


## Botón con foco bien visible: el foco de Godot es lo que mueve teclado y mando, y el
## ratón lo arrastra al pasar por encima para que nunca haya dos opciones resaltadas.
static func button(text: String, size: int = BUTTON_SIZE) -> Button:
	var result := Button.new()
	result.text = text
	result.alignment = HORIZONTAL_ALIGNMENT_LEFT
	result.add_theme_font_size_override("font_size", size)
	result.add_theme_color_override("font_color", TEXT)
	result.add_theme_color_override("font_hover_color", ACCENT)
	result.add_theme_color_override("font_focus_color", ACCENT)
	result.add_theme_color_override("font_pressed_color", ACCENT)
	result.add_theme_stylebox_override("normal", box(PANEL, PANEL))
	result.add_theme_stylebox_override("hover", box(PANEL.lightened(0.08), ACCENT))
	result.add_theme_stylebox_override("pressed", box(PANEL.lightened(0.16), ACCENT))
	var focus: StyleBoxFlat = box(PANEL, ACCENT)
	focus.draw_center = false
	result.add_theme_stylebox_override("focus", focus)
	result.mouse_entered.connect(func() -> void:
		if result.focus_mode != Control.FOCUS_NONE and not result.disabled:
			result.grab_focus())
	return result


## Caja de botón o fila: borde con marca gruesa a la izquierda.
static func box(fill: Color, border: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(2)
	box.border_width_left = 8
	box.set_corner_radius_all(3)
	box.content_margin_left = 22.0
	box.content_margin_right = 22.0
	box.content_margin_top = 10.0
	box.content_margin_bottom = 10.0
	return box
