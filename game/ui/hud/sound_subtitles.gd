class_name SoundSubtitles
extends Control
## Subtítulos de los avisos de audio (docs/05 §5), apagados de fábrica. Escucha lo que de
## verdad suena por GameAudio: si no suena, no se escribe. Un aviso que se repite renueva su
## línea en vez de apilarse.

const HOLD_S := 1.6
const FONT_PX := 20
const OUTLINE_PX := 6
const BOTTOM_PX := 112.0
## Sitio que ocupan, a tamaño normal, el panel vital (izquierda) y el radar (derecha).
const LEFT_PX := 372.0
const RIGHT_PX := 160.0
## Por debajo de este ancho, centrar en la pantalla deja un renglón demasiado corto.
const MIN_WIDTH_PX := 480.0
const TEXT := {
	SfxSynth.LOCK_WARNING: "[pitido rápido: te están fijando]",
	SfxSynth.QUOTA_REACHED: "[acorde: cuota cumplida, portal abierto]",
	SfxSynth.PURGE_SIREN: "[sirena: empieza la Purga]",
	SfxSynth.COUNTDOWN_BEEP: "[pitido: cuenta atrás]",
	SfxSynth.COUNTDOWN_GO: "[pitido largo: empieza la ronda]",
}

var label := Label.new()
var _left: Dictionary = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", OUTLINE_PX)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(label)
	label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	label.offset_top = -BOTTOM_PX
	label.offset_bottom = -BOTTOM_PX
	GameAudio.ui_sound.connect(_on_sound)
	set_process(false)
	label.hide()


## El tiempo es el del reloj, como el sonido: a ×4 se lee lo mismo.
func _process(delta: float) -> void:
	advance(delta / maxf(Engine.time_scale, 0.01))


func advance(real_s: float) -> void:
	for id: StringName in _left.keys():
		_left[id] -= real_s
		if _left[id] <= 0.0:
			_left.erase(id)
	_refresh()


func lines() -> Array[String]:
	var result: Array[String] = []
	for id: StringName in _left:
		result.append(tr(TEXT[id]))
	return result


func _on_sound(id: StringName, _bus: StringName) -> void:
	if not TEXT.has(id) or not UserSettings.flag(UserSettingsStore.SUBTITLES):
		return
	# En pausa los pitidos son de la pantalla de opciones, no de la partida.
	if get_tree().paused:
		return
	_left[id] = HOLD_S
	_refresh()


func _refresh() -> void:
	label.add_theme_font_size_override("font_size",
			roundi(FONT_PX * UserSettings.hud_scale()))
	var left: float = LEFT_PX * UserSettings.hud_scale()
	var centered: bool = size.x - left * 2.0 >= MIN_WIDTH_PX
	label.offset_left = left
	label.offset_right = -left if centered else -RIGHT_PX * UserSettings.hud_scale()
	label.text = "\n".join(lines())
	label.visible = not _left.is_empty()
	set_process(label.visible)
