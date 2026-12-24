class_name KillFeed
extends Control
## docs/05: registro de bajas. Solo ESCUCHA a EventBus. Cada línea vive unos segundos y se
## desvanece; se conservan las últimas `MAX_LINES`. Los nombres van en el color del Runner.

const MAX_LINES := 5
const LINE_LIFETIME_S := 6.0
const FADE_S := 1.5
const WIDTH_PX := 350.0
const LINE_HEIGHT_PX := 22.0
const FONT_SIZE := 15
const PADDING_PX := 8.0
const BACK_COLOR := Color(0.03, 0.04, 0.06, 0.6)
const PLAIN_COLOR := Color(0.85, 0.86, 0.9)
const ESCAPE_COLOR := Color(0.55, 1.0, 0.6)
const OUT_COLOR := Color(1.0, 0.4, 0.35)
const WEAPON_NAMES := {
	&"laser": "láser",
	&"missile": "misil",
	&"shockwave": "onda de choque",
	&"barrier": "barrera",
	&"ram": "embestida",
	&"drainer": "drenador",
	&"ion_whip": "látigo iónico",
	&"shield": "escudo",
	&"repair_kit": "reparación",
	&"decoy": "señuelo",
	&"armor_shell": "blindaje",
	&"tower": "torre de fusión",
	&"purge": "Purga",
}
## Muertes sin asesino: texto que sigue al nombre de la víctima.
const UNATTRIBUTED := {
	&"purge": "cayó en la Purga",
	&"tower": "fue alcanzado por una torre",
	&"fall": "cayó al vacío",
	&"barrier": "se estrelló contra una barrera",
}
const UNATTRIBUTED_DEFAULT := "fue destruido"
const SELF_TEXT := "se destruyó"
const MERCY_TEXT := "remató al piloto de"
const ESCAPED_TEXT := "escapó"
const ELIMINATED_TEXT := "eliminado"
const ARROW := "→"

var _entries: Array[Dictionary] = []
var _seen_lives: Dictionary = {}
var _seen_mercy: Dictionary = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(WIDTH_PX, LINE_HEIGHT_PX * MAX_LINES + PADDING_PX * 2.0)
	EventBus.runner_destroyed.connect(_on_destroyed)
	EventBus.mercy_kill.connect(_on_mercy)
	EventBus.runner_escaped.connect(_on_escaped)
	EventBus.runner_eliminated.connect(_on_eliminated)
	EventBus.round_intro_started.connect(_on_intro)
	set_process(false)
	hide()


func _process(delta: float) -> void:
	advance(delta)


## Envejece las líneas y retira las vencidas. Público para las pruebas.
func advance(delta: float) -> void:
	for entry: Dictionary in _entries:
		entry.age += delta
	_entries = _entries.filter(func(entry: Dictionary) -> bool:
		return entry.age < LINE_LIFETIME_S)
	_refresh()


## Líneas visibles, de la más antigua a la más reciente.
func lines() -> Array[String]:
	var texts: Array[String] = []
	for entry: Dictionary in _entries:
		texts.append(entry.text)
	return texts


## Opacidad de la línea `index` (1 recién llegada, 0 al vencer).
func line_alpha(index: int) -> float:
	return clampf((LINE_LIFETIME_S - _entries[index].age) / FADE_S, 0.0, 1.0)


static func weapon_name(weapon_id: StringName) -> String:
	if WEAPON_NAMES.has(weapon_id):
		return TranslationServer.translate(WEAPON_NAMES[weapon_id])
	return str(weapon_id).replace("_", " ")


func _push(parts: Array) -> void:
	var text: String = ""
	for part: Array in parts:
		text += part[0]
	_entries.append({"parts": parts, "text": text, "age": 0.0})
	while _entries.size() > MAX_LINES:
		_entries.pop_front()
	_refresh()


func _refresh() -> void:
	visible = not _entries.is_empty()
	set_process(visible)
	queue_redraw()


func _name_part(runner: Runner) -> Array:
	if runner.stats == null:
		return [str(runner.runner_id), Color.WHITE]
	return [runner.stats.display_name, runner.stats.color]


func _on_destroyed(victim: Runner, killer: Runner, weapon_id: StringName) -> void:
	if not is_instance_valid(victim):
		return
	# Una muerte puede publicarse más de una vez: se anota una sola línea por vida.
	var id: int = victim.get_instance_id()
	if victim.health != null:
		if _seen_lives.get(id, -1) == victim.health.life_id:
			return
		_seen_lives[id] = victim.health.life_id
	if killer == victim:
		_push([_name_part(victim), [" " + tr(SELF_TEXT), PLAIN_COLOR]])
	elif is_instance_valid(killer):
		_push([_name_part(killer), [" %s " % ARROW, PLAIN_COLOR], _name_part(victim),
				[" · " + weapon_name(weapon_id), PLAIN_COLOR]])
	else:
		_push([_name_part(victim),
				[" " + tr(UNATTRIBUTED.get(weapon_id, UNATTRIBUTED_DEFAULT)), PLAIN_COLOR]])


func _on_mercy(killer: Runner, victim_owner: Runner) -> void:
	if not is_instance_valid(killer) or not is_instance_valid(victim_owner):
		return
	var id: int = victim_owner.get_instance_id()
	if victim_owner.health != null:
		if _seen_mercy.get(id, -1) == victim_owner.health.life_id:
			return
		_seen_mercy[id] = victim_owner.health.life_id
	_push([_name_part(killer), [" %s " % tr(MERCY_TEXT), PLAIN_COLOR],
			_name_part(victim_owner)])


func _on_escaped(runner: Runner, _time_left: float) -> void:
	if is_instance_valid(runner):
		_push([_name_part(runner), [" " + tr(ESCAPED_TEXT), ESCAPE_COLOR]])


func _on_eliminated(runner: Runner) -> void:
	if is_instance_valid(runner):
		_push([_name_part(runner), [" " + tr(ELIMINATED_TEXT), OUT_COLOR]])


func _on_intro(_domain: int, _round: int, _quota: int) -> void:
	_entries.clear()
	_seen_lives.clear()
	_seen_mercy.clear()
	_refresh()


func _draw() -> void:
	var font: Font = get_theme_default_font()
	for index: int in range(_entries.size()):
		var entry: Dictionary = _entries[index]
		var alpha: float = line_alpha(index)
		var width: float = font.get_string_size(entry.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0,
				FONT_SIZE).x
		var top: float = LINE_HEIGHT_PX * index
		var left: float = WIDTH_PX - width - PADDING_PX
		draw_rect(Rect2(left - PADDING_PX, top, width + PADDING_PX * 2.0, LINE_HEIGHT_PX - 2.0),
				Color(BACK_COLOR.r, BACK_COLOR.g, BACK_COLOR.b, BACK_COLOR.a * alpha))
		for part: Array in entry.parts:
			var color: Color = part[1]
			color.a *= alpha
			draw_string(font, Vector2(left, top + LINE_HEIGHT_PX * 0.72), part[0],
					HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, color)
			left += font.get_string_size(part[0], HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE).x
