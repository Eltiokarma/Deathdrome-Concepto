extends GutTest
## Rodadura y derrape (ContactSynth y ContactVoice).

const RUNNER := preload("res://entities/runner/runner.tscn")
const STEP := 1.0 / 60.0

var player: Runner
var director: AudioDirector


func before_each() -> void:
	player = RUNNER.instantiate()
	add_child_autofree(player)
	player.controller = null
	player.set_physics_process(false)
	player.get_node("RunnerCamera").set_physics_process(false)
	player.reset_at(Vector3.ZERO)
	director = AudioDirector.new()
	director.player = player
	add_child_autofree(director)
	director.set_process(false)


func test_loops_have_level_and_join_without_click() -> void:
	var loops: Array[AudioStreamWAV] = []
	for id: ContactSynth.Roll in ContactSynth.Roll.values():
		loops.append(ContactSynth.roll(id))
	for ground: ContactSynth.Ground in ContactSynth.Ground.values():
		loops.append(ContactSynth.skid(ground))
	for sound: AudioStreamWAV in loops:
		assert_eq(sound.loop_mode, AudioStreamWAV.LOOP_FORWARD)
		var samples: PackedFloat32Array = SfxSynth.samples_of(sound)
		assert_between(SfxSynth.rms_of(samples), 0.1, 0.25)
		assert_lt(SfxSynth.peak_of(samples), 0.9)
		var largest: float = 0.0
		for place: int in range(samples.size() - 1):
			largest = maxf(largest, absf(samples[place + 1] - samples[place]))
		assert_lte(absf(samples[0] - samples[-1]), largest)


func test_crossing_from_stone_to_earth_keeps_the_level() -> void:
	for earth: float in [0.0, 0.25, 0.5, 0.75, 1.0]:
		var power: float = 0.0
		for weight: float in ContactSynth.roll_weights(earth, 0.0):
			power += weight * weight
		assert_almost_eq(power, 1.0, 0.01, "Sin hueco a mitad del cruce")
	assert_eq(ContactSynth.roll_weights(1.0, 0.0)[ContactSynth.Roll.GRIT], 0.0,
			"La grava entra con la velocidad")


func test_rolling_stays_under_the_engine_and_stops_in_the_air() -> void:
	player.velocity = Vector3(0, 0, -player.stats.max_speed_mps)
	var contact: ContactVoice = _roll_for(0.5, true)
	var under_db: float = linear_to_db(contact.roll_gain / AudioDirector.ENGINE_LOCAL_TOP_GAIN)
	assert_between(under_db, -13.0, -10.0)
	assert_almost_eq(contact.skid_gain, 0.0, 0.001, "Derecho no derrapa")
	contact = _roll_for(0.2, false)
	assert_lt(contact.roll_gain, 0.002, "En el aire la llanta no rueda")


func test_skid_covers_the_rolling_before_the_grip_is_gone() -> void:
	player.velocity = Vector3(ImpactFeedback.DRIFT_FROM_MPS, 0, -player.stats.max_speed_mps)
	var contact: ContactVoice = _roll_for(0.08, true)
	assert_gt(contact.skid_gain, contact.roll_gain * 1.41, "Cuando vibra el mando, ya manda")
	player.velocity = Vector3(0, 0, -player.stats.max_speed_mps)
	var full: float = contact.skid_gain
	contact = _roll_for(0.08, true)
	assert_gt(contact.skid_gain, full * 0.25, "Se suelta con cola, no de golpe")
	contact = _roll_for(0.6, true)
	assert_lt(contact.skid_gain, 0.002)


func test_the_sound_follows_what_the_wheel_treads() -> void:
	var layout: PenalAltiplanoGreybox = autofree(PenalAltiplanoGreybox.new())
	layout.room_half = PenalAltiplanoGreybox.ROOM_HALF * layout.layout_scale
	for case: Array in [[8, -30.0, 60.0, true], [8, -60.0, 60.0, false], [5, 0.0, 60.0, true],
			[5, 0.0, 10.0, false], [2, 0.0, 60.0, false]]:
		var flat: Vector2 = layout.room_point(case[1], case[2], case[0])
		assert_eq(layout.on_earth(Vector3(flat.x, 0, flat.y)), case[3], "Zona %d" % case[0])
	var bed: Vector2 = layout.room_point(-30.0, 60.0, 8)
	assert_false(layout.on_earth(Vector3(bed.x, 2.0, bed.y)), "Encima de un andén es piedra")
	director.tick(STEP)
	var contact: ContactVoice = director.contact_voice(player)
	contact.on_earth = true
	contact.step(player, true, true, 0.1)
	assert_between(contact.earth, 0.1, 0.9, "Cruza de a poco")


## Avanza la voz a mano: aquí no hay suelo que tocar.
func _roll_for(seconds: float, grounded: bool) -> ContactVoice:
	director.tick(STEP)
	var contact: ContactVoice = director.contact_voice(player)
	for _frame: int in range(roundi(seconds / STEP)):
		contact.step(player, grounded, true, STEP)
	return contact
