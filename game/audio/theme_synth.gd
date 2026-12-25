class_name ThemeSynth
extends RefCounted
## Música propia de PURGA, escrita y sintetizada aquí: un tema de cuatro compases de 2/4 en
## re menor pentatónico, con galope de huayno, que da cuatro vueltas. En cada vuelta cambia
## una sola cosa (los acordes o cómo termina), también al volver al principio.
## Sale en capas del mismo largo o divisor exacto, para sumar o quitar músicos en marcha.

enum Layer { PAD, QUENA, FAR, CHARANGO, BOMBO, BASS, ANSWER, DRONE }

## Un tiempo dura un número entero de semicorcheas en muestras: 112,1 pulsos por minuto.
const BEAT := 11800
const BAR_BEATS := 2
const PHRASE_BEATS := 8
const TURNS := 4
const PHRASE := PHRASE_BEATS * BEAT
const LOOP := TURNS * PHRASE

## Vueltas: [acordes nuevos, final cerrado]. De una a la siguiente cambia un solo valor.
const FORM: Array[Array] = [[false, false], [false, true], [true, true], [true, false]]
## Tema: [tiempo, duración, nota MIDI]. Se sostiene solo, sin nada debajo.
const THEME: Array[Array] = [
	[0.0, 0.5, 69], [0.5, 0.25, 74], [0.75, 0.25, 72], [1.0, 1.0, 74],
	[2.0, 0.5, 77], [2.5, 0.5, 74], [3.0, 0.25, 72], [3.25, 0.75, 69],
	[4.0, 0.5, 67], [4.5, 0.5, 72], [5.0, 0.25, 69], [5.25, 0.25, 67], [5.5, 0.5, 65],
]
## El final abierto queda un paso arriba del descanso (fa); el cerrado baja a él (re).
const END_OPEN: Array = [6.0, 1.7, 65]
const END_CLOSED: Array = [6.0, 1.7, 62]
## Acordes por compás: [bajo, notas del charango], primero los de casa y después los nuevos.
const HOME: Array[Array] = [
	[38, [65, 69, 74, 77]], [41, [65, 69, 72, 77]], [36, [64, 67, 72, 76]], [38, [65, 69, 74, 77]],
]
const AWAY: Array[Array] = [
	[34, [65, 70, 74, 77]], [43, [62, 67, 70, 74]], [33, [64, 69, 72, 76]], [38, [65, 69, 74, 77]],
]
## Rasgueo por tiempo (corchea y dos semicorcheas), golpes del bombo y del aro por compás.
const STRUM: Array[Array] = [[0.0, 1.0], [0.5, 0.55], [0.75, 0.75]]
const DRUM: Array[Array] = [[0.0, 1.0], [0.75, 0.55], [1.5, 0.7]]
const RIM: Array[Array] = [[0.5, 0.5], [1.0, 0.8], [1.25, 0.45]]
const BASS_STEPS: Array[Array] = [[0.0, 0], [0.5, 12], [0.75, 0], [1.0, 0], [1.5, 7], [1.75, 12]]
## Las zampoñas contestan entre las notas del tema: [tiempo, cuerda del acorde].
const ANSWER_STEPS: Array[Array] = [[0.25, 2], [0.75, 1], [1.25, 3], [1.5, 2], [1.75, 1]]

const PEAK := 0.8
## Nivel de cada capa en la mezcla, por orden de Layer. No cambia con el estado: crecer es
## sumar a alguien, no subir el volumen.
const GAINS: Array[float] = [0.34, 0.24, 0.3, 0.42, 0.62, 0.42, 0.13, 0.42]


static func layer(id: Layer) -> AudioStreamWAV:
	return SoundCache.fetch(_key(id), func() -> AudioStreamWAV:
		return SfxSynth.to_stream(render(id), true))


static func is_ready() -> bool:
	for id: Layer in Layer.values():
		if SoundCache.peek(_key(id)) == null:
			return false
	return true


static func _key(id: Layer) -> StringName:
	return StringName("theme_%d" % id)


## Todas las capas en un reproductor, a la misma muestra y en silencio.
static func make_stream() -> AudioStreamSynchronized:
	var stack := AudioStreamSynchronized.new()
	stack.stream_count = Layer.size()
	for id: Layer in Layer.values():
		stack.set_sync_stream(id, layer(id))
		stack.set_sync_stream_volume(id, -80.0)
	return stack


static func render(id: Layer) -> PackedFloat32Array:
	var samples: PackedFloat32Array
	match id:
		Layer.PAD:
			samples = _pad()
		Layer.QUENA:
			samples = _quena()
		Layer.FAR:
			samples = _far()
		Layer.CHARANGO:
			samples = _charango()
		Layer.BOMBO:
			samples = _bombo()
		Layer.BASS:
			samples = _bass()
		Layer.ANSWER:
			samples = _answer()
		Layer.DRONE:
			samples = _drone()
	return SfxSynth.normalize(samples, PEAK)


## Notas de la melodía en la vuelta `turn`.
static func melody(turn: int) -> Array[Array]:
	var notes: Array[Array] = THEME.duplicate()
	notes.append(END_CLOSED if FORM[turn][1] else END_OPEN)
	return notes


static func chords(turn: int) -> Array[Array]:
	return AWAY if FORM[turn][0] else HOME


static func _at(turn: int, beat: float) -> int:
	return turn * PHRASE + int(beat * BEAT)


static func _seconds(beats: float) -> float:
	return beats * BEAT / SynthKit.RATE


## Zampoñas graves: raíz y quinta sostenidas de cada compás.
static func _pad() -> PackedFloat32Array:
	var samples: PackedFloat32Array = SynthKit.silence(LOOP)
	var pipe: PackedFloat32Array = SynthKit.table([1.0, 0.08, 0.34, 0.03, 0.12])
	var air: PackedFloat32Array = SfxSynth.noise(1.0, 1800.0, 1800.0, 61)
	var notes: Dictionary = {}
	for turn: int in range(TURNS):
		var bars: Array[Array] = chords(turn)
		for bar: int in range(bars.size()):
			var root: int = bars[bar][0] + (24 if bars[bar][0] < 36 else 12)
			for part: Array in [[root, 1.0], [root + 7, 0.6], [bars[bar][1][1], 0.4]]:
				if not notes.has(part[0]):
					notes[part[0]] = SynthKit.blown(_seconds(BAR_BEATS) + 0.2,
							SynthKit.hz(part[0]), pipe, air, 0.12, 0.18, 0.3)
				SynthKit.add_wrapped(samples, notes[part[0]], _at(turn, bar * BAR_BEATS), part[1])
	return samples


## Quena: aire al empezar la nota, vibrato que tarda en llegar.
static func _quena() -> PackedFloat32Array:
	var samples: PackedFloat32Array = SynthKit.silence(LOOP)
	var pipe: PackedFloat32Array = SynthKit.table([1.0, 0.5, 0.22, 0.1, 0.05])
	var air: PackedFloat32Array = SfxSynth.noise(1.0, 3500.0, 3500.0, 67)
	var chiff: PackedFloat32Array = SfxSynth.shape(
			SfxSynth.noise(0.05, 3000.0, 1500.0, 71, true), 0.004, 2.0)
	return _sing(samples, func(beats: float, midi: int) -> PackedFloat32Array:
		var note: PackedFloat32Array = SynthKit.blown(_seconds(beats) * 0.96,
				SynthKit.hz(midi), pipe, air, 0.16, 0.025, 0.06, 0.012)
		return SfxSynth.mix(note, chiff, 0.18), [[0.0, 1.0]])


## La misma melodía, lejos: sin agudos ni ataque, y con la sala contestando.
static func _far() -> PackedFloat32Array:
	var samples: PackedFloat32Array = SynthKit.silence(LOOP)
	var pipe: PackedFloat32Array = SynthKit.table([1.0, 0.12, 0.03])
	var air: PackedFloat32Array = SfxSynth.noise(1.0, 700.0, 700.0, 73)
	return _sing(samples, func(beats: float, midi: int) -> PackedFloat32Array:
		return SynthKit.blown(_seconds(beats) + 0.12, SynthKit.hz(midi), pipe, air,
				0.14, 0.09, 0.2, 0.01), [[0.0, 0.6], [0.375, 0.42], [0.75, 0.3], [1.25, 0.2],
				[1.875, 0.12]])


## Canta la forma entera con `voice`; `taps` son las copias: [retraso en tiempos, nivel].
static func _sing(samples: PackedFloat32Array, voice: Callable, taps: Array) -> PackedFloat32Array:
	var notes: Dictionary = {}
	for turn: int in range(TURNS):
		for note: Array in melody(turn):
			var key := "%s_%d" % [note[1], note[2]]
			if not notes.has(key):
				notes[key] = voice.call(note[1], note[2])
			for tap: Array in taps:
				SynthKit.add_wrapped(samples, notes[key], _at(turn, note[0] + tap[0]), tap[1])
	return samples


static func _charango() -> PackedFloat32Array:
	var samples: PackedFloat32Array = SynthKit.silence(LOOP)
	var bright: PackedFloat32Array = SynthKit.table([0.7, 0.8, 0.7, 0.55, 0.45, 0.35, 0.25, 0.2])
	var dark: PackedFloat32Array = SynthKit.table([1.0, 0.4, 0.15])
	var strums: Dictionary = {}
	for turn: int in range(TURNS):
		var bars: Array[Array] = chords(turn)
		for beat: int in range(PHRASE_BEATS):
			var notes: Array = bars[beat / BAR_BEATS][1]
			for hit: Array in STRUM:
				var up: bool = hit[0] == 0.5
				var key: Array = [notes, up]
				if not strums.has(key):
					strums[key] = _strum(notes, up, bright, dark)
				SynthKit.add_wrapped(samples, strums[key], _at(turn, beat + hit[0]), hit[1])
	return samples


static func _strum(notes: Array, up: bool, bright: PackedFloat32Array,
		dark: PackedFloat32Array) -> PackedFloat32Array:
	var chord: PackedFloat32Array = SynthKit.silence(1)
	for index: int in range(notes.size()):
		var midi: int = notes[notes.size() - 1 - index] if up else notes[index]
		SfxSynth.mix(chord, SynthKit.plucked(0.32, SynthKit.hz(midi), bright, dark), 1.0,
				index * 0.011)
	return chord


## Una frase basta: el pulso es el mismo en todas las vueltas, con un repique al cerrar.
static func _bombo() -> PackedFloat32Array:
	var samples: PackedFloat32Array = SynthKit.silence(PHRASE)
	var skin: PackedFloat32Array = SfxSynth.shape(SfxSynth.tone(0.42, 128.0, 62.0), 0.002, 2.4)
	SfxSynth.mix(skin, SfxSynth.shape(SfxSynth.tone(0.18, 420.0, 290.0), 0.002, 2.5), 0.7)
	SfxSynth.mix(skin, SfxSynth.shape(SfxSynth.noise(0.09, 1500.0, 400.0, 79), 0.001, 2.5), 0.9)
	var rim: PackedFloat32Array = SfxSynth.shape(SfxSynth.tone(0.05, 920.0, 780.0,
			SfxSynth.Wave.TRIANGLE), 0.001, 3.0)
	SfxSynth.mix(rim, SfxSynth.shape(SfxSynth.noise(0.03, 5000.0, 3000.0, 83), 0.001, 3.0), 0.8)
	for bar: int in range(PHRASE_BEATS / BAR_BEATS):
		for hit: Array in DRUM:
			SynthKit.add_wrapped(samples, skin, _at(0, bar * BAR_BEATS + hit[0]), hit[1])
		for hit: Array in RIM:
			SynthKit.add_wrapped(samples, rim, _at(0, bar * BAR_BEATS + hit[0]), hit[1] * 0.4)
	SynthKit.add_wrapped(samples, skin, _at(0, 7.0), 0.6)
	SynthKit.add_wrapped(samples, skin, _at(0, 7.75), 0.8)
	return samples


## Bajo electrónico de la pelea. Lleva armónicos hasta 1 kHz: se sigue en altavoces chicos.
static func _bass() -> PackedFloat32Array:
	var samples: PackedFloat32Array = SynthKit.silence(LOOP)
	var harmonics: Array[float] = []
	for order: int in range(1, 13):
		harmonics.append(1.0 / pow(order, 0.75))
	var bright: PackedFloat32Array = SynthKit.table(harmonics)
	var dark: PackedFloat32Array = SynthKit.table([1.0, 0.6, 0.3])
	var notes: Dictionary = {}
	for turn: int in range(TURNS):
		var bars: Array[Array] = chords(turn)
		for bar: int in range(bars.size()):
			for step: Array in BASS_STEPS:
				var midi: int = bars[bar][0] + step[1]
				if not notes.has(midi):
					notes[midi] = SynthKit.plucked(0.24, SynthKit.hz(midi), bright, dark)
				SynthKit.add_wrapped(samples, notes[midi],
						_at(turn, bar * BAR_BEATS + step[0]), 1.0)
	return samples


## Dos zampoñeros que se reparten la línea: uno sopla, el otro contesta.
static func _answer() -> PackedFloat32Array:
	var samples: PackedFloat32Array = SynthKit.silence(LOOP)
	var pipes: Array[PackedFloat32Array] = [
		SynthKit.table([1.0, 0.05, 0.4, 0.02, 0.16]), SynthKit.table([1.0, 0.2, 0.25, 0.1]),
	]
	var air: PackedFloat32Array = SfxSynth.noise(1.0, 4500.0, 4500.0, 89)
	var notes: Dictionary = {}
	for turn: int in range(TURNS):
		var bars: Array[Array] = chords(turn)
		for bar: int in range(bars.size()):
			for index: int in range(ANSWER_STEPS.size()):
				var midi: int = bars[bar][1][ANSWER_STEPS[index][1]] + 12
				var key := Vector2i(midi, index % 2)
				if not notes.has(key):
					notes[key] = SynthKit.blown(0.2, SynthKit.hz(midi), pipes[index % 2], air,
							0.3, 0.012, 0.09)
				SynthKit.add_wrapped(samples, notes[key],
						_at(turn, bar * BAR_BEATS + ANSWER_STEPS[index][0]), 1.0)
	return samples


## Nota larga de la Purga: re y la, cada una con su sombra un ciclo aparte, que late despacio.
static func _drone() -> PackedFloat32Array:
	var samples: PackedFloat32Array = SynthKit.silence(PHRASE)
	var reed: PackedFloat32Array = SynthKit.table([0.6, 0.7, 0.5, 0.4, 0.3, 0.2, 0.12])
	var seconds: float = float(PHRASE) / SynthKit.RATE
	for part: Array in [[38, 0.5], [45, 0.45], [50, 0.4], [51, 0.1]]:
		var cycles: int = roundi(SynthKit.hz(part[0]) * seconds)
		SynthKit.sustain(samples, cycles, part[1], reed, part[0] * 0.37)
		SynthKit.sustain(samples, cycles + 1, part[1] * 0.7, reed, part[0] * 0.59)
	return samples
