class_name AmbiencePlayer
extends Node
## Ambiente del área donde está quien escucha, con fundido al cruzar de una a otra. El área de
## cada Runner llega por `EventBus.area_changed`; sin área conocida, silencio.

const AMBIENCE_DB := -17.0
const FADE_S := 1.2

## Área que suena (o a la que se va); -1, ninguna.
var area_id: int = -1
## Lo que baja para hacer sitio a una explosión cercana (AudioDirector).
var duck_db: float = 0.0
## Área de cada Runner por id de instancia: el jugador puede asignarse después de la señal.
var _areas: Dictionary = {}
var _voices: Array[AudioStreamPlayer] = []
var _gains: Array[float] = [0.0, 0.0]
var _current: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for _index: int in range(2):
		var voice := AudioStreamPlayer.new()
		voice.bus = AudioDirector.BUS_SFX
		voice.volume_db = AudioDirector.SILENT_DB
		add_child(voice)
		_voices.append(voice)
	EventBus.area_changed.connect(_on_area_changed)


func voice() -> AudioStreamPlayer:
	return _voices[_current]


## Zona donde está `runner`; -1, desconocida.
func area_of(runner: Runner) -> int:
	return _areas.get(runner.get_instance_id(), -1) if runner != null else -1


func tick(real_s: float, listener: Runner) -> void:
	_forget_gone()
	var wanted: int = -1
	if listener != null and not get_tree().paused:
		wanted = area_of(listener)
	if wanted != area_id:
		_go_to(wanted)
	for index: int in range(_voices.size()):
		var target: float = 1.0 if index == _current and area_id >= 0 else 0.0
		_gains[index] = move_toward(_gains[index], target, real_s / FADE_S)
		_apply(_voices[index], _gains[index])


## El bucle nuevo entra por la voz libre; si el hilo aún no lo escribió, se espera callado.
func _go_to(wanted: int) -> void:
	if wanted < 0:
		area_id = -1
		return
	var loop: AudioStreamWAV = AmbienceSynth.ready_area(wanted)
	if loop == null:
		return
	area_id = wanted
	if _voices[_current].stream == loop:
		return
	_current = 1 - _current
	if _voices[_current].stream != loop:
		_voices[_current].stream = loop
		_gains[_current] = 0.0


func _apply(target: AudioStreamPlayer, gain: float) -> void:
	if gain <= 0.0 or target.stream == null:
		if target.playing:
			target.stop()
		return
	# Raíz: los dos ambientes no se parecen, y con mezcla lineal el cruce haría un hueco.
	target.volume_db = AMBIENCE_DB + duck_db + linear_to_db(sqrt(gain))
	if not target.playing:
		target.play()


func _forget_gone() -> void:
	for id: int in _areas.keys():
		if not is_instance_id_valid(id):
			_areas.erase(id)


func _on_area_changed(runner: Runner, id: int) -> void:
	if not is_instance_valid(runner):
		return
	_areas[runner.get_instance_id()] = id if AmbienceSynth.has_area(id) else -1
