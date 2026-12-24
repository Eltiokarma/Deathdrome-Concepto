class_name HudDraw
extends RefCounted
## Trazos comunes del HUD del jugador: panel oscuro con marco del color del Runner, texto con
## contorno (legible sobre cualquier fondo) y cifras en celdas de ancho fijo, para que no
## bailen al cambiar.

const PANEL_COLOR := Color(0.03, 0.04, 0.06, 0.8)
const TRACK_COLOR := Color(0.0, 0.0, 0.0, 0.7)
const OUTLINE_COLOR := Color(0.0, 0.0, 0.0, 0.9)
const TEXT_COLOR := Color.WHITE
const MUTED_COLOR := Color(0.8, 0.83, 0.9)
const GOOD_COLOR := Color(0.45, 1.0, 0.5)
const WARN_COLOR := Color(1.0, 0.85, 0.25)
const BAD_COLOR := Color(1.0, 0.3, 0.25)
const FRAME_PX := 2.0
const OUTLINE_PX := 4
const DIGITS := "0123456789"


static func panel(canvas: CanvasItem, rect: Rect2, tint: Color) -> void:
	canvas.draw_rect(rect, PANEL_COLOR)
	canvas.draw_rect(rect.grow(-FRAME_PX * 0.5), tint, false, FRAME_PX)


## Texto con contorno; `top` es el borde superior de la línea. Con `width` > 0 se alinea
## dentro de ese ancho a partir de `left`.
static func text(
	canvas: CanvasItem, at: Vector2, content: String, font_size: int, color: Color,
	align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1.0,
) -> void:
	var font: Font = ThemeDB.fallback_font
	var base := Vector2(at.x, at.y + font.get_ascent(font_size))
	canvas.draw_string_outline(font, base, content, align, width, font_size, OUTLINE_PX,
			Color(OUTLINE_COLOR.r, OUTLINE_COLOR.g, OUTLINE_COLOR.b, OUTLINE_COLOR.a * color.a))
	canvas.draw_string(font, base, content, align, width, font_size, color)


static func text_width(content: String, font_size: int) -> float:
	return ThemeDB.fallback_font.get_string_size(
			content, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x


## Ancho de `content` con cada dígito en una celda del ancho del dígito más ancho.
static func figure_width(content: String, font_size: int) -> float:
	var total: float = 0.0
	for index: int in range(content.length()):
		total += _cell_width(content[index], font_size)
	return total


## Cifra en celdas fijas. `align` dice qué punto de la cifra queda en `at.x`: su borde
## izquierdo, su centro o su borde derecho.
static func figure(
	canvas: CanvasItem, at: Vector2, content: String, font_size: int, color: Color,
	align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_RIGHT,
) -> void:
	var left: float = at.x
	if align == HORIZONTAL_ALIGNMENT_RIGHT:
		left -= figure_width(content, font_size)
	elif align == HORIZONTAL_ALIGNMENT_CENTER:
		left -= figure_width(content, font_size) * 0.5
	for index: int in range(content.length()):
		var cell: float = _cell_width(content[index], font_size)
		text(canvas, Vector2(left, at.y), content[index], font_size, color,
				HORIZONTAL_ALIGNMENT_CENTER, cell)
		left += cell


## Barra horizontal: pista oscura, relleno hasta `fraction` y borde fino.
static func bar(canvas: CanvasItem, rect: Rect2, fraction: float, fill: Color) -> void:
	canvas.draw_rect(rect, TRACK_COLOR)
	var filled := Rect2(rect.position, Vector2(rect.size.x * clampf(fraction, 0.0, 1.0),
			rect.size.y))
	if filled.size.x > 0.0:
		canvas.draw_rect(filled, fill)
	canvas.draw_rect(rect, Color(1.0, 1.0, 1.0, 0.35), false, 1.0)


## Parpadeo de aviso: opaco la mitad del ciclo y atenuado la otra mitad.
## Con el ajuste apagado (docs/05 §5) se queda fijo y opaco.
static func blink_alpha(clock_s: float, hertz: float = 3.0, low: float = 0.5) -> float:
	if not UserSettings.flag(UserSettingsStore.BLINK):
		return 1.0
	return 1.0 if fmod(clock_s * hertz, 1.0) < 0.5 else low


## Escala `control` según el ajuste, desde el borde de la pantalla al que está anclado: así
## el margen crece con él y lo apilado encima o debajo conserva su orden.
static func scale_from_anchor(control: Control) -> void:
	control.pivot_offset = -Vector2(control.offset_left, control.offset_top)
	control.scale = Vector2.ONE * UserSettings.hud_scale()


static func _cell_width(character: String, font_size: int) -> float:
	if not DIGITS.contains(character):
		return text_width(character, font_size)
	var widest: float = 0.0
	for index: int in range(DIGITS.length()):
		widest = maxf(widest, text_width(DIGITS[index], font_size))
	return widest
