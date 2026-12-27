class_name ThemePlayer
extends AudioStreamPlayer
## Toca la música propia (ThemeSynth) y suma o quita capas según la partida. Solo escucha.
## Si el jugador puso archivos en `user://music/`, calla: mandan los suyos.

enum Mood { CALM, READY, ROUND, FIGHT, QUOTA, QUOTA_FIGHT, DOWN, PURGE }

const L := ThemeSynth.Layer
## Tabla de arreglo. Pelear y cumplir la cuota suman gente; destruido o en la Purga no queda
## ninguna capa con pulso (CHARANGO, BOMBO, BASS, ANSWER). Ninguna capa está en todas.
const ARRANGEMENT: Dictionary = {
	Mood.CALM: [L.PAD, L.QUENA],
	Mood.READY: [L.PAD, L.QUENA, L.CHARANGO],
	Mood.ROUND: [L.PAD, L.CHARANGO, L.BOMBO],
	Mood.FIGHT: [L.QUENA, L.CHARANGO, L.BOMBO, L.BASS],
	Mood.QUOTA: [L.PAD, L.CHARANGO, L.BOMBO, L.ANSWER],
	Mood.QUOTA_FIGHT: [L.QUENA, L.CHARANGO, L.BOMBO, L.BASS, L.ANSWER],
	Mood.DOWN: [L.PAD, L.FAR],
	Mood.PURGE: [L.DRONE, L.FAR],
}
const PULSE: Array[ThemeSynth.Layer] = [L.CHARANGO, L.BOMBO, L.BASS, L.ANSWER]
## Quien entra lo hace sin prisa; quien sale, y sobre todo el pulso, se nota.
const FADE_IN_S := 0.5
const FADE_OUT_S := 0.35
## La pelea dura en la música este rato desde el último golpe dado o recibido.
const FIGHT_HOLD_S := 7.0

var mood: Mood = Mood.CALM
var round_state: int = RoundManager.State.LOADING
var has_quota: bool = false
var fight_left_s: float = 0.0
var _gains: Array[float] = []
var _stack: AudioStreamSynchronized


func _ready() -> void:
	bus = AudioDirector.BUS_MUSIC
	volume_db = MusicPlayer.MUSIC_DB
	process_mode = Node.PROCESS_MODE_ALWAYS
	_gains.resize(L.size())
	_gains.fill(0.0)


## `purge` manda sobre todo; después, estar destruido.
static func mood_for(state: int, alive: bool, quota: bool, fighting: bool) -> Mood:
	if state == RoundManager.State.PURGE:
		return Mood.PURGE
	if not alive:
		return Mood.DOWN
	if state == RoundManager.State.COUNTDOWN:
		return Mood.READY
	if state == RoundManager.State.PLAYING:
		if quota:
			return Mood.QUOTA_FIGHT if fighting else Mood.QUOTA
		return Mood.FIGHT if fighting else Mood.ROUND
	# Fuera de una ronda (menú, presentación, resultados), calma; en un campo de práctica
	# sin rondas, pelear también suma.
	return Mood.FIGHT if fighting and state == RoundManager.State.LOADING else Mood.CALM


## `real_s` es tiempo de reloj. `player_files`: el jugador trajo su música.
func tick(real_s: float, listener: Runner, player_files: bool) -> void:
	if player_files:
		if playing:
			stop()
		return
	fight_left_s = maxf(0.0, fight_left_s - real_s)
	if listener == null:
		reset()
	mood = mood_for(round_state, listener == null or not listener.health.destroyed,
			has_quota, fight_left_s > 0.0)
	if not playing and not _start():
		return
	var wanted: Array = ARRANGEMENT[mood]
	for id: int in range(_gains.size()):
		var target: float = 1.0 if id in wanted else 0.0
		var fade_s: float = FADE_IN_S if target > _gains[id] else FADE_OUT_S
		_gains[id] = move_toward(_gains[id], target, real_s / fade_s)
		_stack.set_sync_stream_volume(id, linear_to_db(
				maxf(_gains[id] * ThemeSynth.GAINS[id], AudioDirector.SILENT_GAIN * 0.1)))


## Nadie escucha (menú): se olvida la partida anterior.
func reset() -> void:
	round_state = RoundManager.State.LOADING
	has_quota = false
	fight_left_s = 0.0


func layer_gain(id: ThemeSynth.Layer) -> float:
	return _gains[id]


func note_fight() -> void:
	fight_left_s = FIGHT_HOLD_S


func note_round_state(state: int) -> void:
	round_state = state
	if state == RoundManager.State.INTRO:
		has_quota = false
		fight_left_s = 0.0


## La música se escribe en un hilo; hasta que está entera no suena nada.
func _start() -> bool:
	if not is_inside_tree() or not ThemeSynth.is_ready():
		return false
	if _stack == null:
		_stack = ThemeSynth.make_stream()
		stream = _stack
	play()
	return true
