class_name ImpactSynth
extends RefCounted
## Golpes por material y fuerza. Cada uno tiene tres capas (fondo, cuerpo que resuena y restos)
## y varias versiones distintas; `pick` nunca da dos veces seguidas la misma.

enum Surface { METAL, STONE, EARTH, ENERGY }

const VARIANTS := 4
## Desde esta fuerza (0..1) suena la versión pesada: más larga, con más fondo y más restos.
const HEAVY_FROM := 0.45
const PITCH_SPREAD := 0.07
const DB_LIGHT := -9.0
const PEAK := 0.83
## Por material: fondo (Hz), resonancias (Hz), caída del cuerpo (s), corte de los restos (Hz).
const RECIPES: Dictionary = {
	Surface.METAL: {"low": 72.0, "modes": [410.0, 1130.0, 2170.0], "ring_s": 0.11, "bits": 6500.0},
	Surface.STONE: {"low": 64.0, "modes": [290.0, 520.0, 840.0], "ring_s": 0.035, "bits": 3200.0},
	Surface.EARTH: {"low": 52.0, "modes": [210.0, 340.0, 480.0], "ring_s": 0.045, "bits": 1300.0},
	Surface.ENERGY: {
		"low": 95.0, "modes": [620.0, 1480.0, 2960.0], "ring_s": 0.05, "bits": 9000.0,
	},
}

static var _last: Dictionary = {}


static func surface_of(type: Enums.DamageType) -> Surface:
	match type:
		Enums.DamageType.MISSILE, Enums.DamageType.RAM, Enums.DamageType.TOWER:
			return Surface.METAL
		Enums.DamageType.SHOCKWAVE, Enums.DamageType.MAGMA:
			return Surface.EARTH
	return Surface.ENERGY


## Versión para este golpe, distinta de la última de su material y peso.
static func pick(surface: Surface, strength: float, rng: RandomNumberGenerator) -> AudioStreamWAV:
	var heavy: bool = strength >= HEAVY_FROM
	var key: int = surface * 2 + int(heavy)
	var last: int = _last.get(key, -1)
	var variant: int = rng.randi_range(0, VARIANTS - 1)
	if variant == last:
		variant = (variant + rng.randi_range(1, VARIANTS - 1)) % VARIANTS
	_last[key] = variant
	return sound(surface, heavy, variant)


## Más fuerza, más grave; y nunca exactamente el mismo tono.
static func pitch(strength: float, rng: RandomNumberGenerator) -> float:
	return lerpf(1.1, 0.9, clampf(strength, 0.0, 1.0)) * (
			1.0 + rng.randf_range(-PITCH_SPREAD, PITCH_SPREAD))


## Volumen que se suma al del golpe: de DB_LIGHT (roce) a 0 (a fondo).
static func gain_db(strength: float) -> float:
	return lerpf(DB_LIGHT, 0.0, sqrt(clampf(strength, 0.0, 1.0)))


static func sound(surface: Surface, heavy: bool, variant: int) -> AudioStreamWAV:
	var key := StringName("impact_%d_%d_%d" % [surface, int(heavy), variant])
	return SoundCache.fetch(key, func() -> AudioStreamWAV:
		return SfxSynth.to_stream(render(surface, heavy, variant)))


static func render(surface: Surface, heavy: bool, variant: int) -> PackedFloat32Array:
	var recipe: Dictionary = RECIPES[surface]
	var rng := RandomNumberGenerator.new()
	rng.seed = 1000 + surface * 100 + int(heavy) * 10 + variant
	var seconds: float = 0.34 if heavy else 0.18
	var low: float = recipe.low * rng.randf_range(0.9, 1.12)
	var samples: PackedFloat32Array = SfxSynth.shape(
			SfxSynth.tone(seconds, low * 2.2, low * 0.8), 0.001, 4.0)
	SfxSynth.normalize(samples, 0.6 if heavy else 0.4)
	for mode: float in recipe.modes:
		var ring_s: float = minf(seconds, recipe.ring_s * (4.5 if heavy else 3.0))
		var tone_hz: float = mode * rng.randf_range(0.88, 1.14)
		SfxSynth.mix(samples, SfxSynth.shape(
				SfxSynth.tone(ring_s, tone_hz, tone_hz * 0.97), 0.001, 3.0),
				rng.randf_range(0.3, 0.5))
	SfxSynth.mix(samples, SfxSynth.shape(SfxSynth.noise(0.05, recipe.bits, recipe.bits * 0.3,
			rng.randi()), 0.0008, 2.0), 0.8)
	var bits: int = rng.randi_range(3, 5) if heavy else 1
	for _bit: int in range(bits):
		var place: float = rng.randf_range(0.04, seconds * 0.7)
		SfxSynth.mix(samples, SfxSynth.shape(SfxSynth.noise(0.03, recipe.bits, recipe.bits * 0.5,
				rng.randi()), 0.0008, 3.0), rng.randf_range(0.12, 0.3), place)
	return SfxSynth.normalize(SfxSynth.shape(samples, 0.0008, 0.5, 0.02), PEAK)
