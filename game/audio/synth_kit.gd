class_name SynthKit
extends RefCounted
## Piezas comunes de los sintetizadores largos (música y ambiente): tablas de onda, notas y
## sumas que dan la vuelta al bucle, para que el final empalme con el principio.

const RATE := SfxSynth.MIX_RATE
const TABLE_SIZE := 2048


static func hz(midi: int) -> float:
	return 440.0 * pow(2.0, (midi - 69) / 12.0)


static func silence(count: int) -> PackedFloat32Array:
	var samples := PackedFloat32Array()
	samples.resize(count)
	return samples


## Un ciclo con los armónicos dados (el primero es la fundamental).
static func table(harmonics: Array[float]) -> PackedFloat32Array:
	var cycle: PackedFloat32Array = silence(TABLE_SIZE)
	for order: int in range(harmonics.size()):
		if harmonics[order] == 0.0:
			continue
		for index: int in range(TABLE_SIZE):
			cycle[index] += harmonics[order] * sin(TAU * (order + 1) * index / TABLE_SIZE)
	return cycle


## Suma `layer` en `base` desde `start`; lo que sobra entra por el principio.
static func add_wrapped(base: PackedFloat32Array, layer: PackedFloat32Array, start: int,
		gain: float) -> PackedFloat32Array:
	var count: int = base.size()
	var from: int = posmod(start, count)
	var length: int = mini(layer.size(), count)
	var first: int = mini(length, count - from)
	for index: int in range(first):
		base[from + index] += layer[index] * gain
	for index: int in range(first, length):
		base[index - first] += layer[index] * gain
	return base


## Nota soplada: tabla con vibrato que entra poco a poco, soplo de aire y bordes suaves.
static func blown(seconds: float, note_hz: float, cycle: PackedFloat32Array,
		air: PackedFloat32Array, air_gain: float, attack_s: float, release_s: float,
		vibrato: float = 0.0) -> PackedFloat32Array:
	var count: int = int(seconds * RATE)
	var samples: PackedFloat32Array = silence(count)
	var phase: float = 0.0
	var step: float = note_hz * TABLE_SIZE / RATE
	var attack: float = attack_s * RATE
	var release: float = release_s * RATE
	var wobble: float = TAU * 5.2 / RATE
	var air_size: int = air.size()
	for index: int in range(count):
		var bend: float = 1.0
		if vibrato > 0.0:
			bend += vibrato * minf(1.0, index / (0.35 * RATE)) * sin(wobble * index)
		phase += step * bend
		var gain: float = minf(1.0, index / attack) * minf(1.0, (count - 1 - index) / release)
		samples[index] = gain * (cycle[int(phase) % TABLE_SIZE]
				+ air_gain * air[index % air_size])
	return samples


## Nota pulsada de cuerda doble: una con brillo que se apaga pronto y otra, apenas
## desafinada y más oscura, que queda.
static func plucked(seconds: float, note_hz: float, bright: PackedFloat32Array,
		dark: PackedFloat32Array) -> PackedFloat32Array:
	var count: int = int(seconds * RATE)
	var samples: PackedFloat32Array = silence(count)
	var step: float = note_hz * TABLE_SIZE / RATE
	var bright_gain: float = 1.0
	var dark_gain: float = 0.7
	var bright_decay: float = exp(-1.0 / (0.045 * RATE))
	var dark_decay: float = exp(-1.0 / (0.16 * RATE))
	for index: int in range(count):
		samples[index] = (bright_gain * bright[int(step * index) % TABLE_SIZE]
				+ dark_gain * dark[int(step * 1.0035 * index) % TABLE_SIZE])
		bright_gain *= bright_decay
		dark_gain *= dark_decay
	return SfxSynth.shape(samples, 0.0015, 0.0, 0.03)


## Tono continuo de `cycles` ciclos enteros en todo el búfer: empalma solo. `phase`, en ciclos,
## evita que varias voces arranquen juntas.
static func sustain(base: PackedFloat32Array, cycles: int, gain: float,
		cycle: PackedFloat32Array, phase: float = 0.0) -> PackedFloat32Array:
	var count: int = base.size()
	var from: float = fposmod(phase, 1.0) * TABLE_SIZE
	var step: float = float(cycles) * TABLE_SIZE / count
	for index: int in range(count):
		base[index] += gain * cycle[int(from + step * index) % TABLE_SIZE]
	return base


## Ruido blanco repetible.
static func white(count: int, noise_seed: int) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = noise_seed
	var samples: PackedFloat32Array = silence(count)
	for index: int in range(count):
		samples[index] = rng.randf_range(-1.0, 1.0)
	return samples


## Banda de ruido que empalma: se filtra dando una vuelta de más y se guarda la segunda.
static func band(source: PackedFloat32Array, low_hz: float, high_hz: float) -> PackedFloat32Array:
	var count: int = source.size()
	var samples: PackedFloat32Array = silence(count)
	var fast: float = 1.0 - exp(-TAU * high_hz / RATE)
	var slow: float = 1.0 - exp(-TAU * low_hz / RATE)
	var a: float = 0.0
	var b: float = 0.0
	var c: float = 0.0
	# Bastan 0,2 s de la vuelta previa para que el filtro llegue con su estado real.
	for index: int in range(count - RATE / 5, count):
		a += fast * (source[index] - a)
		b += fast * (a - b)
		c += slow * (b - c)
	for index: int in range(count):
		a += fast * (source[index] - a)
		b += fast * (a - b)
		c += slow * (b - c)
		samples[index] = b - c
	return samples


## Ruido que pasa por un tubo o una boca: resonancia de `note_hz`, más fina con `ring` cerca de 1.
static func resonate(source: PackedFloat32Array, note_hz: float, ring: float) -> PackedFloat32Array:
	var count: int = source.size()
	var samples: PackedFloat32Array = silence(count)
	var feed: float = 2.0 * ring * cos(TAU * note_hz / RATE)
	var damp: float = ring * ring
	var gain: float = 1.0 - ring
	var last: float = 0.0
	var older: float = 0.0
	for index: int in range(count - RATE / 2, count):
		var next: float = gain * source[index] + feed * last - damp * older
		older = last
		last = next
	for index: int in range(count):
		var next: float = gain * source[index] + feed * last - damp * older
		older = last
		last = next
		samples[index] = next
	return samples


## Lleva el nivel medio a `rms` sin que ningún pico pase de `peak`.
static func level(samples: PackedFloat32Array, rms: float, peak: float) -> PackedFloat32Array:
	var current: float = SfxSynth.rms_of(samples)
	if current <= 0.0:
		return samples
	var gain: float = minf(rms / current, peak / SfxSynth.peak_of(samples))
	for index: int in range(samples.size()):
		samples[index] *= gain
	return samples
