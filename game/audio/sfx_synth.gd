class_name SfxSynth
extends RefCounted
## PUR-073: todo el sonido del juego se sintetiza aquí (osciladores, barridos, ruido filtrado
## y envolventes). Ningún archivo de audio externo: cada sonido es una receta en código que
## se genera una vez como PCM mono de 16 bits y queda en caché (SoundCache). El motor, los
## golpes, la música y el ambiente tienen su propio sintetizador al lado.

enum Wave { SINE, SQUARE, SAW, TRIANGLE }

const MIX_RATE := 22050
## Pico de cada sonido tras normalizar (≈ -1,6 dBFS): la mezcla la decide AudioDirector.
const PEAK := 0.83
## Al dar la vuelta, Godot interpola con las muestras que siguen al final del bucle. Sin nada
## detrás, cada vuelta hacía un clic (medido): se repite ahí el principio.
const LOOP_GUARD := 8
const ATTACK_S := 0.004
const RELEASE_S := 0.012

const LASER: StringName = &"laser"
const BARRIER_DEPLOY: StringName = &"barrier_deploy"
const BARRIER_HIT: StringName = &"barrier_hit"
const MISSILE_LAUNCH: StringName = &"missile_launch"
const SHOCKWAVE_CHARGE: StringName = &"shockwave_charge"
const SHOCKWAVE_BLAST: StringName = &"shockwave_blast"
const SHOCKWAVE_CANCEL: StringName = &"shockwave_cancel"
const RAM_DASH: StringName = &"ram_dash"
const ION_WHIP: StringName = &"ion_whip"
const DRAINER: StringName = &"drainer"
const EXPLOSION: StringName = &"explosion"
const FUSION_TOWER: StringName = &"fusion_tower"
const ANTIGRAV_ON: StringName = &"antigrav_on"
const ANTIGRAV_OFF: StringName = &"antigrav_off"
const LOCK_WARNING: StringName = &"lock_warning"
const PURGE_SIREN: StringName = &"purge_siren"
const ASCEND: StringName = &"ascend"
const LINK_PORTAL: StringName = &"link_portal"
const PICKUP: StringName = &"pickup"
const DEFENSE: StringName = &"defense"
const SHIELD_BREAK: StringName = &"shield_break"
const COUNTDOWN_BEEP: StringName = &"countdown_beep"
const COUNTDOWN_GO: StringName = &"countdown_go"
const QUOTA_REACHED: StringName = &"quota_reached"

const LOOPS: Array[StringName] = [LASER]
const IDS: Array[StringName] = [
	LASER, BARRIER_DEPLOY, BARRIER_HIT, MISSILE_LAUNCH, SHOCKWAVE_CHARGE,
	SHOCKWAVE_BLAST, SHOCKWAVE_CANCEL, RAM_DASH, ION_WHIP, DRAINER,
	EXPLOSION, FUSION_TOWER, ANTIGRAV_ON, ANTIGRAV_OFF,
	LOCK_WARNING, PURGE_SIREN,
	ASCEND, LINK_PORTAL, PICKUP, DEFENSE, SHIELD_BREAK, COUNTDOWN_BEEP, COUNTDOWN_GO,
	QUOTA_REACHED,
]
## Sonidos grandes con versión lejana (docs/09 §5): lejos es menos agudos, comienzo más blando
## y más sala, no solo menos volumen.
const FAR_IDS: Array[StringName] = [
	EXPLOSION, MISSILE_LAUNCH, SHOCKWAVE_BLAST, FUSION_TOWER, SHIELD_BREAK,
]
const FAR_CUTOFF_HZ := 1100.0
const FAR_ATTACK_S := 0.03
## Eco de la sala: [retraso en s, nivel]. Tiempos sin relación entre sí, para que no canten.
const FAR_TAPS: Array[Vector2] = [
	Vector2(0.0, 0.7), Vector2(0.083, 0.5), Vector2(0.151, 0.42), Vector2(0.263, 0.32),
	Vector2(0.397, 0.22), Vector2(0.571, 0.13),
]


## Sonido listo para reproducir; se genera la primera vez y después sale de la caché.
static func stream(id: StringName) -> AudioStreamWAV:
	return SoundCache.fetch(id, func() -> AudioStreamWAV:
		var samples: PackedFloat32Array = render(id)
		return null if samples.is_empty() else to_stream(samples, is_loop(id)))


## Versión lejana de uno de FAR_IDS.
static func far_stream(id: StringName) -> AudioStreamWAV:
	return SoundCache.fetch(StringName("far_%s" % id), func() -> AudioStreamWAV:
		return to_stream(render_far(id)))


static func render_far(id: StringName) -> PackedFloat32Array:
	var near: PackedFloat32Array = shape(low_pass(_recipe(id), FAR_CUTOFF_HZ), FAR_ATTACK_S, 0.0)
	var samples := PackedFloat32Array()
	for tap: Vector2 in FAR_TAPS:
		mix(samples, near, tap.y, tap.x)
	return normalize(shape(samples, ATTACK_S, 0.0, 0.1), PEAK)


static func is_loop(id: StringName) -> bool:
	return id in LOOPS


## Muestras normalizadas (-1..1) de la receta `id`; vacío si el id no existe.
static func render(id: StringName) -> PackedFloat32Array:
	var samples: PackedFloat32Array = _recipe(id)
	if samples.is_empty():
		return samples
	return normalize(samples, PEAK)


static func to_stream(samples: PackedFloat32Array, looped: bool = false) -> AudioStreamWAV:
	var data := PackedByteArray()
	var guard: int = mini(LOOP_GUARD, samples.size()) if looped else 0
	data.resize((samples.size() + guard) * 2)
	for index: int in range(samples.size()):
		data.encode_s16(index * 2, int(round(clampf(samples[index], -1.0, 1.0) * 32767.0)))
	for index: int in range(guard):
		data.encode_s16((samples.size() + index) * 2, data.decode_s16(index * 2))
	var sound := AudioStreamWAV.new()
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate = MIX_RATE
	sound.stereo = false
	sound.data = data
	if looped:
		sound.loop_mode = AudioStreamWAV.LOOP_FORWARD
		sound.loop_begin = 0
		sound.loop_end = samples.size()
	return sound


## Muestras (-1..1) de un AudioStreamWAV mono de 16 bits, sin la guarda del bucle: sirve para
## medir y para pruebas.
static func samples_of(sound: AudioStreamWAV) -> PackedFloat32Array:
	# `sound.data` copia el búfer entero en cada lectura: se pide una sola vez.
	var data: PackedByteArray = sound.data
	var samples := PackedFloat32Array()
	var looped: bool = sound.loop_mode == AudioStreamWAV.LOOP_FORWARD
	samples.resize(sound.loop_end if looped else data.size() / 2)
	for index: int in range(samples.size()):
		samples[index] = data.decode_s16(index * 2) / 32768.0
	return samples


static func peak_of(samples: PackedFloat32Array) -> float:
	var peak: float = 0.0
	for value: float in samples:
		peak = maxf(peak, absf(value))
	return peak


static func rms_of(samples: PackedFloat32Array) -> float:
	if samples.is_empty():
		return 0.0
	var total: float = 0.0
	for value: float in samples:
		total += value * value
	return sqrt(total / samples.size())


## Oscilador con barrido exponencial de `from_hz` a `to_hz` y vibrato opcional.
static func tone(seconds: float, from_hz: float, to_hz: float, wave: Wave = Wave.SINE,
		vibrato_hz: float = 0.0, vibrato_depth: float = 0.0) -> PackedFloat32Array:
	var samples := PackedFloat32Array()
	var count: int = int(seconds * MIX_RATE)
	samples.resize(count)
	var ratio: float = to_hz / from_hz
	var phase: float = 0.0
	for index: int in range(count):
		var time: float = float(index) / MIX_RATE
		var frequency: float = from_hz * pow(ratio, float(index) / count)
		frequency *= 1.0 + vibrato_depth * sin(TAU * vibrato_hz * time)
		phase += frequency / MIX_RATE
		samples[index] = _wave(wave, phase)
	return samples


## Ruido blanco con filtro de un polo cuyo corte barre de `from_hz` a `to_hz`.
## `high_pass` devuelve lo que el filtro quita: siseo y cristal en vez de trueno.
static func noise(seconds: float, from_hz: float, to_hz: float, noise_seed: int,
		high_pass: bool = false) -> PackedFloat32Array:
	var samples := PackedFloat32Array()
	var count: int = int(seconds * MIX_RATE)
	samples.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = noise_seed
	var ratio: float = to_hz / from_hz
	var low: float = 0.0
	for index: int in range(count):
		var cutoff: float = from_hz * pow(ratio, float(index) / count)
		var white: float = rng.randf_range(-1.0, 1.0)
		low += (1.0 - exp(-TAU * cutoff / MIX_RATE)) * (white - low)
		samples[index] = white - low if high_pass else low
	return samples


## Envolvente: ataque lineal, caída `pow(1 - t, decay)` (0 = sostenida) y cierre a cero.
static func shape(samples: PackedFloat32Array, attack_s: float = ATTACK_S,
		decay: float = 1.0, release_s: float = RELEASE_S) -> PackedFloat32Array:
	var count: int = samples.size()
	var attack: float = maxf(1.0, attack_s * MIX_RATE)
	var release: float = maxf(1.0, release_s * MIX_RATE)
	for index: int in range(count):
		var gain: float = minf(1.0, index / attack) * minf(1.0, (count - 1 - index) / release)
		if decay > 0.0:
			gain *= pow(1.0 - float(index) / count, decay)
		samples[index] *= gain
	return samples


## Suma `layer` sobre `base` desde `offset_s`; alarga la base si hace falta.
static func mix(base: PackedFloat32Array, layer: PackedFloat32Array, gain: float = 1.0,
		offset_s: float = 0.0) -> PackedFloat32Array:
	var start: int = int(offset_s * MIX_RATE)
	if base.size() < start + layer.size():
		base.resize(start + layer.size())
	for index: int in range(layer.size()):
		base[start + index] += layer[index] * gain
	return base


static func normalize(samples: PackedFloat32Array, peak: float) -> PackedFloat32Array:
	var current: float = peak_of(samples)
	if current <= 0.0:
		return samples
	var gain: float = peak / current
	for index: int in range(samples.size()):
		samples[index] *= gain
	return samples


## Capa de un bucle: `cycles` ciclos enteros en todo el búfer, para que el final empalme
## con el principio sin clic. La modulación de fase también usa ciclos enteros.
static func loop_layer(base: PackedFloat32Array, wave: Wave, cycles: int, gain: float,
		wobble_cycles: int = 0, wobble_depth: float = 0.0) -> PackedFloat32Array:
	var count: int = base.size()
	for index: int in range(count):
		var turn: float = float(index) / count
		var phase: float = cycles * turn + wobble_depth * sin(TAU * wobble_cycles * turn)
		base[index] += _wave(wave, phase) * gain
	return base


## Paso bajo de un polo dando dos vueltas al bucle: la segunda ya sale empalmada.
static func loop_low_pass(samples: PackedFloat32Array, cutoff_hz: float) -> PackedFloat32Array:
	var alpha: float = 1.0 - exp(-TAU * cutoff_hz / MIX_RATE)
	var low: float = 0.0
	for _turn: int in range(2):
		for index: int in range(samples.size()):
			low += alpha * (samples[index] - low)
			if _turn == 1:
				samples[index] = low
	return samples


static func low_pass(samples: PackedFloat32Array, cutoff_hz: float) -> PackedFloat32Array:
	var alpha: float = 1.0 - exp(-TAU * cutoff_hz / MIX_RATE)
	var low: float = 0.0
	for index: int in range(samples.size()):
		low += alpha * (samples[index] - low)
		samples[index] = low
	return samples


static func _wave(wave: Wave, phase: float) -> float:
	var turn: float = phase - floorf(phase)
	match wave:
		Wave.SINE:
			return sin(TAU * turn)
		Wave.SQUARE:
			return 1.0 if turn < 0.5 else -1.0
		Wave.SAW:
			return 2.0 * turn - 1.0
	return 1.0 - 4.0 * absf(turn - 0.5)


static func _silence(seconds: float) -> PackedFloat32Array:
	var samples := PackedFloat32Array()
	samples.resize(int(seconds * MIX_RATE))
	return samples


## Nota con envolvente propia sumada en `offset_s`: para arpegios y avisos de varias notas.
static func _note(base: PackedFloat32Array, offset_s: float, seconds: float, hz: float,
		wave: Wave, gain: float = 1.0) -> PackedFloat32Array:
	return mix(base, shape(tone(seconds, hz, hz, wave), ATTACK_S, 1.5), gain, offset_s)


static func _recipe(id: StringName) -> PackedFloat32Array:
	match id:
		LASER:
			return _laser()
		BARRIER_DEPLOY:
			return _barrier_deploy()
		BARRIER_HIT:
			return _barrier_hit()
		MISSILE_LAUNCH:
			return _missile_launch()
		SHOCKWAVE_CHARGE:
			return _shockwave_charge()
		SHOCKWAVE_BLAST:
			return _shockwave_blast()
		SHOCKWAVE_CANCEL:
			return shape(tone(0.3, 700.0, 110.0, Wave.SQUARE, 45.0, 0.25), ATTACK_S, 1.2)
		EXPLOSION:
			return _explosion()
		FUSION_TOWER:
			return _fusion_tower()
		LOCK_WARNING:
			return shape(tone(0.08, 1760.0, 1760.0, Wave.SQUARE), 0.003, 0.0, 0.01)
		PURGE_SIREN:
			return _purge_siren()
	return _interface_recipe(id)


static func _interface_recipe(id: StringName) -> PackedFloat32Array:
	match id:
		ASCEND:
			return _ascend()
		LINK_PORTAL:
			return _link_portal()
		PICKUP:
			return _note(_note(_silence(0.2), 0.0, 0.1, 880.0, Wave.TRIANGLE),
					0.08, 0.14, 1320.0, Wave.TRIANGLE)
		DEFENSE:
			return _defense()
		RAM_DASH:
			return _ram_dash()
		ION_WHIP:
			return _ion_whip()
		DRAINER:
			return _drainer()
		ANTIGRAV_ON:
			return _antigrav(220.0, 880.0)
		ANTIGRAV_OFF:
			return _antigrav(660.0, 165.0)
		SHIELD_BREAK:
			return _shield_break()
		COUNTDOWN_BEEP:
			return shape(tone(0.12, 660.0, 660.0), 0.004, 0.6, 0.02)
		COUNTDOWN_GO:
			return shape(mix(tone(0.45, 1320.0, 1320.0), tone(0.45, 660.0, 660.0), 0.5),
					0.004, 1.2, 0.03)
		QUOTA_REACHED:
			return _quota_reached()
	return PackedFloat32Array()


## Láser: zumbido agudo y trémulo; el director sube el tono con la rampa de daño.
static func _laser() -> PackedFloat32Array:
	var samples: PackedFloat32Array = _silence(0.2)
	loop_layer(samples, Wave.SQUARE, 176, 0.4, 6, 0.35)
	loop_layer(samples, Wave.SAW, 264, 0.3, 12, 0.2)
	loop_layer(samples, Wave.SINE, 352, 0.3)
	return loop_low_pass(samples, 4200.0)


static func _barrier_deploy() -> PackedFloat32Array:
	var samples: PackedFloat32Array = tone(0.35, 220.0, 880.0, Wave.TRIANGLE)
	mix(samples, noise(0.35, 2500.0, 6000.0, 7, true), 0.25)
	return shape(samples, 0.02, 0.7, 0.05)


static func _barrier_hit() -> PackedFloat32Array:
	var samples: PackedFloat32Array = tone(0.3, 95.0, 70.0, Wave.SQUARE, 60.0, 0.4)
	mix(samples, noise(0.3, 5000.0, 1500.0, 11, true), 0.7)
	return shape(samples, 0.002, 1.4)


static func _missile_launch() -> PackedFloat32Array:
	var samples: PackedFloat32Array = noise(0.7, 500.0, 3200.0, 13)
	mix(samples, tone(0.7, 190.0, 720.0, Wave.SAW), 0.22)
	return shape(samples, 0.03, 1.1, 0.08)


## Carga de la onda: sube y crece hasta cortar en seco justo antes de la descarga.
static func _shockwave_charge() -> PackedFloat32Array:
	var samples: PackedFloat32Array = tone(0.5, 110.0, 880.0, Wave.SINE, 28.0, 0.06)
	mix(samples, tone(0.5, 55.0, 440.0, Wave.TRIANGLE), 0.5)
	var count: int = samples.size()
	for index: int in range(count):
		samples[index] *= pow(float(index) / count, 1.5)
	return shape(samples, ATTACK_S, 0.0, 0.01)


static func _shockwave_blast() -> PackedFloat32Array:
	var samples: PackedFloat32Array = tone(0.9, 170.0, 34.0)
	mix(samples, noise(0.9, 2600.0, 140.0, 17), 0.8)
	mix(samples, tone(0.25, 900.0, 220.0, Wave.SAW), 0.2)
	return shape(samples, 0.002, 1.8)


## Embestida: rugido que sube de golpe y se sostiene mientras dura el impulso.
static func _ram_dash() -> PackedFloat32Array:
	var samples: PackedFloat32Array = tone(0.6, 70.0, 260.0, Wave.SAW, 36.0, 0.3)
	mix(samples, tone(0.6, 105.0, 390.0, Wave.SQUARE), 0.3)
	mix(samples, noise(0.6, 900.0, 4200.0, 43), 0.5)
	return shape(samples, 0.01, 0.6, 0.1)


## Látigo iónico: chasquido seco y agudo con una cola eléctrica que cae.
static func _ion_whip() -> PackedFloat32Array:
	var samples: PackedFloat32Array = tone(0.35, 3200.0, 420.0, Wave.SQUARE, 90.0, 0.5)
	mix(samples, shape(noise(0.08, 8000.0, 5000.0, 47, true), 0.001, 3.0), 1.0)
	mix(samples, tone(0.35, 1600.0, 210.0, Wave.SAW), 0.3)
	return shape(samples, 0.001, 1.6)


## Drenador: succión grave que baja temblando, como si se llevara la energía.
static func _drainer() -> PackedFloat32Array:
	var samples: PackedFloat32Array = tone(0.5, 620.0, 90.0, Wave.TRIANGLE, 22.0, 0.35)
	mix(samples, tone(0.5, 930.0, 135.0, Wave.SINE, 11.0, 0.2), 0.5)
	mix(samples, noise(0.5, 1800.0, 300.0, 53), 0.3)
	return shape(samples, 0.02, 1.0, 0.1)


static func _explosion() -> PackedFloat32Array:
	var samples: PackedFloat32Array = noise(1.3, 4200.0, 110.0, 19)
	mix(samples, tone(1.3, 95.0, 27.0), 0.9)
	mix(samples, shape(noise(0.5, 6000.0, 2500.0, 23, true), 0.002, 2.5), 0.5, 0.12)
	mix(samples, shape(noise(0.4, 5000.0, 2000.0, 29, true), 0.002, 2.5), 0.35, 0.4)
	return shape(samples, 0.002, 2.2)


## Torre de fusión: silbido de aviso que sube y, después, el trueno más grave del juego.
static func _fusion_tower() -> PackedFloat32Array:
	var samples: PackedFloat32Array = shape(tone(0.35, 320.0, 1900.0), 0.02, 0.0, 0.01)
	normalize(samples, 0.35)
	var boom: PackedFloat32Array = noise(1.5, 5200.0, 70.0, 31)
	mix(boom, tone(1.5, 62.0, 21.0), 1.0)
	mix(boom, tone(1.5, 440.0, 415.0, Wave.TRIANGLE), 0.12)
	mix(boom, tone(1.5, 466.0, 440.0, Wave.TRIANGLE), 0.12)
	return mix(samples, shape(boom, 0.002, 2.0), 1.0, 0.33)


## Sirena de la Purga: tres aullidos lentos de dos osciladores desafinados.
static func _purge_siren() -> PackedFloat32Array:
	var samples: PackedFloat32Array = _silence(2.4)
	var phase: float = 0.0
	for index: int in range(samples.size()):
		var time: float = float(index) / MIX_RATE
		var frequency: float = 700.0 - 280.0 * cos(TAU * 1.25 * time)
		phase += frequency / MIX_RATE
		samples[index] = _wave(Wave.SAW, phase) * 0.6 + _wave(Wave.SQUARE, phase * 0.502) * 0.4
	return shape(loop_low_pass(samples, 2600.0), 0.05, 0.0, 0.25)


static func _ascend() -> PackedFloat32Array:
	var samples: PackedFloat32Array = shape(tone(1.6, 300.0, 2400.0, Wave.SINE, 9.0, 0.02),
			0.3, 0.6, 0.3)
	normalize(samples, 0.35)
	var notes: Array[float] = [523.25, 659.25, 783.99, 1046.5, 1318.5, 1568.0]
	for index: int in range(notes.size()):
		_note(samples, 0.1 + index * 0.2, 0.5, notes[index], Wave.TRIANGLE, 0.5)
	return shape(samples, ATTACK_S, 0.0, 0.2)


## Portal de enlace: barrido corto hacia arriba con su eco una octava abajo.
static func _link_portal() -> PackedFloat32Array:
	var samples: PackedFloat32Array = tone(0.35, 220.0, 1760.0, Wave.SINE, 24.0, 0.03)
	mix(samples, tone(0.35, 110.0, 880.0, Wave.TRIANGLE), 0.5)
	return shape(samples, 0.01, 1.4, 0.08)


static func _defense() -> PackedFloat32Array:
	var samples: PackedFloat32Array = tone(0.4, 520.0, 780.0, Wave.SINE, 18.0, 0.04)
	mix(samples, tone(0.4, 260.0, 390.0, Wave.TRIANGLE), 0.6)
	return shape(samples, 0.03, 0.8, 0.08)


## Sección antigravedad: barrido con trémolo, hacia arriba al encender y hacia abajo al apagar.
static func _antigrav(from_hz: float, to_hz: float) -> PackedFloat32Array:
	var samples: PackedFloat32Array = tone(0.6, from_hz, to_hz, Wave.SINE, 14.0, 0.2)
	mix(samples, tone(0.6, from_hz * 1.5, to_hz * 1.5, Wave.TRIANGLE), 0.35)
	return shape(samples, 0.04, 0.9, 0.12)


static func _shield_break() -> PackedFloat32Array:
	var samples: PackedFloat32Array = noise(0.45, 7000.0, 3500.0, 37, true)
	mix(samples, tone(0.45, 2100.0, 300.0, Wave.SQUARE), 0.3)
	mix(samples, tone(0.2, 3100.0, 2900.0, Wave.TRIANGLE), 0.4)
	return shape(samples, 0.002, 2.0)


static func _quota_reached() -> PackedFloat32Array:
	var samples: PackedFloat32Array = _silence(0.6)
	_note(samples, 0.0, 0.16, 659.25, Wave.TRIANGLE)
	_note(samples, 0.13, 0.16, 880.0, Wave.TRIANGLE)
	_note(samples, 0.26, 0.34, 1174.66, Wave.TRIANGLE)
	return samples
