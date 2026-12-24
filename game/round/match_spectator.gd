class_name MatchSpectator
extends Node
## Cámara de la espera: con el jugador ya fuera de la ronda sigue de cerca a un bot, el que
## pelea si hay alguno. La vista general quedaba a más de 500 m y los sonidos del mundo se
## cortan a 85–200 m: la espera era muda. Solo mira; no toca la ronda ni a los bots.

## La cámara de la espera pasa a ser la activa: el nivel aparta lo que la taparía.
signal started()

## Segundos de reloj real con cada bot: con los de juego, a ×4 cambiaría cada segundo y medio.
const SWITCH_S := 8.0
## Con el bot destruido, lo que se queda mirando la explosión antes de pasar a otro.
const LINGER_S := 1.2
## A quien cae sin vidas se le deja ver su propia explosión antes de llevarlo con un bot.
const DEATH_VIEW_S := 1.5

var fast_forward: RoundFastForward
## Devuelve los bots de la partida (el director nace después que este nodo).
var bots_source: Callable
var camera := BotsPreviewCamera.new()
var watching: bool = false
var _wait_s: float = 0.0


func _ready() -> void:
	camera.name = "SpectatorCamera"
	camera.fov = 65.0
	camera.real_time = true
	camera.show_label = false
	camera.switch_s = SWITCH_S
	camera.chase_only = true
	camera.linger_s = LINGER_S
	add_child(camera)
	camera.set_physics_process(false)


func _process(delta: float) -> void:
	refresh(delta / maxf(Engine.time_scale, 0.01))


## Entra o sale de la espera según el estado de la ronda; `real_s`, reloj de quien mira.
func refresh(real_s: float) -> void:
	if not fast_forward.is_waiting():
		stop()
		return
	_wait_s += real_s
	if not watching and (_wait_s >= DEATH_VIEW_S or not fast_forward.player.health.destroyed):
		_start()
	if watching and is_instance_valid(camera.followed):
		fast_forward.watched = camera.followed


func stop() -> void:
	_wait_s = 0.0
	if not watching:
		return
	watching = false
	fast_forward.watched = null
	camera.set_physics_process(false)


## Sin bots vivos no hay a quién seguir: se queda la vista que hubiera.
func _start() -> void:
	camera.bots = bots_source.call()
	if not camera.start():
		return
	watching = true
	camera.set_physics_process(true)
	camera.make_current()
	started.emit()
