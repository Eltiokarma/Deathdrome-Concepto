class_name ContactSynth
extends RefCounted
## Lo que suena donde la llanta toca el suelo: rodadura y derrape, en piedra y en tierra. Es ruido
## sin nota fija, para no confundirse con el motor; solo el derrape en piedra chirría.

enum Ground { STONE, EARTH }
## Capas de la rodadura. Cada suelo lleva dos bucles de largo distinto: juntos tardan más de
## medio minuto en repetirse. La grava es aparte porque entra con la velocidad.
enum Roll { STONE_A, STONE_B, EARTH_A, EARTH_B, GRIT }

const ROLL_S: Array[float] = [1.51, 1.97, 1.61, 2.03, 1.79]
const SKID_S := 1.27
const RMS := 0.2
const PEAK := 0.83
## Granos por segundo de la grava, y cuánto fondo parejo queda entre grano y grano.
const GRAINS_PER_S := 70.0
const GRIT_BED := 0.35


static func roll(id: Roll) -> AudioStreamWAV:
	return SoundCache.fetch(StringName("roll_%d" % id), func() -> AudioStreamWAV:
		return SfxSynth.to_stream(render_roll(id), true))


static func skid(ground: Ground) -> AudioStreamWAV:
	return SoundCache.fetch(StringName("skid_%d" % ground), func() -> AudioStreamWAV:
		return SfxSynth.to_stream(render_skid(ground), true))


## Todas las capas en un reproductor: cada Runner lleva sus volúmenes.
static func make_roll() -> AudioStreamSynchronized:
	return _stack(Roll.values().map(func(id: int) -> AudioStreamWAV: return roll(id)))


static func make_skid() -> AudioStreamSynchronized:
	return _stack(Ground.values().map(func(id: int) -> AudioStreamWAV: return skid(id)))


static func _stack(sounds: Array) -> AudioStreamSynchronized:
	var stack := AudioStreamSynchronized.new()
	stack.stream_count = sounds.size()
	for index: int in range(sounds.size()):
		stack.set_sync_stream(index, sounds[index])
	return stack


## Peso de cada capa de rodadura. `earth` va de 0 (piedra) a 1 (tierra) y se cruza en curva: con
## una recta el nivel se hunde a mitad de camino. `pace` es la velocidad, de 0 a 1.
static func roll_weights(earth: float, pace: float) -> Array[float]:
	var stone: float = cos(earth * PI * 0.5) * sqrt(0.5)
	var soil: float = sin(earth * PI * 0.5) * sqrt(0.5)
	return [stone, stone, soil, soil, soil * smoothstep(0.15, 0.8, pace)]


static func skid_weights(earth: float) -> Array[float]:
	return [cos(earth * PI * 0.5), sin(earth * PI * 0.5)]


static func apply(stack: AudioStreamSynchronized, weights: Array[float]) -> void:
	for index: int in range(weights.size()):
		stack.set_sync_stream_volume(index, linear_to_db(maxf(weights[index], 0.0001)))


static func render_roll(id: Roll) -> PackedFloat32Array:
	var count: int = int(ROLL_S[id] * SfxSynth.MIX_RATE)
	var air: PackedFloat32Array = SynthKit.white(count, 700 + id)
	var samples: PackedFloat32Array
	match id:
		Roll.STONE_A, Roll.STONE_B:
			# Goma sobre losa: siseo parejo y seco.
			samples = SynthKit.band(air, 420.0, 1900.0)
			SynthKit.add_wrapped(samples, SynthKit.band(air, 1500.0, 5000.0), count / 3, 0.35)
		Roll.EARTH_A, Roll.EARTH_B:
			# Tierra: más abajo y sin brillo.
			samples = SynthKit.band(air, 150.0, 620.0)
			SynthKit.add_wrapped(samples, SynthKit.band(air, 500.0, 1100.0), count / 3, 0.4)
		_:
			return SynthKit.level(_grit(count, 40), RMS, PEAK)
	return SynthKit.level(samples, RMS, PEAK)


static func render_skid(ground: Ground) -> PackedFloat32Array:
	var count: int = int(SKID_S * SfxSynth.MIX_RATE)
	var air: PackedFloat32Array = SynthKit.white(count, 720 + ground)
	# El roce es el mismo en los dos: una joroba ancha entre 300 y 700 Hz.
	var samples: PackedFloat32Array = SynthKit.band(air, 300.0, 700.0)
	SynthKit.level(samples, RMS, PEAK)
	if ground == Ground.EARTH:
		SynthKit.add_wrapped(samples, SynthKit.level(_grit(count, 41), RMS, PEAK), 0, 1.1)
		return SynthKit.level(samples, RMS, PEAK)
	# En piedra manda el chirrido: la goma se pega y se suelta, así que la nota tiembla.
	var squeal: PackedFloat32Array = SynthKit.resonate(air, 940.0, 0.992)
	SynthKit.add_wrapped(squeal, SynthKit.resonate(air, 1410.0, 0.99), 0, 0.6)
	SynthKit.add_wrapped(squeal, SynthKit.resonate(air, 2350.0, 0.985), 0, 0.3)
	SynthKit.add_wrapped(samples, SynthKit.level(squeal, RMS, PEAK), 0, 1.5)
	return SynthKit.level(samples, RMS, PEAK)


## Piedritas: granos sueltos al azar sobre un fondo plano que nunca se calla.
static func _grit(count: int, grit_seed: int) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = grit_seed
	var samples: PackedFloat32Array = SynthKit.band(SynthKit.white(count, grit_seed), 900.0, 7000.0)
	SynthKit.level(samples, GRIT_BED * RMS, PEAK)
	for _grain: int in range(int(GRAINS_PER_S * count / SfxSynth.MIX_RATE)):
		var tone_hz: float = rng.randf_range(1800.0, 5200.0)
		var grain: PackedFloat32Array = SfxSynth.shape(
				SfxSynth.noise(rng.randf_range(0.004, 0.014), tone_hz, tone_hz * 0.6, rng.randi()),
				0.0005, 3.0, 0.001)
		SynthKit.add_wrapped(samples, grain, rng.randi_range(0, count - 1),
				rng.randf_range(0.15, 0.7))
	return samples
