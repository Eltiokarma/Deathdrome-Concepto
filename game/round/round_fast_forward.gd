class_name RoundFastForward
extends Node
## Espera acelerada. Cuando el jugador ya salió de la ronda (escapó, se quedó sin vidas o lo
## alcanzó la Purga), la ronda sigue para los bots: en vez de hacerle esperar a velocidad
## normal, el juego corre a `round.spectate_time_scale`. La acción «jump» alterna entre
## acelerado y normal. Solo actúa tras `watch`: las partidas lanzadas desde el menú.

const FONT_PX := 22
const OUTLINE_PX := 6
const BOTTOM_MARGIN_PX := 72.0

@export var manager_path: NodePath
@export var progress_path: NodePath
@export var resolution_path: NodePath

## Runner del jugador; null mientras no haya partida que vigilar.
var player: Runner
## El jugador puede volver a la velocidad normal para mirar; se rearma en cada ronda.
var wanted: bool = true
## Runner al que sigue la cámara de la espera; lo pone MatchSpectator. Solo es para el aviso.
var watched: Runner
var hint := Label.new()
var _fast: bool = false
## Reloj y pasos de física que había al acelerar: es a lo que se vuelve.
var _normal_scale: float = 1.0
var _normal_ticks: int = 60
@onready var manager: RoundManager = get_node(manager_path)
@onready var progress: RoundProgress = get_node(progress_path)
@onready var resolution: RoundResolution = get_node(resolution_path)


func _ready() -> void:
	var layer := CanvasLayer.new()
	layer.name = "FastForwardLayer"
	add_child(layer)
	hint.name = "Hint"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_color_override("font_outline_color", Color.BLACK)
	hint.add_theme_constant_override("outline_size", OUTLINE_PX)
	hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	hint.offset_top = -BOTTOM_MARGIN_PX
	hint.offset_bottom = -BOTTOM_MARGIN_PX + FONT_PX * 1.6
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.hide()
	layer.add_child(hint)
	EventBus.round_intro_started.connect(_on_intro)
	EventBus.round_state_changed.connect(_on_state)


func _exit_tree() -> void:
	_set_fast(false)


func _process(_delta: float) -> void:
	refresh()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("jump") and is_waiting():
		wanted = not wanted
		refresh()
		get_viewport().set_input_as_handled()


## Empieza a vigilar al jugador de una partida.
func watch(human: Runner) -> void:
	player = human
	wanted = true
	refresh()


## El jugador ya no puede hacer nada en esta ronda y la ronda sigue.
func is_waiting() -> bool:
	if not is_instance_valid(player):
		return false
	if manager.state not in [RoundManager.State.PLAYING, RoundManager.State.PURGE]:
		return false
	if resolution.has_escaped(player):
		return true
	# Destruido sin vuelta: sin vidas o, en la Purga, sin reaparición.
	return player.health.destroyed and (manager.state == RoundManager.State.PURGE
			or progress.is_eliminated(player))


## Ajusta el reloj del motor y el aviso a la situación de este instante.
func refresh() -> void:
	var waiting: bool = is_waiting()
	var factor: float = maxf(1.0, Balance.get_f("round.spectate_time_scale"))
	_set_fast(waiting and wanted)
	hint.visible = waiting
	hint.add_theme_font_size_override("font_size", roundi(FONT_PX * UserSettings.hud_scale()))
	if not waiting:
		return
	var key: String = ControlBindings.label(&"jump")
	if wanted:
		hint.text = tr("RONDA ACELERADA ×%d · %s: velocidad normal") % [roundi(factor), key]
	else:
		hint.text = tr("LA RONDA SIGUE PARA LOS BOTS · %s: acelerar ×%d") % [
				key, roundi(factor)]
	if is_instance_valid(watched) and watched.stats != null:
		hint.text = tr("MIRAS A %s · %s") % [watched.stats.display_name.to_upper(), hint.text]


## Solo toca el motor al cambiar de modo, y al volver deja lo que encontró: no pisa un
## `--time-scale` de quien depura. El motor estira cada paso de física con `time_scale`;
## subiendo los pasos por segundo en la misma proporción, cada paso sigue simulando lo
## mismo que a velocidad normal: la ronda acelerada se juega igual, solo que más deprisa.
func _set_fast(fast: bool) -> void:
	if fast == _fast:
		return
	_fast = fast
	if not fast:
		Engine.time_scale = _normal_scale
		Engine.physics_ticks_per_second = _normal_ticks
		return
	_normal_scale = Engine.time_scale
	_normal_ticks = Engine.physics_ticks_per_second
	var factor: float = maxf(1.0, Balance.get_f("round.spectate_time_scale"))
	Engine.time_scale = _normal_scale * factor
	Engine.physics_ticks_per_second = roundi(_normal_ticks * factor)


func _on_intro(_domain: int, _round: int, _quota: int) -> void:
	wanted = true
	refresh()


func _on_state(_state: int) -> void:
	refresh()
