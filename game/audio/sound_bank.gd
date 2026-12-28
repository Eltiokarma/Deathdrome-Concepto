class_name SoundBank
extends RefCounted
## Escribe en un hilo todo el sonido del juego al arrancar, de lo más urgente a lo menos, para
## que nada se sintetice a mitad de una pelea. Lo que se pida antes se fabrica en el acto.

## Milisegundos que tomó cada trabajo, para medir.
var report: Dictionary = {}
var _thread: Thread
## Lo que falta escribir cuando no hay hilos (la versión de navegador).
var _pending: Array[Array] = []
var _cancelled: bool = false


## `with_theme`: escribir también la música propia (sobra si el jugador trae la suya).
func start(with_theme: bool) -> void:
	if _thread != null:
		return
	if not OS.has_feature("threads"):
		_pending = jobs(with_theme)
		return
	_thread = Thread.new()
	if _thread.start(_run.bind(jobs(with_theme)), Thread.PRIORITY_LOW) != OK:
		_thread = null


## Sin hilos, un trabajo por fotograma: el menú va a saltos unos segundos y la pelea no.
func tick() -> void:
	if not _pending.is_empty():
		_run([_pending.pop_front()])


## Corta tras el trabajo en curso y espera al hilo: no puede quedar vivo al cerrar.
func stop() -> void:
	_cancelled = true
	_pending.clear()
	if _thread != null:
		_thread.wait_to_finish()
		_thread = null


## Trabajos en orden: [nombre, quién lo hace]. Cada uno es corto: es lo que tarda en cortar.
static func jobs(with_theme: bool) -> Array[Array]:
	var list: Array[Array] = []
	for index: int in range(EngineSynth.BASES_RPM.size()):
		list.append(["engine_%d" % index, EngineSynth.layer.bind(index)])
	for id: ContactSynth.Roll in ContactSynth.Roll.values():
		list.append(["roll_%d" % id, ContactSynth.roll.bind(id)])
	for ground: ContactSynth.Ground in ContactSynth.Ground.values():
		list.append(["skid_%d" % ground, ContactSynth.skid.bind(ground)])
	if with_theme:
		for id: ThemeSynth.Layer in ThemeSynth.Layer.values():
			list.append(["theme_%d" % id, ThemeSynth.layer.bind(id)])
	for id: StringName in SfxSynth.IDS:
		list.append([String(id), SfxSynth.stream.bind(id)])
	for surface: ImpactSynth.Surface in ImpactSynth.Surface.values():
		for variant: int in range(ImpactSynth.VARIANTS * 2):
			list.append(["impact_%d_%d" % [surface, variant], ImpactSynth.sound.bind(surface,
					variant >= ImpactSynth.VARIANTS, variant % ImpactSynth.VARIANTS)])
	for id: StringName in SfxSynth.FAR_IDS:
		list.append(["far_%s" % id, SfxSynth.far_stream.bind(id)])
	for area: int in range(AmbienceSynth.Area.size()):
		list.append(["ambience_%d" % area, AmbienceSynth.area.bind(area)])
	return list


func _run(list: Array[Array]) -> void:
	for job: Array in list:
		if _cancelled:
			return
		var started: int = Time.get_ticks_usec()
		(job[1] as Callable).call()
		report[job[0]] = (Time.get_ticks_usec() - started) / 1000.0
