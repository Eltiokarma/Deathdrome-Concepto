class_name ContactVoice
extends RefCounted
## Rodadura y derrape de un Runner. Solo escucha: lee velocidad, suelo y zona. La rodadura va muy
## por debajo del motor; lo que se tiene que notar es el derrape.

## A fondo, unos 11 dB debajo del motor del jugador y de los ajenos.
const ROLL_LOCAL_GAIN := 0.05
const ROLL_REMOTE_GAIN := 0.028
const SKID_LOCAL_GAIN := 0.15
const SKID_REMOTE_GAIN := 0.09
const UNIT_SIZE_M := 4.0
const MAX_DISTANCE_M := 45.0
## De costado (m/s): asoma cuando la llanta empieza a perder agarre y a 5, donde vibra el mando,
## ya manda. Doblando a tope los Runners llegan a entre 4,9 (Lloqlla, Chikchi) y 7,3 (Kuntur).
const SKID_FROM_MPS := 3.0
const SKID_FULL_MPS := 6.5
const SKID_SOFT := 0.2
## El derrape entra de golpe y se suelta con cola; la rodadura sigue a la velocidad.
const SKID_ATTACK_S := 0.012
const SKID_TAIL_S := 0.09
const ROLL_FADE_S := 0.05
## Cada derrape empieza agudo y cae a su tono.
const SKID_START_PITCH := 1.18
const SKID_SETTLE_S := 0.12
const GROUND_CROSS_S := 0.2
## Zonas de tierra o pasto; en las demás se rueda sobre piedra u hormigón.
const EARTH_AREAS: Array[int] = [5, 8]

var roll: AudioStreamPlayer3D
var skid: AudioStreamPlayer3D
var roll_gain: float = 0.0
var skid_gain: float = 0.0
## 0 piedra, 1 tierra.
var earth: float = 0.0
var area: int = -1
var _since_skid_s: float = 0.0


static func sideways_mps(runner: Runner) -> float:
	return absf(runner.velocity.dot(runner.global_basis.x))


## `grounded`: el Runner puede sonar y sus llantas tocan el suelo.
func step(runner: Runner, grounded: bool, local: bool, delta: float) -> void:
	var pace: float = clampf(AudioDirector.speed_ratio(runner), 0.0, 1.0)
	earth = move_toward(earth, 1.0 if area in EARTH_AREAS else 0.0, delta / GROUND_CROSS_S)
	var roll_target: float = 0.0
	var skid_target: float = 0.0
	if grounded:
		roll_target = (ROLL_LOCAL_GAIN if local else ROLL_REMOTE_GAIN) * pow(pace, 0.7)
		var slide: float = sideways_mps(runner)
		if slide > SKID_FROM_MPS:
			skid_target = (SKID_LOCAL_GAIN if local else SKID_REMOTE_GAIN) * lerpf(SKID_SOFT, 1.0,
					clampf(inverse_lerp(SKID_FROM_MPS, SKID_FULL_MPS, slide), 0.0, 1.0))
	_since_skid_s = _since_skid_s + delta if skid_target > 0.0 else 0.0
	roll_gain = lerpf(roll_gain, roll_target, 1.0 - exp(-delta / ROLL_FADE_S))
	skid_gain = lerpf(skid_gain, skid_target,
			1.0 - exp(-delta / (SKID_ATTACK_S if skid_target > skid_gain else SKID_TAIL_S)))
	var weight: float = EngineSynth.mass_pitch(runner.stats.mass)
	roll.pitch_scale = weight * lerpf(0.75, 1.2, pace)
	skid.pitch_scale = weight * (1.0 + (SKID_START_PITCH - 1.0) * exp(-_since_skid_s / SKID_SETTLE_S))
	ContactSynth.apply(roll.stream, ContactSynth.roll_weights(earth, pace))
	ContactSynth.apply(skid.stream, ContactSynth.skid_weights(earth))
