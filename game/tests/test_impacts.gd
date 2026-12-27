extends GutTest
## Golpes por material y fuerza, y los choques que el director lee del Runner.

const RUNNER := preload("res://entities/runner/runner.tscn")
const STEP := 1.0 / 60.0


func test_every_variant_is_clean_and_different() -> void:
	var seen: Dictionary = {}
	for surface: ImpactSynth.Surface in ImpactSynth.Surface.values():
		for heavy: bool in [false, true]:
			for variant: int in range(ImpactSynth.VARIANTS):
				var sound: AudioStreamWAV = ImpactSynth.sound(surface, heavy, variant)
				var samples: PackedFloat32Array = SfxSynth.samples_of(sound)
				assert_almost_eq(sound.get_length(), 0.34 if heavy else 0.18, 0.02)
				assert_between(SfxSynth.peak_of(samples), 0.5, 0.9)
				assert_lt(absf(samples[0]) + absf(samples[-1]), 0.04)
				var digest: int = hash(sound.data)
				assert_false(seen.has(digest), "Ninguna versión repite a otra")
				seen[digest] = true


func test_never_the_same_hit_twice_in_a_row() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for surface: ImpactSynth.Surface in ImpactSynth.Surface.values():
		var last: AudioStreamWAV
		for _hit: int in range(40):
			var sound: AudioStreamWAV = ImpactSynth.pick(surface, 0.8, rng)
			assert_not_same(sound, last)
			last = sound
	assert_ne(ImpactSynth.pitch(0.5, rng), ImpactSynth.pitch(0.5, rng))


func test_strength_changes_weight_level_and_pitch() -> void:
	assert_gt(ImpactSynth.gain_db(1.0), ImpactSynth.gain_db(0.1), "Más fuerte, más volumen")
	var rng := RandomNumberGenerator.new()
	var light: float = 0.0
	var hard: float = 0.0
	for _hit: int in range(50):
		light += ImpactSynth.pitch(0.0, rng)
		hard += ImpactSynth.pitch(1.0, rng)
	assert_gt(light, hard, "Más fuerte, más grave")
	assert_ne(ImpactSynth.surface_of(Enums.DamageType.MISSILE),
			ImpactSynth.surface_of(Enums.DamageType.LASER), "Chapa y energía no suenan igual")


func test_ram_strength_comes_from_the_closing_speed() -> void:
	var arena: Node3D = add_child_autofree(Node3D.new())
	var victim: Runner = _parked(arena)
	var source: Runner = _parked(arena)
	var info := DamageInfo.new()
	info.type = Enums.DamageType.RAM
	info.source = source
	info.amount = 1.0
	source.motor.impact_velocity = Vector3(0, 0, -6)
	var slow: float = AudioDirector.hit_strength(victim, info)
	source.motor.impact_velocity = Vector3(0, 0, -25)
	assert_gt(AudioDirector.hit_strength(victim, info), slow * 2.0)


func test_landing_sounds_once_and_only_from_some_height() -> void:
	var arena: Node3D = add_child_autofree(Node3D.new())
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(60, 1, 60)
	ground.add_child(shape)
	ground.position.y = -0.5
	arena.add_child(ground)
	var runner: Runner = RUNNER.instantiate()
	arena.add_child(runner)
	runner.controller = null
	var director := AudioDirector.new()
	director.player = runner
	arena.add_child(director)
	watch_signals(director)
	runner.reset_at(Vector3(0, 0.2, 0))
	await wait_physics_frames(40)
	assert_signal_emit_count(director, "ui_sound", 0, "Posarse no suena")
	runner.reset_at(Vector3(0, 6.0, 0))
	await wait_physics_frames(90)
	assert_signal_emit_count(director, "ui_sound", 1, "Caer de 6 m suena una vez")


func _parked(parent: Node3D) -> Runner:
	var runner: Runner = RUNNER.instantiate()
	parent.add_child(runner)
	runner.controller = null
	runner.set_physics_process(false)
	return runner
