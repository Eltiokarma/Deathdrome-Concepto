extends GutTest
## Motor por capas y marchas (EngineSynth). El director se prueba en test_audio.gd.

const STEP := 1.0 / 60.0


func test_layers_have_level_and_join_without_click() -> void:
	for index: int in range(EngineSynth.BASES_RPM.size()):
		var sound: AudioStreamWAV = EngineSynth.layer(index)
		assert_eq(sound.loop_mode, AudioStreamWAV.LOOP_FORWARD)
		var samples: PackedFloat32Array = SfxSynth.samples_of(sound)
		assert_eq(samples.size(), EngineSynth.CYCLES * EngineSynth.SAMPLES_PER_CYCLE,
				"Las tres duran lo mismo: van juntas")
		assert_between(SfxSynth.rms_of(samples), 0.1, 0.25)
		assert_lt(SfxSynth.peak_of(samples), 0.9)
		var largest: float = 0.0
		for place: int in range(samples.size() - 1):
			largest = maxf(largest, absf(samples[place + 1] - samples[place]))
		assert_lte(absf(samples[0] - samples[-1]), largest)


func test_most_of_the_energy_is_above_250_hz_at_any_speed() -> void:
	var layers: Array[PackedFloat32Array] = []
	for index: int in range(EngineSynth.BASES_RPM.size()):
		layers.append(SfxSynth.samples_of(EngineSynth.layer(index)))
	for rpm: float in [EngineSynth.IDLE_RPM, 3000.0, 4800.0, 6500.0, EngineSynth.LIMIT_RPM]:
		var weights: Array[float] = EngineSynth.weights(rpm)
		var mixed: PackedFloat32Array = SynthKit.silence(layers[0].size())
		for index: int in range(layers.size()):
			SynthKit.add_wrapped(mixed, layers[index], 0, weights[index])
		# El reproductor acelera la grabación: 250 Hz al oído son otros en el búfer.
		var part: float = _energy_above(mixed, 250.0 / EngineSynth.pitch(rpm, 1.0))
		assert_gt(part, 0.5, "A %d vueltas, %d %%" % [int(rpm), int(part * 100.0)])


func test_gearbox_shifts_up_and_down_without_hunting() -> void:
	var box := EngineSynth.Gearbox.new()
	var shifts: int = 0
	var gear: int = box.gear
	for frame: int in range(240):
		box.step(frame / 240.0, 1.0, false, STEP)
		shifts += absi(box.gear - gear)
		gear = box.gear
	assert_eq(shifts, EngineSynth.GEAR_TOPS.size() - 1, "Sube una vez por marcha")
	assert_between(box.rpm, EngineSynth.DOWNSHIFT_RPM, EngineSynth.UPSHIFT_RPM,
			"A velocidad máxima no va forzado")
	for frame: int in range(120):
		box.step(1.0 - frame / 120.0, 0.0, false, STEP)
	assert_eq(box.gear, 0, "Al frenar vuelve a primera")
	for speed: int in range(1, 20):
		for _frame: int in range(60):
			box.step(speed / 20.0, 1.0, false, STEP)
		gear = box.gear
		for _frame: int in range(60):
			box.step(speed / 20.0, 1.0, false, STEP)
			assert_eq(box.gear, gear, "A velocidad fija no cambia de marcha")


func test_shift_cuts_and_air_frees_the_engine() -> void:
	var box := EngineSynth.Gearbox.new()
	for _frame: int in range(30):
		box.step(0.2, 1.0, false, STEP)
	assert_eq(box.cut_s, 0.0)
	var grounded: float = box.rpm
	for _frame: int in range(30):
		box.step(0.2, 1.0, true, STEP)
	assert_gt(box.rpm, grounded, "En el aire y con gas se suelta")
	box.step(0.3, 1.0, false, STEP)
	assert_gt(box.cut_s, 0.0, "Cambiar corta el gas un instante")
	assert_gt(EngineSynth.pitch(5000.0, 0.8), EngineSynth.pitch(5000.0, 1.4),
			"Los Runners pesados suenan más graves")


## Parte de la energía sobre `cutoff_hz`: se quita lo que deja pasar un paso bajo de 4 polos.
func _energy_above(samples: PackedFloat32Array, cutoff_hz: float) -> float:
	var low: PackedFloat32Array = samples.duplicate()
	var omega: float = TAU * cutoff_hz / SfxSynth.MIX_RATE
	for quality: float in [0.5412, 1.3066]:
		var alpha: float = sin(omega) / (2.0 * quality)
		var scale: float = 1.0 / (1.0 + alpha)
		var gain: float = (1.0 - cos(omega)) * 0.5 * scale
		var feed: float = 2.0 * cos(omega) * scale
		var damp: float = (1.0 - alpha) * scale
		var x1: float = 0.0
		var x2: float = 0.0
		var y1: float = 0.0
		var y2: float = 0.0
		for index: int in range(low.size()):
			var x: float = low[index]
			var y: float = gain * (x + 2.0 * x1 + x2) + feed * y1 - damp * y2
			x2 = x1
			x1 = x
			y2 = y1
			y1 = y
			low[index] = y
	return 1.0 - pow(SfxSynth.rms_of(low) / SfxSynth.rms_of(samples), 2.0)


## La versión de navegador no tiene hilos: el banco escribe un sonido por fotograma.
func test_the_bank_works_without_threads() -> void:
	var bank := SoundBank.new()
	bank._pending = [["a", func() -> void: pass], ["b", func() -> void: pass]]
	bank.tick()
	assert_eq(bank.report.keys(), ["a"])
	bank.tick()
	bank.tick()
	assert_eq(bank.report.keys(), ["a", "b"])
