class_name UserSettingsStore
extends Node
## PUR-063: ajustes del usuario (autoload `UserSettings`). Viven en `user://settings.json`
## con esquema versionado, se aplican al arrancar y cada vez que cambian. Un archivo ausente,
## corrupto o de otra versión deja los valores por defecto; una clave suelta inválida, el
## suyo. Los volúmenes van en porcentaje entero (0–100).

## Un ajuste cambió de valor (ya aplicado y guardado).
signal changed(key: StringName)

const SCHEMA_VERSION: int = 1
const DEFAULT_PATH := "user://settings.json"
const VERSION_KEY := "version"
const MASTER_VOLUME: StringName = &"master_volume"
const SFX_VOLUME: StringName = &"sfx_volume"
const MUSIC_VOLUME: StringName = &"music_volume"
const FULLSCREEN: StringName = &"fullscreen"
const MERCY_ASSIST: StringName = &"mercy_assist"
## Accesibilidad (docs/05 §5).
const HUD_SCALE: StringName = &"hud_scale"
const BLINK: StringName = &"blink"
const RUNNER_LETTERS: StringName = &"runner_letters"
const SUBTITLES: StringName = &"subtitles"
const VIBRATION: StringName = &"vibration"
const CAMERA_SHAKE: StringName = &"camera_shake"
## Reflejo del piso mojado: dibuja la escena otra vez a media resolución.
const REFLECTIONS: StringName = &"reflections"
## Materiales del escenario a 1 024 px; sin esto, a 512 px: 118 MB menos en la tarjeta.
const DETAILED_TEXTURES: StringName = &"detailed_textures"
const CONTROLS: StringName = &"controls"
## Idiomas con textos: el español es la base (sus frases son las claves de la tabla
## `locale/purga.csv`) y nace elegido; el inglés, el segundo.
const LANGUAGE: StringName = &"language"
const LANGUAGES := {"es": "Español", "en": "English"}
## Se carga aquí y no desde los ajustes del proyecto: en un clon limpio el editor los lee
## antes de haber importado la tabla, y daría error.
const TRANSLATION_PATH := "res://locale/purga.en.translation"
## Flechas y ⚠: la letra de Godot no los trae y en el navegador no hay fuentes del sistema.
const SIGNS_PATH := "res://ui/fonts/purga_signos.ttf"
const HUD_SCALE_MIN: int = 75
const HUD_SCALE_MAX: int = 150
const VOLUME_MAX: int = 100
const SILENT_DB := -80.0
## Qué buses mueve cada volumen: «efectos» es todo lo que no es música (docs/09 §5).
const VOLUME_BUSES: Dictionary = {
	MASTER_VOLUME: [&"Master"],
	SFX_VOLUME: [AudioDirector.BUS_SFX, AudioDirector.BUS_WARNINGS, AudioDirector.BUS_UI],
	MUSIC_VOLUME: [AudioDirector.BUS_MUSIC],
}

var path: String = DEFAULT_PATH
## Quien cambia de verdad el modo de ventana; las pruebas lo sustituyen para no tocarla.
var window_mode_applier: Callable
var _values: Dictionary = {}


func _init() -> void:
	window_mode_applier = _set_window_mode
	# Como autoload nace antes de que Balance cargue sus datos: se rellena en `_ready`.
	if Balance.is_node_ready():
		_values = defaults()


func _ready() -> void:
	AudioDirector.ensure_buses()
	TranslationServer.add_translation(load(TRANSLATION_PATH))
	ThemeDB.fallback_font.fallbacks = [load(SIGNS_PATH)] as Array[Font]
	load_from_disk()
	apply()


## Valores de fábrica. La ayuda tras tres muertes nace como diga `ai.mercy_assist_enabled`.
static func defaults() -> Dictionary:
	return {
		MASTER_VOLUME: VOLUME_MAX,
		SFX_VOLUME: VOLUME_MAX,
		MUSIC_VOLUME: VOLUME_MAX,
		FULLSCREEN: false,
		MERCY_ASSIST: Balance.get_b("ai.mercy_assist_enabled"),
		HUD_SCALE: 100,
		BLINK: true,
		RUNNER_LETTERS: false,
		SUBTITLES: false,
		VIBRATION: true,
		CAMERA_SHAKE: true,
		REFLECTIONS: true,
		DETAILED_TEXTURES: true,
		CONTROLS: {},
		LANGUAGE: "es",
	}


## Porcentaje → dB del bus. Curva cuadrática: la mitad del recorrido suena a la mitad.
static func volume_db(percent: int) -> float:
	if percent <= 0:
		return SILENT_DB
	var gain: float = clampf(float(percent) / VOLUME_MAX, 0.0, 1.0)
	return linear_to_db(gain * gain)


## Modo de ventana que pide el ajuste, dado el actual. En ventana no se toca una ventana
## que el usuario maximizó: solo se sale de la pantalla completa.
static func window_mode_for(fullscreen: bool,
		current: DisplayServer.WindowMode) -> DisplayServer.WindowMode:
	var is_full: bool = (current == DisplayServer.WINDOW_MODE_FULLSCREEN
			or current == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
	if fullscreen:
		return current if is_full else DisplayServer.WINDOW_MODE_FULLSCREEN
	return DisplayServer.WINDOW_MODE_WINDOWED if is_full else current


func get_value(key: StringName) -> Variant:
	return _values[key]


## Factor por el que se dibuja el HUD (0,75–1,5).
func hud_scale() -> float:
	return _values[HUD_SCALE] / 100.0


func volume(key: StringName) -> int:
	return _values[key]


func flag(key: StringName) -> bool:
	return _values[key]


## Cambia un ajuste, lo aplica y lo guarda. Un valor inválido se ignora.
func set_value(key: StringName, value: Variant) -> void:
	if not _values.has(key):
		return
	var clean: Variant = _sanitize(key, value)
	if clean == null or clean == _values[key]:
		return
	_values[key] = clean
	_apply_key(key)
	save()
	changed.emit(key)


## Vuelve a los valores de fábrica sin tocar el disco ni aplicar nada.
func reset() -> void:
	_values = defaults()


## Lee el archivo. Devuelve si se pudo usar; si no, quedan los valores por defecto.
func load_from_disk() -> bool:
	reset()
	if not FileAccess.file_exists(path):
		return false
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return false
	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK or not json.data is Dictionary:
		push_warning("Ajustes ilegibles en %s: se usan los valores por defecto." % path)
		return false
	var data: Dictionary = json.data
	var version: Variant = data.get(VERSION_KEY)
	if not (version is float or version is int) or int(version) != SCHEMA_VERSION:
		push_warning("Ajustes de otra versión en %s: se usan los valores por defecto." % path)
		return false
	for key: StringName in _values.keys():
		var clean: Variant = _sanitize(key, data.get(String(key)))
		if clean != null:
			_values[key] = clean
	return true


func save() -> bool:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_warning("No se pudieron guardar los ajustes en %s." % path)
		return false
	var data: Dictionary = {VERSION_KEY: SCHEMA_VERSION}
	for key: StringName in _values.keys():
		data[String(key)] = _values[key]
	file.store_string(JSON.stringify(data, "\t"))
	return true


## Lleva todos los ajustes al motor (buses de audio y ventana).
func apply() -> void:
	for key: StringName in _values.keys():
		_apply_key(key)


func _apply_key(key: StringName) -> void:
	if VOLUME_BUSES.has(key):
		var percent: int = _values[key]
		for bus: StringName in VOLUME_BUSES[key]:
			var index: int = AudioServer.get_bus_index(bus)
			if index >= 0:
				AudioServer.set_bus_volume_db(index, volume_db(percent))
				AudioServer.set_bus_mute(index, percent <= 0)
	elif key == FULLSCREEN:
		window_mode_applier.call(flag(FULLSCREEN))
	elif key == LANGUAGE:
		TranslationServer.set_locale(_values[LANGUAGE])
	elif key == CONTROLS:
		ControlBindings.apply(_values[CONTROLS])
	# Los demás no tocan el motor: cada quien lee el suyo y escucha `changed`.


## Valor válido para `key` o null si `value` no sirve.
func _sanitize(key: StringName, value: Variant) -> Variant:
	if VOLUME_BUSES.has(key) or key == HUD_SCALE:
		if not (value is float or value is int) or is_nan(float(value)):
			return null
		if key == HUD_SCALE:
			return clampi(roundi(float(value)), HUD_SCALE_MIN, HUD_SCALE_MAX)
		return clampi(roundi(float(value)), 0, VOLUME_MAX)
	if key == LANGUAGE:
		return value if value is String and LANGUAGES.has(value) else null
	if key == CONTROLS:
		return ControlBindings.sanitize(value)
	return value if value is bool else null


func _set_window_mode(fullscreen: bool) -> void:
	var current: DisplayServer.WindowMode = DisplayServer.window_get_mode()
	var wanted: DisplayServer.WindowMode = window_mode_for(fullscreen, current)
	if wanted != current:
		DisplayServer.window_set_mode(wanted)
