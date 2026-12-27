class_name EngineSynth
extends RefCounted
## Motor de moto de dos cilindros en tres capas (ralentí, medio, alto) que se cruzan según las
## revoluciones, con cinco marchas: el tono sube, cae al cambiar y vuelve a subir.
## Las tres capas se escriben a las mismas vueltas de referencia y con sus explosiones en el
## mismo sitio, así caben en un solo reproductor y `pitch_scale` las mueve juntas.

## Vueltas a las que cada capa suena con su timbre natural.
const BASES_RPM: Array[float] = [2200.0, 4800.0, 8200.0]
const REFERENCE_RPM := 4800.0
const IDLE_RPM := 1900.0
const LIMIT_RPM := 9500.0
const UPSHIFT_RPM := 8800.0
const DOWNSHIFT_RPM := 4300.0
## Fracción de la velocidad máxima a la que cada marcha llegaría a LIMIT_RPM.
const GEAR_TOPS: Array[float] = [0.24, 0.42, 0.62, 0.85, 1.3]
## Al cambiar se corta el gas un instante, y no se vuelve a cambiar hasta pasado otro.
const SHIFT_CUT_S := 0.1
const SHIFT_WAIT_S := 0.3
const RPM_RESPONSE_S := 0.05
## En el aire y con gas la rueda no empuja nada: el motor se suelta.
const AIR_REV := 1.12
const MASS_PITCH_MIN := 0.8
const MASS_PITCH_MAX := 1.2

const RMS := 0.2
const PEAK := 0.83
## Cruce entre capas, más suave que la recta: con ella el motor perdía 2,6 dB a mitad.
const CROSS_CURVE := 0.72
const CYCLES := 16
const SAMPLES_PER_CYCLE := 552
const BURST_S := 0.09
## Resonancias del escape (Hz, fuerza, caída en s). El cuerpo está en 400–1800 Hz: por debajo
## de 250 Hz un altavoz de portátil no lo da.
const RESONANCES: Array[Vector3] = [
	Vector3(95.0, 0.45, 0.03), Vector3(190.0, 0.5, 0.022), Vector3(410.0, 1.25, 0.014),
	Vector3(860.0, 1.3, 0.008), Vector3(1750.0, 0.75, 0.004),
]


## Marcha y vueltas de un Runner. Solo suena: no toca la física.
class Gearbox:
	extends RefCounted
	var gear: int = 0
	var rpm: float = IDLE_RPM
	var cut_s: float = 0.0
	var _wait_s: float = 0.0

	func step(ratio: float, throttle: float, airborne: bool, delta: float) -> void:
		cut_s = maxf(0.0, cut_s - delta)
		_wait_s = maxf(0.0, _wait_s - delta)
		var target: float = _target(ratio)
		if _wait_s <= 0.0 and target > UPSHIFT_RPM and gear < GEAR_TOPS.size() - 1:
			gear += 1
			cut_s = SHIFT_CUT_S
			_wait_s = SHIFT_WAIT_S
			target = _target(ratio)
		elif target < DOWNSHIFT_RPM and gear > 0:
			gear -= 1
			target = _target(ratio)
		if airborne and throttle > 0.0:
			target = minf(LIMIT_RPM, target * AIR_REV)
		rpm = lerpf(rpm, target, 1.0 - exp(-delta / RPM_RESPONSE_S))

	func _target(ratio: float) -> float:
		return clampf(LIMIT_RPM * maxf(ratio, 0.0) / GEAR_TOPS[gear], IDLE_RPM, LIMIT_RPM)


## Peso de cada capa a `rpm`.
static func weights(rpm: float) -> Array[float]:
	var result: Array[float] = [0.0, 0.0, 0.0]
	if rpm <= BASES_RPM[0]:
		result[0] = 1.0
	elif rpm >= BASES_RPM[2]:
		result[2] = 1.0
	else:
		var upper: int = 1 if rpm <= BASES_RPM[1] else 2
		var part: float = inverse_lerp(BASES_RPM[upper - 1], BASES_RPM[upper], rpm)
		result[upper] = pow(part, CROSS_CURVE)
		result[upper - 1] = pow(1.0 - part, CROSS_CURVE)
	return result


## Los pesados suenan más graves.
static func mass_pitch(mass: float) -> float:
	return clampf(sqrt(1.0 / maxf(mass, 0.01)), MASS_PITCH_MIN, MASS_PITCH_MAX)


static func pitch(rpm: float, mass: float) -> float:
	return mass_pitch(mass) * rpm / REFERENCE_RPM


## Las tres capas en un reproductor. Una por Runner: cada uno lleva sus volúmenes.
static func make_stream() -> AudioStreamSynchronized:
	var stack := AudioStreamSynchronized.new()
	stack.stream_count = BASES_RPM.size()
	for index: int in range(BASES_RPM.size()):
		stack.set_sync_stream(index, layer(index))
	return stack


static func apply(stack: AudioStreamSynchronized, rpm: float) -> void:
	var mix: Array[float] = weights(rpm)
	for index: int in range(mix.size()):
		stack.set_sync_stream_volume(index, linear_to_db(maxf(mix[index], 0.0001)))


static func layer(index: int) -> AudioStreamWAV:
	return SoundCache.fetch(StringName("engine_%d" % index), func() -> AudioStreamWAV:
		return SfxSynth.to_stream(render(index), true))


## Un bucle de `CYCLES` ciclos. Las explosiones no van parejas ni son iguales: eso le da
## carácter. Las resonancias se escriben ya corregidas por el tono al que sonará la capa.
static func render(index: int) -> PackedFloat32Array:
	var speed: float = BASES_RPM[index] / REFERENCE_RPM
	var count: int = CYCLES * SAMPLES_PER_CYCLE
	var samples: PackedFloat32Array = SynthKit.silence(count)
	var body: PackedFloat32Array = _burst(speed)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for cycle: int in range(CYCLES):
		for beat: Vector2 in [Vector2(0.0, 1.0), Vector2(0.375, 0.86)]:
			var place: float = cycle + beat.x + rng.randf_range(-0.006, 0.006)
			var start: int = int(place * SAMPLES_PER_CYCLE)
			var force: float = beat.y * rng.randf_range(0.86, 1.14)
			SynthKit.add_wrapped(samples, body, start, force)
			SynthKit.add_wrapped(samples, _puff(speed, rng.randi()), start, force * 0.7)
	SfxSynth.normalize(samples, 1.0)
	var mean: float = 0.0
	for place: int in range(count):
		samples[place] = tanh(samples[place] * 1.8)
		mean += samples[place] / count
	for place: int in range(count):
		samples[place] -= mean
	return SynthKit.level(samples, RMS, PEAK)


static func _burst(speed: float) -> PackedFloat32Array:
	var samples: PackedFloat32Array = SynthKit.silence(int(BURST_S * speed * SfxSynth.MIX_RATE))
	for index: int in range(samples.size()):
		var time: float = index / speed / SfxSynth.MIX_RATE
		for tone: Vector3 in RESONANCES:
			samples[index] += tone.y * exp(-time / tone.z) * sin(TAU * tone.x * time)
	return SfxSynth.shape(samples, 0.0006, 0.0, 0.004)


## Soplido de gas de cada explosión.
static func _puff(speed: float, noise_seed: int) -> PackedFloat32Array:
	var samples: PackedFloat32Array = SfxSynth.noise(0.02 * speed, 3200.0, 1800.0, noise_seed)
	return SfxSynth.shape(samples, 0.0006, 3.0, 0.002)
