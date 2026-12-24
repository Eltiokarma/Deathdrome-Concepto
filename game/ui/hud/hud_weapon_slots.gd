class_name HudWeaponSlots
extends Control
## docs/05 §3 «Slots secundarios»: las tres ranuras juntas, sobre el panel vital. Cada ranura
## dice el nombre del arma en español (tabla de `KillFeed`); la seleccionada lleva marco del
## color del Runner y texto blanco; la vacía es una casilla oscura con una raya.

const WIDTH_PX := 340.0
const HEIGHT_PX := 74.0
const PAD_PX := 12.0
const CAPTION_TOP_PX := 8.0
const SLOTS_TOP_PX := 28.0
const SLOT_HEIGHT_PX := 36.0
const SLOT_GAP_PX := 6.0
const CAPTION_SIZE := 12
const NAME_SIZE := 13
## Un nombre que no cabe en una línea se parte en dos, con letra algo menor.
const WRAPPED_SIZE := 11
const SLOT_PAD_PX := 5.0
const CAPTION_TEXT := "SECUNDARIAS"
const EMPTY_TEXT := "—"
const LOCKING_TEXT := "FIJANDO %d %%"
const LOCKED_TEXT := "FIJADO"
const SLOT_COLOR := Color(0.0, 0.0, 0.0, 0.55)
const SELECTED_COLOR := Color(1.0, 1.0, 1.0, 0.16)
const IDLE_NAME_COLOR := Color(0.72, 0.75, 0.82)
const EMPTY_NAME_COLOR := Color(0.5, 0.52, 0.58)

var player: Runner


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(WIDTH_PX, HEIGHT_PX)


func _process(_delta: float) -> void:
	queue_redraw()


## Un nombre por ranura, en mayúsculas; `EMPTY_TEXT` en las vacías.
func slot_names() -> Array[String]:
	var names: Array[String] = []
	for index: int in range(player.inventory.capacity()):
		names.append(KillFeed.weapon_name(player.inventory.slots[index]).to_upper()
				if index < player.inventory.slots.size() else tr(EMPTY_TEXT))
	return names


## Índice de la ranura seleccionada; -1 si no hay ninguna secundaria.
func selected_slot() -> int:
	if player.inventory.selected >= player.inventory.slots.size():
		return -1
	return player.inventory.selected


## Progreso de la fijación propia (misil y demás armas con fijación); vacío sin blanco.
func lock_text() -> String:
	if player.missile_lock.target == null:
		return ""
	if player.missile_lock.progress >= 1.0:
		return tr(LOCKED_TEXT)
	return tr(LOCKING_TEXT) % roundi(player.missile_lock.progress * 100.0)


func slot_rect(index: int) -> Rect2:
	var count: int = maxi(player.inventory.capacity(), 1)
	var width: float = (WIDTH_PX - PAD_PX * 2.0 - SLOT_GAP_PX * (count - 1)) / count
	return Rect2(PAD_PX + (width + SLOT_GAP_PX) * index, SLOTS_TOP_PX, width, SLOT_HEIGHT_PX)


## Líneas con las que `content` cabe en `width`: una si entra entera; si no, dos, partidas
## por el espacio más cercano al centro.
func name_lines(content: String, width: float) -> PackedStringArray:
	if HudDraw.text_width(content, NAME_SIZE) <= width or not content.contains(" "):
		return PackedStringArray([content])
	var middle: int = content.length() / 2
	var before: int = content.rfind(" ", middle)
	var after: int = content.find(" ", middle)
	var cut: int = after if before < 0 or (after >= 0 and after - middle < middle - before) \
			else before
	return PackedStringArray([content.substr(0, cut), content.substr(cut + 1)])


func _draw() -> void:
	if player == null or player.stats == null:
		return
	var tint: Color = player.stats.color
	HudDraw.panel(self, Rect2(0.0, 0.0, WIDTH_PX, HEIGHT_PX), tint)
	HudDraw.text(self, Vector2(PAD_PX, CAPTION_TOP_PX), tr(CAPTION_TEXT), CAPTION_SIZE,
			HudDraw.MUTED_COLOR)
	HudDraw.text(self, Vector2(PAD_PX, CAPTION_TOP_PX), lock_text(), CAPTION_SIZE,
			HudDraw.WARN_COLOR, HORIZONTAL_ALIGNMENT_RIGHT, WIDTH_PX - PAD_PX * 2.0)
	var names: Array[String] = slot_names()
	var chosen: int = selected_slot()
	for index: int in range(names.size()):
		var rect: Rect2 = slot_rect(index)
		var empty: bool = index >= player.inventory.slots.size()
		draw_rect(rect, SELECTED_COLOR if index == chosen else SLOT_COLOR)
		var color: Color = EMPTY_NAME_COLOR if empty else IDLE_NAME_COLOR
		if index == chosen:
			draw_rect(rect.grow(-1.0), tint, false, 2.0)
			color = HudDraw.TEXT_COLOR
		var room: float = rect.size.x - SLOT_PAD_PX * 2.0
		var lines: PackedStringArray = name_lines(names[index], room)
		var font_size: int = NAME_SIZE if lines.size() == 1 else WRAPPED_SIZE
		var line: float = ThemeDB.fallback_font.get_height(font_size) - (
				0.0 if lines.size() == 1 else 3.0)
		var top: float = rect.position.y + (rect.size.y - line * lines.size()) * 0.5
		for row: int in range(lines.size()):
			HudDraw.text(self, Vector2(rect.position.x + SLOT_PAD_PX, top + line * row),
					lines[row], font_size, color, HORIZONTAL_ALIGNMENT_CENTER, room)
