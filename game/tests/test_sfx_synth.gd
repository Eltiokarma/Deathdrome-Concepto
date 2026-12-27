extends GutTest
## PUR-073: cada efecto sintetizado tiene el formato esperado, suena y no satura.

## Duración esperada de cada sonido en segundos (los bucles, la del búfer).
const LENGTHS: Dictionary = {
	&"laser": 0.2, &"barrier_deploy": 0.35, &"barrier_hit": 0.3,
	&"missile_launch": 0.7, &"shockwave_charge": 0.5, &"shockwave_blast": 0.9,
	&"shockwave_cancel": 0.3,
	&"ram_dash": 0.6, &"ion_whip": 0.35, &"drainer": 0.5, &"explosion": 1.3, &"fusion_tower": 1.83,
	&"lock_warning": 0.08, &"purge_siren": 2.4, &"ascend": 1.6, &"link_portal": 0.35,
	&"pickup": 0.22,
	&"defense": 0.4, &"shield_break": 0.45, &"countdown_beep": 0.12, &"countdown_go": 0.45,
	&"quota_reached": 0.6, &"antigrav_on": 0.6, &"antigrav_off": 0.6,
}


func test_every_sound_has_expected_format_and_length() -> void:
	assert_eq(SfxSynth.IDS.size(), LENGTHS.size(), "La tabla cubre todos los sonidos")
	for id: StringName in SfxSynth.IDS:
		var sound: AudioStreamWAV = SfxSynth.stream(id)
		assert_not_null(sound, "%s existe" % id)
		assert_eq(sound.format, AudioStreamWAV.FORMAT_16_BITS, "%s es de 16 bits" % id)
		assert_false(sound.stereo, "%s es mono" % id)
		assert_eq(sound.mix_rate, SfxSynth.MIX_RATE)
		assert_almost_eq(sound.get_length(), float(LENGTHS[id]), 0.02, "Duración de %s" % id)
		var looped: bool = sound.loop_mode == AudioStreamWAV.LOOP_FORWARD
		assert_eq(looped, SfxSynth.is_loop(id), "Bucle de %s" % id)


func test_no_sound_is_silent_or_clips() -> void:
	for id: StringName in SfxSynth.IDS:
		var samples: PackedFloat32Array = SfxSynth.samples_of(SfxSynth.stream(id))
		var peak: float = SfxSynth.peak_of(samples)
		assert_gt(SfxSynth.rms_of(samples), 0.03, "%s no es silencio" % id)
		assert_gt(peak, 0.5, "%s aprovecha el rango" % id)
		assert_lt(peak, 0.9, "%s queda por debajo de 0 dBFS" % id)


func test_one_shots_start_and_end_at_zero_and_loops_join_without_click() -> void:
	for id: StringName in SfxSynth.IDS:
		var samples: PackedFloat32Array = SfxSynth.samples_of(SfxSynth.stream(id))
		var last: int = samples.size() - 1
		if not SfxSynth.is_loop(id):
			assert_lt(absf(samples[0]), 0.02, "%s empieza en cero" % id)
			assert_lt(absf(samples[last]), 0.02, "%s acaba en cero" % id)
			continue
		var largest: float = 0.0
		for index: int in range(last):
			largest = maxf(largest, absf(samples[index + 1] - samples[index]))
		assert_lte(absf(samples[0] - samples[last]), largest + 0.001,
				"El empalme de %s no salta más que el propio sonido" % id)


## Sin esta copia, el reproductor de Godot interpola contra la nada y hace un clic por vuelta.
func test_loops_carry_their_start_behind_the_end() -> void:
	for sound: AudioStreamWAV in [SfxSynth.stream(SfxSynth.LASER), EngineSynth.layer(0)]:
		var data: PackedByteArray = sound.data
		assert_eq(data.size() / 2, sound.loop_end + SfxSynth.LOOP_GUARD)
		for index: int in range(SfxSynth.LOOP_GUARD):
			assert_eq(data.decode_s16((sound.loop_end + index) * 2), data.decode_s16(index * 2))


func test_sounds_are_distinct_and_cached() -> void:
	assert_same(SfxSynth.stream(&"explosion"), SfxSynth.stream(&"explosion"), "Caché")
	assert_null(SfxSynth.stream(&"unknown_sound"))
	var seen: Dictionary = {}
	for id: StringName in SfxSynth.IDS:
		var digest: int = hash(SfxSynth.stream(id).data)
		assert_false(seen.has(digest), "%s no repite otro sonido" % id)
		seen[digest] = id


func test_far_versions_are_darker_softer_and_longer() -> void:
	for id: StringName in SfxSynth.FAR_IDS:
		var near: PackedFloat32Array = SfxSynth.samples_of(SfxSynth.stream(id))
		var far: PackedFloat32Array = SfxSynth.samples_of(SfxSynth.far_stream(id))
		assert_gt(far.size(), near.size() + SfxSynth.MIX_RATE / 2, "%s: queda sala" % id)
		assert_lt(_roughness(far), _roughness(near), "%s: menos agudos" % id)
		assert_lt(SfxSynth.peak_of(far.slice(0, 220)), SfxSynth.peak_of(near.slice(0, 220)),
				"%s: comienzo más blando" % id)
		assert_lt(SfxSynth.peak_of(far), 0.9)


## Cuánto cambia de una muestra a la siguiente para su volumen: crece con los agudos.
func _roughness(samples: PackedFloat32Array) -> float:
	var steps := PackedFloat32Array()
	for index: int in range(samples.size() - 1):
		steps.append(samples[index + 1] - samples[index])
	return SfxSynth.rms_of(steps) / SfxSynth.rms_of(samples)


func test_synth_primitives() -> void:
	var beep: PackedFloat32Array = SfxSynth.tone(0.1, 440.0, 440.0)
	assert_eq(beep.size(), 2205)
	var crossings: int = 0
	for index: int in range(beep.size() - 1):
		crossings += int(beep[index] < 0.0 and beep[index + 1] >= 0.0)
	assert_almost_eq(crossings, 44, 1, "440 Hz durante 0,1 s son 44 ciclos")
	var dark: float = SfxSynth.rms_of(SfxSynth.noise(0.2, 200.0, 200.0, 1))
	var bright: float = SfxSynth.rms_of(SfxSynth.noise(0.2, 6000.0, 6000.0, 1))
	assert_lt(dark, bright, "El filtro quita energía al bajar el corte")
	var loud: PackedFloat32Array = SfxSynth.normalize(SfxSynth.tone(0.05, 300.0, 900.0), 0.5)
	assert_almost_eq(SfxSynth.peak_of(loud), 0.5, 0.001)
