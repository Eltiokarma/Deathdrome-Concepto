class_name AudioDirector
extends Node
## PUR-073: escucha EventBus y el estado público de los Runners y lo convierte en sonido.
## Solo escucha: nunca cambia el estado del juego ni cuelga nodos de los Runners (sus
## reproductores viven aquí y siguen la posición de cada uno).
## Mezcla conservadora: el motor del jugador presente, los ajenos discretos y solo los más
## cercanos; los avisos (fijación, Purga, cuenta atrás) van sin posición y por encima.

## Sonó un aviso o un sonido de interfaz sin posición: lo escuchan los subtítulos.
signal ui_sound(id: StringName, bus: StringName)

## De lo primero que se calla a lo último. La sirena de la Purga no la corta nadie.
enum Rank { BUTTON, HIT, WARNING, SIREN }

const BUS_MUSIC: StringName = &"Música"
const BUS_SFX: StringName = &"SFX"
const BUS_WARNINGS: StringName = &"Avisos"
const BUS_UI: StringName = &"UI"
const BUSES: Array[StringName] = [BUS_MUSIC, BUS_SFX, BUS_WARNINGS, BUS_UI]

## Límite de sonidos sueltos a la vez. Al llenarse, en el mundo cede el más antiguo; en los que
## no tienen posición, el que menos importa (Rank) y, entre iguales, el más antiguo.
const MAX_WORLD_VOICES := 12
const MAX_UI_VOICES := 6
## Margen sobre la duración del sonido antes de liberar un reproductor que no avisó.
const VOICE_MARGIN_S := 0.25
const SFX_CEILING_DB := -3.0
const SILENT_DB := -80.0
const SILENT_GAIN := 0.0005

const WORLD_UNIT_SIZE_M := 7.0
const WORLD_MAX_DISTANCE_M := 85.0
const FAR_MAX_DISTANCE_M := 200.0
const WORLD_DB := -5.0
const EXPLOSION_DB := -1.0
const FUSION_TOWER_DB := 3.0
const BARRIER_DB := -9.0
const IMPACT_DB := -10.0
const UI_DB := -9.0
const WARNING_DB := -7.0
const SIREN_DB := -5.0

## Motores: el tono lo decide EngineSynth (marchas y masa); aquí, cuánto suenan.
const ENGINE_LOCAL_IDLE_GAIN := 0.07
const ENGINE_LOCAL_TOP_GAIN := 0.18
const ENGINE_REMOTE_IDLE_GAIN := 0.035
const ENGINE_REMOTE_TOP_GAIN := 0.1
const ENGINE_UNIT_SIZE_M := 4.0
const ENGINE_MAX_DISTANCE_M := 45.0
## Sin gas el motor afloja; en el corte de un cambio de marcha, más.
const ENGINE_COAST_GAIN := 0.75
const ENGINE_SHIFT_GAIN := 0.5
## Un golpe cerca del jugador aparta los motores este rato (docs/09 §5).
const ENGINE_HIT_GAIN := 0.35
const ENGINE_HIT_S := 0.2
const ENGINE_HIT_FADE_S := 0.015
const BLAST_NEAR_M := 30.0
## Desde esta distancia, los sonidos grandes suenan en su versión lejana.
const FAR_FROM_M := 35.0
## Motores ajenos audibles a la vez: los más cercanos al oyente.
const MAX_REMOTE_ENGINES := 3
const LASER_LOCAL_GAIN := 0.2
const LASER_REMOTE_GAIN := 0.16
const LASER_UNIT_SIZE_M := 5.0
const LASER_MAX_DISTANCE_M := 60.0
## El láser sube de tono con la rampa de daño (docs/09 §5).
const LASER_RAMP_PITCH := 1.5
## Constante de tiempo del suavizado de volumen de los bucles: sin clics al entrar o salir.
const LOOP_FADE_S := 0.05

## Aviso de fijación: pitido que se acelera según avanza la fijación del atacante.
const LOCK_BEEP_SLOW_S := 0.42
const LOCK_BEEP_FAST_S := 0.11
const FINAL_SECONDS := 5
const BARRIER_DEPLOY_GAP_S := 0.6
const HIT_GAP_S := 0.14
## Fuerza de los golpes (0..1): daño y velocidad que cuentan como golpe a fondo.
const HIT_FULL_DAMAGE := 40.0
const HIT_FULL_MPS := 28.0
## Por debajo de estas velocidades, apoyarse en un muro o posarse no suena.
const WALL_MIN_MPS := 6.0
const LAND_MIN_MPS := 5.0
const CRASH_GAP_S := 0.25
const CRASH_DB := -12.0
## Los sonidos de armas y explosiones cambian un poco de tono: nunca dos iguales.
const PITCH_SPREAD := 0.06
const CHARGE_PITCH_MIN := 0.5
const CHARGE_PITCH_MAX := 2.0
## Los avisos bajan la música mientras suenan (docs/09 §5).
const MUSIC_DUCK_DB := -9.0
const MUSIC_DUCK_FADE_S := 0.15
## Una explosión cercana no suena más fuerte: el fondo (música y ambiente) le hace sitio. Baja
## enseguida, espera y vuelve en curva. Con un aviso a la vez manda el que más baja; no se suman.
const BLAST_DUCK_DB := -6.0
const BLAST_DUCK_ATTACK_S := 0.1
const BLAST_DUCK_HOLD_S := 0.4
const BLAST_DUCK_BACK_S := 0.35
## Con el juego acelerado (espera a ×4) los sucesos llegan mucho más seguidos: los sonidos
## del mundo y los motores bajan, y el mismo sonido no se repite antes de este rato. Avisos e
## interfaz (sirena de la Purga, últimos segundos) no se tocan: es lo que hay que oír.
const FAST_DUCK_DB := -8.0
const FAST_REPEAT_GAP_S := 0.3
## Al cerrar se espera a que el hilo de mezcla complete estas pasadas, con un tope de tiempo.
const EXIT_DRAIN_MIXES := 2
const EXIT_DRAIN_MAX_MS := 400
const EXIT_DRAIN_POLL_MS := 5

## Jugador al que se le dan los avisos; si es null se deduce (PlayerInput o cámara activa).
var player: Runner
## Reproductor de `user://music/`; solo lo lleva el director global (autoload).
var music: MusicPlayer
## Música propia, ambiente por área e hilo que los escribe; también solo en el global.
var theme: ThemePlayer
var ambience: AmbiencePlayer
var bank: SoundBank
## Eco de la zona de quien escucha: por él pasan los sonidos sueltos del mundo.
var echo := RoomEcho.new()
var _world_voices: Array[AudioStreamPlayer3D] = []
var _ui_voices: Array[AudioStreamPlayer] = []
var _runner_voices: Dictionary = {}
## Atacantes que fijan al jugador, por id de instancia: pueden liberarse sin avisar.
var _lockers: Dictionary = {}
var _lock_beep_left: float = 0.0
var _countdown_left: float = -1.0
var _last_clock_second: int = -1
var _engine_hit_s: float = 0.0
var _engine_hit_gain: float = 1.0
var _warning_duck_db: float = 0.0
var _blast_hold_s: float = 0.0
## Lo que baja ahora el fondo por una explosión cercana, en dB.
var _blast_duck_db: float = 0.0
## Azar propio: usar el global cambiaría las simulaciones de bots con semilla.
var _rng := RandomNumberGenerator.new()
## Con el juego acelerado: segundos que faltan para poder repetir cada sonido del mundo.
var _fast_gaps: Dictionary = {}


## Bucles y relojes por Runner. Los reproductores son hijos del director, no del Runner.
class RunnerVoice:
	extends RefCounted
	var runner: Runner
	var engine: AudioStreamPlayer3D
	var gearbox := EngineSynth.Gearbox.new()
	var on_wall: bool = false
	var fall_mps: float = 0.0
	var crash_gap_s: float = 0.0
	var laser: AudioStreamPlayer3D
	var contact := ContactVoice.new()
	var engine_gain: float = 0.0
	var laser_gain: float = 0.0
	var ramp_s: float = 0.0
	var local: bool = false
	var configured: bool = false
	var charging: bool = false
	var charge_voice: AudioStreamPlayer3D
	var drawing: bool = false
	var deploy_gap_s: float = 0.0
	var hit_gap_s: float = 0.0


func _ready() -> void:
	# Con el juego en pausa el director sigue vivo para apagar los bucles.
	process_mode = Node.PROCESS_MODE_ALWAYS
	ensure_buses()
	if get_parent() == get_tree().root:
		music = MusicPlayer.new()
		music.name = "MusicPlayer"
		add_child(music)
		theme = ThemePlayer.new()
		theme.name = "ThemePlayer"
		add_child(theme)
		ambience = AmbiencePlayer.new()
		ambience.name = "AmbiencePlayer"
		add_child(ambience)
		bank = SoundBank.new()
		bank.start(not music.has_tracks())
	EventBus.secondary_fired.connect(_on_secondary_fired)
	EventBus.shockwave_canceled.connect(_on_shockwave_canceled)
	EventBus.runner_destroyed.connect(_on_runner_destroyed)
	EventBus.runner_damaged.connect(_on_runner_damaged)
	EventBus.pickup_collected.connect(_on_pickup_collected)
	EventBus.lock_started.connect(_on_lock_started)
	EventBus.lock_lost.connect(_on_lock_lost)
	EventBus.purge_started.connect(_on_purge_started)
	EventBus.quota_reached.connect(_on_quota_reached)
	EventBus.runner_escaped.connect(_on_runner_escaped)
	EventBus.runner_teleported.connect(_on_runner_teleported)
	EventBus.fusion_tower_detonated.connect(_on_fusion_tower_detonated)
	EventBus.antigrav_started.connect(_on_antigrav_started)
	EventBus.antigrav_ended.connect(_on_antigrav_ended)
	EventBus.defense_used.connect(_on_defense_used)
	EventBus.shield_broken.connect(_on_shield_broken)
	EventBus.round_state_changed.connect(_on_round_state_changed)
	EventBus.round_started.connect(_on_round_started)
	EventBus.round_clock_tick.connect(_on_round_clock_tick)


func _process(delta: float) -> void:
	if bank != null:
		bank.tick()
	tick(delta)


## Al cerrar se apaga todo: un sonido en marcha deja su reproducción viva en la mezcla
## y Godot avisa de instancias sin liberar.
func _exit_tree() -> void:
	if bank != null:
		bank.stop()
	for node: Node in find_children("*", "", true, false):
		if node is AudioStreamPlayer or node is AudioStreamPlayer3D:
			node.stop()
			node.stream = null
	# El hilo de mezcla suelta las reproducciones en su siguiente pasada. Un margen fijo se
	# quedaba corto con la máquina cargada: se cuentan las pasadas que de verdad completa.
	var mixes: int = 0
	var waited_ms: int = 0
	var since_mix: float = AudioServer.get_time_since_last_mix()
	while mixes < EXIT_DRAIN_MIXES and waited_ms < EXIT_DRAIN_MAX_MS:
		OS.delay_msec(EXIT_DRAIN_POLL_MS)
		waited_ms += EXIT_DRAIN_POLL_MS
		var now: float = AudioServer.get_time_since_last_mix()
		if now < since_mix:
			mixes += 1
		since_mix = now


## Buses de docs/09 §5 (Master → Música, SFX, Avisos, UI), creados si el proyecto no los trae.
static func ensure_buses() -> void:
	for bus: StringName in BUSES:
		if AudioServer.get_bus_index(bus) >= 0:
			continue
		AudioServer.add_bus()
		var index: int = AudioServer.bus_count - 1
		AudioServer.set_bus_name(index, bus)
		AudioServer.set_bus_send(index, &"Master")
		if bus == BUS_SFX:
			# Varias explosiones a la vez no pueden saturar la salida.
			var limiter := AudioEffectHardLimiter.new()
			limiter.ceiling_db = SFX_CEILING_DB
			AudioServer.add_bus_effect(index, limiter)
	RoomEcho.ensure_bus(BUS_SFX)


static func speed_ratio(runner: Runner) -> float:
	var speed: float = Vector2(runner.velocity.x, runner.velocity.z).length()
	return speed / maxf(runner.stats.max_speed_mps, 0.01)


## El juego corre más deprisa que el reloj. Los sonidos no: duran lo mismo y a su tono.
static func is_fast() -> bool:
	return Engine.time_scale > 1.0


## Avanza bucles, pitidos y limpieza. `_process` lo llama; las pruebas, a mano. `delta` es
## tiempo de juego; lo que mide sonido va en tiempo real, que es como suena. Con el de juego,
## a ×4 cada sonido se cortaba a la cuarta parte de su duración.
func tick(delta: float) -> void:
	if not is_finite(delta) or delta <= 0.0:
		return
	var real_s: float = delta / maxf(Engine.time_scale, 0.01)
	_expire(_world_voices, real_s)
	_expire(_ui_voices, real_s)
	_tick_fast_gaps(real_s)
	var listener: Runner = listener_runner()
	_update_runner_voices(real_s, listener)
	_duck_music(real_s)
	if theme != null:
		theme.tick(real_s, listener, music.has_tracks())
		ambience.tick(real_s, listener)
		echo.tick(ambience.area_of(listener), real_s)
	if get_tree().paused:
		return
	_tick_lock_warning(real_s)
	_tick_countdown(delta)


func _tick_fast_gaps(real_s: float) -> void:
	for id: StringName in _fast_gaps.keys():
		_fast_gaps[id] -= real_s
		if _fast_gaps[id] <= 0.0:
			_fast_gaps.erase(id)


## Sonido suelto en un punto del mundo; lejos suena su versión lejana, si tiene.
## Devuelve el reproductor, o null si no hay sonido o si, con el juego acelerado, el mismo
## acaba de sonar.
func play_at(id: StringName, point: Vector3, volume_db: float = WORLD_DB,
		pitch: float = 1.0, max_distance_m: float = WORLD_MAX_DISTANCE_M) -> AudioStreamPlayer3D:
	var sound: AudioStreamWAV = SfxSynth.stream(id)
	if id in SfxSynth.FAR_IDS and _ear_distance(point) > FAR_FROM_M:
		sound = SfxSynth.far_stream(id)
	return _start_world(id, sound, point, volume_db, pitch, max_distance_m)


func _start_world(id: StringName, sound: AudioStreamWAV, point: Vector3, volume_db: float,
		pitch: float, max_distance_m: float = WORLD_MAX_DISTANCE_M) -> AudioStreamPlayer3D:
	if sound == null or not is_inside_tree():
		return null
	if is_fast():
		if _fast_gaps.has(id):
			return null
		_fast_gaps[id] = FAST_REPEAT_GAP_S
	while _world_voices.size() >= MAX_WORLD_VOICES:
		_release(_world_voices, _world_voices[0])
	var voice := AudioStreamPlayer3D.new()
	voice.stream = sound
	voice.bus = RoomEcho.BUS
	voice.volume_db = volume_db + (FAST_DUCK_DB if is_fast() else 0.0)
	voice.pitch_scale = pitch
	voice.unit_size = WORLD_UNIT_SIZE_M
	voice.max_distance = max_distance_m
	voice.set_meta(&"left_s", sound.get_length() / pitch + VOICE_MARGIN_S)
	add_child(voice)
	voice.global_position = point
	voice.finished.connect(_release.bind(_world_voices, voice))
	_world_voices.append(voice)
	voice.play()
	return voice


## Sonido de interfaz o aviso: sin posición, siempre audible.
func play_ui(id: StringName, bus: StringName = BUS_UI,
		volume_db: float = UI_DB) -> AudioStreamPlayer:
	return _start_ui(id, SfxSynth.stream(id), bus, volume_db)


func _start_ui(id: StringName, sound: AudioStreamWAV, bus: StringName, volume_db: float,
		pitch: float = 1.0) -> AudioStreamPlayer:
	if sound == null or not is_inside_tree():
		return null
	var rank: Rank = rank_of(id, bus)
	if not _make_room_for(rank):
		return null
	var voice := AudioStreamPlayer.new()
	voice.stream = sound
	voice.bus = bus
	voice.set_meta(&"rank", rank)
	voice.volume_db = volume_db
	voice.pitch_scale = pitch
	voice.set_meta(&"left_s", sound.get_length() / pitch + VOICE_MARGIN_S)
	add_child(voice)
	voice.finished.connect(_release.bind(_ui_voices, voice))
	_ui_voices.append(voice)
	voice.play()
	ui_sound.emit(id, bus)
	return voice


## Qué tan importante es un sonido sin posición: la cuenta atrás va por la interfaz, pero avisa.
static func rank_of(id: StringName, bus: StringName) -> Rank:
	if id == SfxSynth.PURGE_SIREN:
		return Rank.SIREN
	if bus == BUS_WARNINGS or id == SfxSynth.COUNTDOWN_BEEP or id == SfxSynth.COUNTDOWN_GO:
		return Rank.WARNING
	return Rank.HIT if bus == RoomEcho.BUS else Rank.BUTTON


## Deja un sitio libre callando al que menos importa. Falso si todos importan más que `rank`:
## entonces el que llega no suena.
func _make_room_for(rank: Rank) -> bool:
	while _ui_voices.size() >= MAX_UI_VOICES:
		var least: AudioStreamPlayer = _ui_voices[0]
		for voice: AudioStreamPlayer in _ui_voices:
			if voice.get_meta(&"rank") < least.get_meta(&"rank"):
				least = voice
		if least.get_meta(&"rank") > rank:
			return false
		_release(_ui_voices, least)
	return true


## La música baja mientras suena algún aviso y vuelve después; con una explosión cercana baja
## ella y también el ambiente.
func _duck_music(delta: float) -> void:
	_blast_hold_s = maxf(0.0, _blast_hold_s - delta)
	if _blast_hold_s > 0.0:
		_blast_duck_db = move_toward(_blast_duck_db, BLAST_DUCK_DB,
				-BLAST_DUCK_DB * delta / BLAST_DUCK_ATTACK_S)
	else:
		_blast_duck_db *= exp(-delta / BLAST_DUCK_BACK_S)
	if music == null:
		return
	var target: float = 0.0
	for voice: AudioStreamPlayer in _ui_voices:
		if voice.bus == BUS_WARNINGS:
			target = MUSIC_DUCK_DB
	_warning_duck_db = lerpf(_warning_duck_db, target, 1.0 - exp(-delta / MUSIC_DUCK_FADE_S))
	music.volume_db = MusicPlayer.MUSIC_DB + minf(_warning_duck_db, _blast_duck_db)
	theme.volume_db = music.volume_db
	ambience.duck_db = _blast_duck_db


func _ear() -> Vector3:
	var camera: Camera3D = get_viewport().get_camera_3d()
	return camera.global_position if camera != null else Vector3.ZERO


func _ear_distance(point: Vector3) -> float:
	return _ear().distance_to(point)


## Tono de un sonido suelto, un poco distinto cada vez.
func _vary() -> float:
	return 1.0 + _rng.randf_range(-PITCH_SPREAD, PITCH_SPREAD)


## Golpe de `surface` con `strength` 0..1. Los que oye el jugador en su moto (`local`) van sin
## posición y apartan los motores.
func play_impact(surface: ImpactSynth.Surface, strength: float, point: Vector3, local: bool,
		volume_db: float = IMPACT_DB) -> Node:
	var sound: AudioStreamWAV = ImpactSynth.pick(surface, strength, _rng)
	var pitch: float = ImpactSynth.pitch(strength, _rng)
	var level_db: float = volume_db + ImpactSynth.gain_db(strength)
	if not local:
		return _start_world(&"impact", sound, point, level_db, pitch)
	_engine_hit_s = ENGINE_HIT_S
	return _start_ui(&"impact", sound, RoomEcho.BUS, level_db, pitch)


func world_voice_count() -> int:
	return _world_voices.size()


func ui_voice_count() -> int:
	return _ui_voices.size()


func engine_voice(runner: Runner) -> AudioStreamPlayer3D:
	var voice: RunnerVoice = _voice_of(runner)
	return voice.engine if voice != null else null


## Rodadura y derrape de un Runner.
func contact_voice(runner: Runner) -> ContactVoice:
	var voice: RunnerVoice = _voice_of(runner)
	return voice.contact if voice != null else null


func laser_voice(runner: Runner) -> AudioStreamPlayer3D:
	var voice: RunnerVoice = _voice_of(runner)
	return voice.laser if voice != null else null


## Jugador que oye los avisos: el asignado, el que lleva PlayerInput o el dueño de la cámara.
func listener_runner() -> Runner:
	if is_instance_valid(player):
		return player
	var camera: Camera3D = get_viewport().get_camera_3d()
	var owner_of_camera: Runner
	for runner: Runner in _runners():
		if runner.controller is PlayerInput:
			return runner
		if camera != null and runner.is_ancestor_of(camera):
			owner_of_camera = runner
	return owner_of_camera


func _runners() -> Array[Runner]:
	var runners: Array[Runner] = []
	for node: Node in get_tree().get_nodes_in_group("runners"):
		var runner := node as Runner
		if runner != null and runner.is_node_ready() and runner.stats != null and (
				runner.is_inside_tree() and not runner.is_queued_for_deletion()):
			runners.append(runner)
	return runners


func _release(voices: Array, voice: Node) -> void:
	voices.erase(voice)
	if is_instance_valid(voice) and not voice.is_queued_for_deletion():
		voice.queue_free()


## Red de seguridad: libera por tiempo lo que no llegó a emitir `finished`.
func _expire(voices: Array, delta: float) -> void:
	for voice: Node in voices.duplicate():
		var left: float = float(voice.get_meta(&"left_s")) - delta
		voice.set_meta(&"left_s", left)
		if left <= 0.0:
			_release(voices, voice)


func _update_runner_voices(delta: float, local: Runner) -> void:
	var runners: Array[Runner] = _runners()
	var audible: Dictionary = _audible_remotes(runners, local)
	var seen: Dictionary = {}
	_engine_hit_s = maxf(0.0, _engine_hit_s - delta)
	_engine_hit_gain = lerpf(_engine_hit_gain, ENGINE_HIT_GAIN if _engine_hit_s > 0.0 else 1.0,
			1.0 - exp(-delta / ENGINE_HIT_FADE_S))
	for runner: Runner in runners:
		var id: int = runner.get_instance_id()
		seen[id] = true
		if not _runner_voices.has(id):
			_runner_voices[id] = _make_runner_voice(runner)
		var voice: RunnerVoice = _runner_voices[id]
		_configure(voice, runner == local)
		_update_loops(voice, delta, audible.has(id))
		_watch_weapons(voice, delta)
		_watch_crashes(voice, delta, audible.has(id))
	for id: int in _runner_voices.keys():
		if not seen.has(id):
			var gone: RunnerVoice = _runner_voices[id]
			gone.engine.queue_free()
			gone.laser.queue_free()
			gone.contact.roll.queue_free()
			gone.contact.skid.queue_free()
			_runner_voices.erase(id)


## Runners ajenos cuyo motor se oye: los MAX_REMOTE_ENGINES más cercanos al oyente.
func _audible_remotes(runners: Array[Runner], local: Runner) -> Dictionary:
	var ear: Vector3 = _ear()
	var remotes: Array[Runner] = []
	for runner: Runner in runners:
		if runner != local and not runner.health.destroyed:
			remotes.append(runner)
	remotes.sort_custom(func(a: Runner, b: Runner) -> bool:
		return a.global_position.distance_squared_to(ear) < (
				b.global_position.distance_squared_to(ear)))
	var audible: Dictionary = {}
	for index: int in range(mini(MAX_REMOTE_ENGINES, remotes.size())):
		audible[remotes[index].get_instance_id()] = true
	return audible


func _make_runner_voice(runner: Runner) -> RunnerVoice:
	var voice := RunnerVoice.new()
	voice.runner = runner
	voice.engine = _make_loop(EngineSynth.make_stream(), ENGINE_UNIT_SIZE_M, ENGINE_MAX_DISTANCE_M)
	voice.laser = _make_loop(SfxSynth.stream(SfxSynth.LASER), LASER_UNIT_SIZE_M, LASER_MAX_DISTANCE_M)
	voice.contact.roll = _make_loop(ContactSynth.make_roll(), ContactVoice.UNIT_SIZE_M,
			ContactVoice.MAX_DISTANCE_M)
	voice.contact.skid = _make_loop(ContactSynth.make_skid(), ContactVoice.UNIT_SIZE_M,
			ContactVoice.MAX_DISTANCE_M)
	voice.charging = runner.secondary.is_charging()
	return voice


func _make_loop(sound: AudioStream, unit_size_m: float,
		max_distance_m: float) -> AudioStreamPlayer3D:
	var loop := AudioStreamPlayer3D.new()
	loop.stream = sound
	loop.bus = BUS_SFX
	loop.volume_db = SILENT_DB
	loop.unit_size = unit_size_m
	loop.max_distance = max_distance_m
	add_child(loop)
	return loop


## El Runner del jugador se oye sin atenuación ni paneo; los demás, en su sitio.
func _configure(voice: RunnerVoice, local: bool) -> void:
	if voice.configured and voice.local == local:
		return
	voice.configured = true
	voice.local = local
	for loop: AudioStreamPlayer3D in [voice.engine, voice.laser, voice.contact.roll,
			voice.contact.skid]:
		loop.attenuation_model = (AudioStreamPlayer3D.ATTENUATION_DISABLED if local
				else AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE)
		loop.panning_strength = 0.0 if local else 1.0


func _update_loops(voice: RunnerVoice, delta: float, audible: bool) -> void:
	var runner: Runner = voice.runner
	var active: bool = not runner.health.destroyed and not get_tree().paused
	var ratio: float = speed_ratio(runner)
	var load_ratio: float = clampf(ratio, 0.0, 1.0)
	var engine_target: float = 0.0
	if active and voice.local:
		engine_target = lerpf(ENGINE_LOCAL_IDLE_GAIN, ENGINE_LOCAL_TOP_GAIN, load_ratio)
	elif active and audible:
		engine_target = lerpf(ENGINE_REMOTE_IDLE_GAIN, ENGINE_REMOTE_TOP_GAIN, load_ratio)
	var firing: bool = active and runner.last_input.laser and not runner.health.in_safe_zone
	var ramping: bool = firing and is_instance_valid(runner.laser.target)
	var ramp_limit: float = maxf(Balance.get_f("weapons.laser.ramp_time_s"), 0.01)
	voice.ramp_s = minf(ramp_limit, voice.ramp_s + delta) if ramping else 0.0
	var laser_target: float = 0.0
	if firing:
		laser_target = LASER_LOCAL_GAIN if voice.local else LASER_REMOTE_GAIN
	var weight: float = 1.0 - exp(-delta / LOOP_FADE_S)
	voice.engine_gain = lerpf(voice.engine_gain, engine_target, weight)
	voice.laser_gain = lerpf(voice.laser_gain, laser_target, weight)
	var throttle: float = runner.last_input.throttle
	voice.gearbox.step(ratio, throttle, not runner.is_on_floor(), delta)
	voice.engine.pitch_scale = EngineSynth.pitch(voice.gearbox.rpm, runner.stats.mass)
	EngineSynth.apply(voice.engine.stream, voice.gearbox.rpm)
	var effort: float = lerpf(ENGINE_COAST_GAIN, 1.0, throttle) * _engine_hit_gain
	if voice.gearbox.cut_s > 0.0:
		effort *= ENGINE_SHIFT_GAIN
	voice.laser.pitch_scale = lerpf(1.0, LASER_RAMP_PITCH, voice.ramp_s / ramp_limit)
	_apply_loop(voice.engine, voice.engine_gain * effort, runner.global_position)
	_apply_loop(voice.laser, voice.laser_gain, runner.global_position)
	var contact: ContactVoice = voice.contact
	var layout: Node = get_tree().get_first_node_in_group(PenalAltiplanoGreybox.GROUP)
	contact.on_earth = layout != null and layout.on_earth(runner.global_position)
	contact.step(runner, active and (voice.local or audible) and runner.is_on_floor(),
			voice.local, delta)
	_apply_loop(contact.roll, contact.roll_gain * _engine_hit_gain, runner.global_position)
	_apply_loop(contact.skid, contact.skid_gain, runner.global_position)


## Un bucle en silencio se detiene: no gasta mezcla ni deja un zumbido de fondo.
func _apply_loop(loop: AudioStreamPlayer3D, gain: float, point: Vector3) -> void:
	loop.global_position = point
	if gain < SILENT_GAIN:
		loop.volume_db = SILENT_DB
		if loop.playing:
			loop.stop()
		return
	loop.volume_db = linear_to_db(gain) + (FAST_DUCK_DB if is_fast() else 0.0)
	if not loop.playing:
		loop.play()


## Barrera y onda no tienen señal propia de despliegue/descarga: se leen del estado público.
func _watch_weapons(voice: RunnerVoice, delta: float) -> void:
	var runner: Runner = voice.runner
	voice.deploy_gap_s = maxf(0.0, voice.deploy_gap_s - delta)
	voice.hit_gap_s = maxf(0.0, voice.hit_gap_s - delta)
	if get_tree().paused:
		return
	var drawing: bool = runner.last_input.barrier and runner.barrier.energy > 0.0 and (
			not runner.health.destroyed and not runner.health.in_safe_zone)
	if drawing and not voice.drawing and voice.deploy_gap_s <= 0.0:
		voice.deploy_gap_s = BARRIER_DEPLOY_GAP_S
		play_at(SfxSynth.BARRIER_DEPLOY, runner.global_position, BARRIER_DB)
	voice.drawing = drawing
	var charging: bool = runner.secondary.is_charging()
	if voice.charging and not charging and not runner.health.destroyed:
		_play_blast(SfxSynth.SHOCKWAVE_BLAST, runner.global_position, EXPLOSION_DB)
	voice.charging = charging


## Muros y caídas no tienen señal propia: se leen del contacto y de la velocidad que el
## Runner traía justo antes de chocar.
func _watch_crashes(voice: RunnerVoice, delta: float, audible: bool) -> void:
	var runner: Runner = voice.runner
	voice.crash_gap_s = maxf(0.0, voice.crash_gap_s - delta)
	if get_tree().paused:
		return
	if runner.health.destroyed:
		voice.fall_mps = 0.0
		voice.on_wall = false
		return
	var grounded: bool = runner.is_on_floor()
	var fell_mps: float = voice.fall_mps if grounded else 0.0
	voice.fall_mps = 0.0 if grounded else maxf(voice.fall_mps, -runner.velocity.y)
	var touching: bool = runner.is_on_wall()
	var hit_mps: float = 0.0
	if touching and not voice.on_wall and not _on_barrier(runner):
		hit_mps = -runner.motor.impact_velocity.dot(runner.get_wall_normal())
	voice.on_wall = touching
	if voice.crash_gap_s > 0.0 or not (voice.local or audible):
		return
	var surface: ImpactSynth.Surface = ImpactSynth.Surface.STONE
	if hit_mps < WALL_MIN_MPS:
		if fell_mps < LAND_MIN_MPS:
			return
		surface = ImpactSynth.Surface.EARTH
		hit_mps = fell_mps
	voice.crash_gap_s = CRASH_GAP_S
	play_impact(surface, hit_mps / HIT_FULL_MPS, runner.global_position, voice.local, CRASH_DB)


## El muro de energía ya suena como barrera.
func _on_barrier(runner: Runner) -> bool:
	for index: int in range(runner.get_slide_collision_count()):
		if runner.get_slide_collision(index).get_collider() is BarrierSegment:
			return true
	return false


func _tick_lock_warning(delta: float) -> void:
	var progress: float = -1.0
	for id: int in _lockers.keys():
		var attacker: Runner = instance_from_id(id) as Runner if is_instance_id_valid(id) else null
		if attacker == null or attacker.missile_lock == null:
			_lockers.erase(id)
			continue
		progress = maxf(progress, attacker.missile_lock.progress)
	if progress < 0.0:
		_lock_beep_left = 0.0
		return
	_lock_beep_left -= delta
	if _lock_beep_left <= 0.0:
		_lock_beep_left = lerpf(LOCK_BEEP_SLOW_S, LOCK_BEEP_FAST_S, progress)
		play_ui(SfxSynth.LOCK_WARNING, BUS_WARNINGS, WARNING_DB)


func _tick_countdown(delta: float) -> void:
	if _countdown_left <= 0.0:
		return
	var before: int = ceili(_countdown_left)
	_countdown_left -= delta
	if _countdown_left > 0.0 and ceili(_countdown_left) < before:
		play_ui(SfxSynth.COUNTDOWN_BEEP)


## Explosión: cerca del oído también aparta los motores y el fondo.
func _play_blast(id: StringName, point: Vector3, volume_db: float,
		max_distance_m: float = WORLD_MAX_DISTANCE_M) -> void:
	if _ear_distance(point) < BLAST_NEAR_M:
		_engine_hit_s = ENGINE_HIT_S
		_blast_hold_s = BLAST_DUCK_HOLD_S
	play_at(id, point, volume_db, _vary(), max_distance_m)


func _in_world(node: Node3D) -> bool:
	return is_instance_valid(node) and node.is_inside_tree()


## Sonido de un Runner: de interfaz si es el jugador, en su sitio si es otro.
func _play_for(runner: Runner, id: StringName) -> void:
	if not _in_world(runner):
		return
	if runner == listener_runner():
		play_ui(id)
	else:
		play_at(id, runner.global_position)


func _forget_locker(attacker: Runner) -> void:
	if is_instance_valid(attacker):
		_lockers.erase(attacker.get_instance_id())


func _voice_of(runner: Runner) -> RunnerVoice:
	if not is_instance_valid(runner):
		return null
	return _runner_voices.get(runner.get_instance_id())


func _on_secondary_fired(runner: Runner, weapon_id: StringName) -> void:
	if not _in_world(runner):
		return
	var point: Vector3 = runner.global_position
	if weapon_id == &"missile":
		play_at(SfxSynth.MISSILE_LAUNCH, point, WORLD_DB, _vary())
	elif weapon_id == &"ram":
		play_at(SfxSynth.RAM_DASH, point, WORLD_DB, _vary())
	elif weapon_id == &"ion_whip":
		play_at(SfxSynth.ION_WHIP, point, WORLD_DB, _vary())
	elif weapon_id == &"drainer":
		play_at(SfxSynth.DRAINER, point, WORLD_DB, _vary())
	elif weapon_id == &"shockwave":
		var charge_s: float = Balance.get_f("weapons.shockwave.charge_s")
		if charge_s <= 0.0:
			_play_blast(SfxSynth.SHOCKWAVE_BLAST, point, EXPLOSION_DB)
			return
		# La carga dura lo que diga el balance: se estira o encoge con el tono.
		var length: float = SfxSynth.stream(SfxSynth.SHOCKWAVE_CHARGE).get_length()
		var charge: AudioStreamPlayer3D = play_at(SfxSynth.SHOCKWAVE_CHARGE, point, WORLD_DB,
				clampf(length / charge_s, CHARGE_PITCH_MIN, CHARGE_PITCH_MAX))
		var voice: RunnerVoice = _voice_of(runner)
		if voice != null:
			voice.charging = true
			voice.charge_voice = charge


func _on_shockwave_canceled(runner: Runner) -> void:
	if not _in_world(runner):
		return
	var voice: RunnerVoice = _voice_of(runner)
	if voice != null:
		voice.charging = false
		if is_instance_valid(voice.charge_voice):
			_release(_world_voices, voice.charge_voice)
	play_at(SfxSynth.SHOCKWAVE_CANCEL, runner.global_position)


func _on_runner_destroyed(victim: Runner, _killer: Runner, _weapon_id: StringName) -> void:
	if _in_world(victim):
		_play_blast(SfxSynth.EXPLOSION, victim.global_position, EXPLOSION_DB)
	_forget_locker(victim)


## Los golpes de láser ajenos no suenan (ya se oye el rayo); los que recibe el jugador, sí.
func _on_runner_damaged(victim: Runner, info: DamageInfo, _remaining: float) -> void:
	if not _in_world(victim) or info == null:
		return
	var local: bool = victim == listener_runner()
	if theme != null and (local or (is_instance_valid(info.source)
			and info.source == listener_runner())):
		theme.note_fight()
	var voice: RunnerVoice = _voice_of(victim)
	if voice != null:
		if voice.hit_gap_s > 0.0:
			return
		voice.hit_gap_s = HIT_GAP_S
	var point: Vector3 = victim.global_position
	var strength: float = hit_strength(victim, info)
	if info.type == Enums.DamageType.BARRIER:
		if local:
			_engine_hit_s = ENGINE_HIT_S
		play_at(SfxSynth.BARRIER_HIT, point, BARRIER_DB + ImpactSynth.gain_db(strength),
				ImpactSynth.pitch(strength, _rng))
	elif local or info.type != Enums.DamageType.LASER:
		play_impact(ImpactSynth.surface_of(info.type), strength, point, local)


## Fuerza 0..1 de un golpe: la del daño y, en choques entre motos o contra la barrera, la de la
## velocidad con que se encontraron, si es mayor.
static func hit_strength(victim: Runner, info: DamageInfo) -> float:
	var strength: float = info.amount / HIT_FULL_DAMAGE
	if info.type in [Enums.DamageType.RAM, Enums.DamageType.BARRIER]:
		var closing: Vector3 = victim.motor.impact_velocity
		if info.type == Enums.DamageType.RAM and is_instance_valid(info.source):
			closing -= info.source.motor.impact_velocity
		strength = maxf(strength, closing.length() / HIT_FULL_MPS)
	return clampf(strength, 0.0, 1.0)


func _on_pickup_collected(runner: Runner, _pickup_id: StringName) -> void:
	_play_for(runner, SfxSynth.PICKUP)


func _on_lock_started(attacker: Runner, target: Runner, _weapon_id: StringName) -> void:
	if not is_instance_valid(target) or target != listener_runner():
		return
	if is_instance_valid(attacker):
		_lockers[attacker.get_instance_id()] = true


func _on_lock_lost(attacker: Runner, _target: Runner) -> void:
	_forget_locker(attacker)


func _on_purge_started() -> void:
	play_ui(SfxSynth.PURGE_SIREN, BUS_WARNINGS, SIREN_DB)


func _on_quota_reached(runner: Runner) -> void:
	if is_instance_valid(runner) and runner == listener_runner():
		if theme != null:
			theme.has_quota = true
		play_ui(SfxSynth.QUOTA_REACHED, BUS_WARNINGS, WARNING_DB)


func _on_runner_escaped(runner: Runner, _time_left: float) -> void:
	_play_for(runner, SfxSynth.ASCEND)
	_forget_locker(runner)


## Suena en la sala de llegada: es donde el Runner aparece para quien lo oye.
func _on_runner_teleported(runner: Runner, _from_room: int, _to_room: int) -> void:
	_play_for(runner, SfxSynth.LINK_PORTAL)


func _on_fusion_tower_detonated(tower: Node3D, _trigger: Runner) -> void:
	if _in_world(tower):
		_play_blast(SfxSynth.FUSION_TOWER, tower.global_position, FUSION_TOWER_DB,
				FAR_MAX_DISTANCE_M)


func _on_antigrav_started(zone: Node3D, _trigger: Runner, _seconds: float) -> void:
	if _in_world(zone):
		play_at(SfxSynth.ANTIGRAV_ON, zone.global_position, WORLD_DB, 1.0, FAR_MAX_DISTANCE_M)


func _on_antigrav_ended(zone: Node3D) -> void:
	if _in_world(zone):
		play_at(SfxSynth.ANTIGRAV_OFF, zone.global_position, WORLD_DB, 1.0, FAR_MAX_DISTANCE_M)


func _on_defense_used(runner: Runner, _defense_id: StringName) -> void:
	_play_for(runner, SfxSynth.DEFENSE)


func _on_shield_broken(runner: Runner) -> void:
	_play_for(runner, SfxSynth.SHIELD_BREAK)


func _on_round_state_changed(state: int) -> void:
	_countdown_left = -1.0
	_last_clock_second = -1
	if theme != null:
		theme.note_round_state(state)
	if state == RoundManager.State.COUNTDOWN:
		_countdown_left = Balance.get_f("round.countdown_s")
		play_ui(SfxSynth.COUNTDOWN_BEEP)
	elif state == RoundManager.State.RESULTS:
		_lockers.clear()


func _on_round_started() -> void:
	play_ui(SfxSynth.COUNTDOWN_GO)


## Últimos segundos del reloj: un pitido por segundo antes de que empiece la Purga.
func _on_round_clock_tick(seconds_left: float) -> void:
	var second: int = ceili(seconds_left)
	if second == _last_clock_second:
		return
	var first: bool = _last_clock_second < 0
	_last_clock_second = second
	if not first and second >= 1 and second <= FINAL_SECONDS:
		play_ui(SfxSynth.COUNTDOWN_BEEP)
