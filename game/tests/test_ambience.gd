extends GutTest
## Ambiente por área (AmbienceSynth, AmbiencePlayer).

const RUNNER := preload("res://entities/runner/runner.tscn")

var ambience: AmbiencePlayer
var runner: Runner


func before_all() -> void:
	for id: int in range(9):
		AmbienceSynth.area(id)


func before_each() -> void:
	ambience = add_child_autofree(AmbiencePlayer.new())
	runner = add_child_autofree(RUNNER.instantiate())
	runner.controller = null
	runner.set_physics_process(false)


func test_areas_0_to_8_have_their_own_clean_loop() -> void:
	var seen: Dictionary = {}
	for id: int in range(9):
		var sound: AudioStreamWAV = AmbienceSynth.area(id)
		assert_not_null(sound, "Área %d" % id)
		assert_eq(sound.loop_mode, AudioStreamWAV.LOOP_FORWARD)
		assert_almost_eq(sound.get_length(), AmbienceSynth.SECONDS, 0.01)
		var samples: PackedFloat32Array = SfxSynth.samples_of(sound)
		assert_between(SfxSynth.rms_of(samples), 0.05, 0.12, "Todas al mismo nivel: %d" % id)
		assert_lt(SfxSynth.peak_of(samples), 0.75)
		var largest: float = 0.0
		for index: int in range(samples.size() - 1):
			largest = maxf(largest, absf(samples[index + 1] - samples[index]))
		assert_lte(absf(samples[0] - samples[-1]), largest, "El área %d empalma" % id)
		seen[hash(sound.data)] = true
	assert_eq(seen.size(), 9, "Ninguna repite a otra")
	assert_null(AmbienceSynth.area(9))
	assert_null(AmbienceSynth.area(-1))


func test_ambience_follows_the_listener_and_crossfades() -> void:
	var other: Runner = add_child_autofree(RUNNER.instantiate())
	other.controller = null
	other.set_physics_process(false)
	EventBus.area_changed.emit(runner, 2)
	EventBus.area_changed.emit(other, 4)
	_advance(1.5)
	assert_eq(ambience.area_id, 2, "El área de los demás no cuenta")
	assert_same(ambience.voice().stream, AmbienceSynth.area(2))
	assert_true(ambience.voice().playing)
	assert_eq(ambience.voice().bus, AudioDirector.BUS_SFX)
	var old: AudioStreamPlayer = ambience.voice()
	EventBus.area_changed.emit(runner, 7)
	_advance(0.4)
	assert_same(ambience.voice().stream, AmbienceSynth.area(7))
	assert_true(old.playing, "El anterior se va fundiendo")
	_advance(1.5)
	assert_false(old.playing, "Y al final calla")


func test_no_listener_or_unknown_area_is_silence() -> void:
	EventBus.area_changed.emit(runner, 1)
	_advance(1.5)
	assert_true(ambience.voice().playing)
	EventBus.area_changed.emit(runner, 99)
	_advance(1.5)
	assert_false(ambience.voice().playing, "Un área sin ambiente calla")
	EventBus.area_changed.emit(runner, 1)
	_advance(1.5)
	for _step: int in range(30):
		ambience.tick(0.05, null)
	assert_false(ambience.voice().playing, "En el menú no sopla nada")


func _advance(seconds: float) -> void:
	for _step: int in range(roundi(seconds / 0.05)):
		ambience.tick(0.05, runner)
