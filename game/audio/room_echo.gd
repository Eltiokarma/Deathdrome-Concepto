class_name RoomEcho
extends RefCounted
## Un solo eco para todos los sonidos sueltos del mundo; cambia con la zona de quien escucha.
## Techado: cola larga. A cielo abierto: corta y casi nada. Motores, rodadura, ambiente, avisos y
## botones no pasan por aquí: un eco continuo los embarraría.

const BUS: StringName = &"Sala"
## Al cruzar una puerta el eco pasa de una zona a la otra en este rato, sin salto.
const CROSS_S := 0.4
## Los graves tienen un solo dueño, el golpe: el eco no los repite.
const LOW_CUT := 0.2
const PREDELAY_MS := 20.0
## Por zona: [tamaño (largo de la cola), agudos que conserva, cantidad].
const ROOMS: Dictionary = {
	AmbienceSynth.Area.HUB: Vector3(0.55, 0.6, 0.2),
	AmbienceSynth.Area.INTAKE: Vector3(0.68, 0.5, 0.22),
	AmbienceSynth.Area.WORKSHOP: Vector3(0.75, 0.3, 0.24),
	AmbienceSynth.Area.GALLERY: Vector3(0.84, 0.6, 0.2),
	AmbienceSynth.Area.WATCH_YARD: Vector3(0.33, 0.6, 0.03),
	AmbienceSynth.Area.COURT: Vector3(0.33, 0.6, 0.02),
	AmbienceSynth.Area.WATER_TANK: Vector3(0.25, 0.8, 0.04),
	AmbienceSynth.Area.CHIMNEY: Vector3(0.3, 0.4, 0.03),
	AmbienceSynth.Area.TERRACES: Vector3(0.3, 0.4, 0.02),
}

var room := Vector3.ZERO


## Crea el bus con su eco, callado. Manda a `parent`: su volumen y su limitador también cuentan.
static func ensure_bus(parent: StringName) -> void:
	if AudioServer.get_bus_index(BUS) >= 0:
		return
	AudioServer.add_bus()
	var index: int = AudioServer.bus_count - 1
	AudioServer.set_bus_name(index, BUS)
	AudioServer.set_bus_send(index, parent)
	var reverb := AudioEffectReverb.new()
	reverb.dry = 1.0
	reverb.wet = 0.0
	reverb.hipass = LOW_CUT
	reverb.predelay_msec = PREDELAY_MS
	reverb.predelay_feedback = 0.0
	AudioServer.add_bus_effect(index, reverb)


## Acerca el eco al de `area_id`. Sin zona conocida (-1) se apaga y conserva el tamaño.
func tick(area_id: int, real_s: float) -> void:
	var target: Vector3 = ROOMS.get(area_id, Vector3(room.x, room.y, 0.0))
	room = room.lerp(target, 1.0 - exp(-real_s / CROSS_S))
	var reverb := AudioServer.get_bus_effect(AudioServer.get_bus_index(BUS), 0) as AudioEffectReverb
	reverb.room_size = room.x
	reverb.damping = room.y
	reverb.wet = room.z
