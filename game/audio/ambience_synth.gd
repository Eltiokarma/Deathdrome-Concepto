class_name AmbienceSynth
extends RefCounted
## Ambiente propio de cada área: un bucle de ocho segundos con su aire (corriente encerrada o
## viento de puna) y un rasgo que solo se oye ahí.

enum Area { HUB, INTAKE, WORKSHOP, GALLERY, WATCH_YARD, COURT, WATER_TANK, CHIMNEY, TERRACES }

const SECONDS := 8.0
const COUNT := 176400
const RMS := 0.09
const PEAK := 0.7


static func has_area(area_id: int) -> bool:
	return area_id >= 0 and area_id < Area.size()


## Bucle del área o null si no existe.
static func area(area_id: int) -> AudioStreamWAV:
	if not has_area(area_id):
		return null
	return SoundCache.fetch(_key(area_id), func() -> AudioStreamWAV:
		return SfxSynth.to_stream(render(area_id), true))


## El bucle si ya está hecho; null mientras el hilo no llegue a él.
static func ready_area(area_id: int) -> AudioStreamWAV:
	return SoundCache.peek(_key(area_id))


static func _key(area_id: int) -> StringName:
	return StringName("ambience_%d" % area_id)


static func render(area_id: int) -> PackedFloat32Array:
	var samples: PackedFloat32Array
	match area_id:
		Area.HUB:
			samples = _hub()
		Area.INTAKE:
			samples = _intake()
		Area.WORKSHOP:
			samples = _workshop()
		Area.GALLERY:
			samples = _gallery()
		Area.WATCH_YARD:
			samples = _watch_yard()
		Area.COURT:
			samples = _court()
		Area.WATER_TANK:
			samples = _water_tank()
		Area.CHIMNEY:
			samples = _chimney()
		Area.TERRACES:
			samples = _terraces()
	return SynthKit.level(samples, RMS, PEAK)


## Capas de aire que comparten varias áreas; se escriben una vez.
static func _air(id: StringName, noise_seed: int, low_hz: float,
		high_hz: float) -> PackedFloat32Array:
	return SoundCache.fetch(id, func() -> PackedFloat32Array:
		return SynthKit.level(SynthKit.band(SynthKit.white(COUNT, noise_seed), low_hz, high_hz),
				0.2, 1.0)).duplicate()


## Corriente bajo techo: grave y sin ráfagas.
static func _draft() -> PackedFloat32Array:
	return _air(&"air_draft", 101, 70.0, 260.0)


## Viento de puna: abierto, con ráfagas de ciclos enteros para que el bucle empalme.
static func _puna(gust: int, depth: float) -> PackedFloat32Array:
	return _swell(_air(&"air_puna", 103, 140.0, 900.0), gust, depth)


static func _swell(samples: PackedFloat32Array, cycles: int, depth: float) -> PackedFloat32Array:
	var count: int = samples.size()
	for index: int in range(count):
		var turn: float = TAU * index / count
		samples[index] *= 1.0 - depth * (0.5 + 0.32 * cos(cycles * turn)
				+ 0.18 * cos((cycles * 2 + 1) * turn + 1.7))
	return samples


static func _place(base: PackedFloat32Array, layer: PackedFloat32Array, at_s: float,
		gain: float) -> PackedFloat32Array:
	return SynthKit.add_wrapped(base, layer, int(at_s * SynthKit.RATE), gain)


## Golpe lejano con sala: cada repetición, más floja.
static func _echoed(base: PackedFloat32Array, layer: PackedFloat32Array, at_s: float, gain: float,
		gap_s: float) -> void:
	for turn: int in range(4):
		_place(base, layer, at_s + turn * gap_s, gain * pow(0.5, turn))


static func _ping(seconds: float, tone_hz: float, decay: float) -> PackedFloat32Array:
	return SfxSynth.shape(SfxSynth.tone(seconds, tone_hz, tone_hz * 0.985), 0.003, decay)


## Hub: el óculo sopla como la boca de una botella.
static func _hub() -> PackedFloat32Array:
	var samples: PackedFloat32Array = _draft()
	var mouth: PackedFloat32Array = SynthKit.resonate(SynthKit.white(COUNT, 107), 233.0, 0.9975)
	SynthKit.add_wrapped(samples, _swell(SynthKit.level(mouth, 0.2, 1.0), 1, 0.8), 0, 0.9)
	return samples


## Patio de ingreso: tubos de luz y el panel que cuenta, un clic por segundo.
static func _intake() -> PackedFloat32Array:
	var samples: PackedFloat32Array = _draft()
	var tube: PackedFloat32Array = SynthKit.table([0.3, 1.0, 0.1, 0.6, 0.1, 0.35, 0.05, 0.2])
	SynthKit.sustain(samples, int(60.0 * SECONDS), 0.1, tube)
	var click: PackedFloat32Array = SfxSynth.shape(
			SfxSynth.noise(0.02, 3500.0, 1500.0, 109), 0.001, 3.0)
	SfxSynth.mix(click, _ping(0.05, 740.0, 3.0), 0.5)
	for second: int in range(int(SECONDS)):
		_place(samples, click, second, 0.9 if second % 2 == 0 else 0.6)
	return samples


## Taller: telares que no paran, con la lanzadera a contratiempo.
static func _workshop() -> PackedFloat32Array:
	var samples: PackedFloat32Array = _draft()
	SynthKit.sustain(samples, int(49.0 * SECONDS), 0.16, SynthKit.table([1.0, 0.7, 0.5, 0.3, 0.2]))
	var clack: PackedFloat32Array = SfxSynth.shape(
			SfxSynth.noise(0.07, 2400.0, 700.0, 113), 0.002, 2.5)
	SfxSynth.mix(clack, _ping(0.09, 340.0, 2.5), 0.7)
	var shuttle: PackedFloat32Array = SfxSynth.shape(
			SfxSynth.noise(0.16, 1800.0, 3200.0, 127), 0.05, 1.0)
	for beat: int in range(16):
		_place(samples, clack, beat * 0.5, 0.8 if beat % 2 == 0 else 0.55)
		_place(samples, shuttle, beat * 0.5 + 0.21, 0.25)
	return samples


## Galería: cadenas y rejas lejos, que la nave repite.
static func _gallery() -> PackedFloat32Array:
	var samples: PackedFloat32Array = _draft()
	var gate: PackedFloat32Array = _ping(0.7, 196.0, 2.5)
	SfxSynth.mix(gate, _ping(0.5, 523.0, 3.0), 0.45)
	SfxSynth.mix(gate, _ping(0.3, 1130.0, 3.0), 0.2)
	_echoed(samples, gate, 1.3, 0.75, 0.34)
	_echoed(samples, gate, 5.6, 0.4, 0.34)
	for link: int in range(5):
		_echoed(samples, _ping(0.12, 1500.0 + 170.0 * (link * 3 % 5), 3.0), 3.4 + link * 0.13,
				0.16, 0.29)
	return samples


## Patio de vigilancia: viento y el motor del reflector, que va y vuelve.
static func _watch_yard() -> PackedFloat32Array:
	var samples: PackedFloat32Array = _puna(2, 0.6)
	var motor: PackedFloat32Array = SynthKit.silence(COUNT)
	SynthKit.sustain(motor, int(118.0 * SECONDS), 0.2, SynthKit.table([1.0, 0.5, 0.6, 0.2, 0.3]))
	return SynthKit.add_wrapped(samples, _swell(motor, 2, 1.0), 0, 1.0)


## Cancha: la malla y los fierros del arco tintinean con cada ráfaga.
static func _court() -> PackedFloat32Array:
	var samples: PackedFloat32Array = _puna(2, 0.75)
	var rng := RandomNumberGenerator.new()
	rng.seed = 131
	for clink: int in range(18):
		var gust: float = 2.0 + 4.0 * (clink % 2)
		_place(samples, _ping(rng.randf_range(0.08, 0.3), rng.randf_range(1250.0, 2700.0), 3.0),
				gust + rng.randfn(0.0, 0.5), rng.randf_range(0.1, 0.35))
	return samples


## Tanque de agua: gotas dentro de la chapa y su panza que resuena.
static func _water_tank() -> PackedFloat32Array:
	var samples: PackedFloat32Array = _puna(3, 0.7)
	var belly: PackedFloat32Array = SynthKit.resonate(SynthKit.white(COUNT, 137), 146.0, 0.998)
	SynthKit.add_wrapped(samples, SynthKit.level(belly, 0.2, 1.0), 0, 0.5)
	for drop: Array in [[0.6, 980.0], [2.1, 1240.0], [3.3, 860.0], [4.9, 1100.0], [6.7, 930.0]]:
		var plop: PackedFloat32Array = SfxSynth.shape(
				SfxSynth.tone(0.09, drop[1] * 0.7, drop[1] * 1.35), 0.003, 1.6)
		_echoed(samples, plop, drop[0], 0.6, 0.17)
	return samples


## Chimenea: el viento cruza la boca y el ladrillo canta grave, con su quinta.
static func _chimney() -> PackedFloat32Array:
	var samples: PackedFloat32Array = _puna(1, 0.7)
	var breath: PackedFloat32Array = SynthKit.white(COUNT, 139)
	for mode: Array in [[92.0, 0.9], [276.0, 0.8], [460.0, 0.4]]:
		var pipe: PackedFloat32Array = SynthKit.resonate(breath, mode[0], 0.9985)
		SynthKit.add_wrapped(samples, _swell(SynthKit.level(pipe, 0.2, 1.0), 1, 0.7), 0, mode[1])
	return samples


## Andenes: el ichu silba en agudo, terraza tras terraza.
static func _terraces() -> PackedFloat32Array:
	var samples: PackedFloat32Array = _puna(2, 0.6)
	var straw: PackedFloat32Array = _air(&"air_straw", 149, 2200.0, 6500.0)
	for step: int in range(3):
		SynthKit.add_wrapped(samples, _swell(straw.duplicate(), 2, 1.0), step * COUNT / 9,
				0.5 - 0.13 * step)
	return samples
