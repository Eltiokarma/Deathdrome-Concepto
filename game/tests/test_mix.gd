extends GutTest
## Quién se calla y quién hace sitio cuando suenan muchas cosas a la vez (AudioDirector).

const STEP := 1.0 / 60.0

var director: AudioDirector


func before_each() -> void:
	director = add_child_autofree(AudioDirector.new())
	# Las pruebas avanzan el director a mano para no depender del reloj del motor.
	director.set_process(false)


## La sirena dura 2,4 s y comparte sitio con golpes, avisos y botones: ninguno puede cortarla.
func test_nothing_cuts_the_purge_siren() -> void:
	EventBus.purge_started.emit()
	var siren := director.get_child(director.get_child_count() - 1) as AudioStreamPlayer
	assert_eq(siren.stream, SfxSynth.stream(&"purge_siren"))
	for index: int in range(12):
		director.play_impact(ImpactSynth.Surface.METAL, 1.0, Vector3.ZERO, true)
		director.play_ui(&"lock_warning", AudioDirector.BUS_WARNINGS, AudioDirector.WARNING_DB)
		director.play_ui(&"pickup")
		assert_false(siren.is_queued_for_deletion(), "Sigue tras %d golpes" % (index + 1))
	assert_eq(director.ui_voice_count(), AudioDirector.MAX_UI_VOICES, "Y el tope se respeta")
	for _frame: int in range(int(siren.stream.get_length() / STEP)):
		director.tick(STEP)
	assert_false(siren.is_queued_for_deletion(), "Llega a su final")


func test_a_full_house_silences_the_least_important() -> void:
	var button: AudioStreamPlayer
	for index: int in range(AudioDirector.MAX_UI_VOICES):
		var voice: AudioStreamPlayer = director.play_ui(&"lock_warning",
				AudioDirector.BUS_WARNINGS) if index != 3 else director.play_ui(&"pickup")
		if index == 3:
			button = voice
	assert_not_null(director.play_impact(ImpactSynth.Surface.METAL, 1.0, Vector3.ZERO, true))
	assert_true(button.is_queued_for_deletion(), "El botón cede ante el golpe, aunque es más nuevo")
	assert_null(director.play_ui(&"pickup"), "Y un botón no entra si todo lo demás importa más")


## Con una explosión a `distance_m` del oído: lo que baja el fondo en cada cuadro, en dB.
func _duck_after_blast(distance_m: float, frames: int) -> PackedFloat32Array:
	var audio := get_node("/root/GameAudio") as AudioDirector
	audio.set_process(false)
	for _frame: int in range(300):
		audio.tick(STEP)
	audio._play_blast(SfxSynth.EXPLOSION, audio._ear() + Vector3(distance_m, 0, 0), 0.0)
	var curve := PackedFloat32Array()
	for _frame: int in range(frames):
		audio.tick(STEP)
		assert_almost_eq(audio.theme.volume_db - MusicPlayer.MUSIC_DB, audio.ambience.duck_db,
				0.001, "Música y ambiente bajan lo mismo")
		curve.append(audio.ambience.duck_db)
	audio.set_process(true)
	return curve


func test_a_near_blast_makes_room_and_the_bed_comes_back_smoothly() -> void:
	var curve: PackedFloat32Array = _duck_after_blast(20.0, 120)
	assert_almost_eq(curve[int(0.15 / STEP)], -6.0, 0.5, "Baja 6 dB en 0,15 s")
	var back: int = -1
	for frame: int in range(int(0.4 / STEP), curve.size()):
		assert_lt(curve[frame] - curve[frame - 1], 1.0, "Sin escalón al volver")
		if back < 0 and curve[frame] > -0.5:
			back = frame
	assert_between(back * STEP, 0.6, 1.5, "Vuelve entre 0,6 y 1,5 s")


func test_a_far_blast_leaves_the_bed_alone() -> void:
	for db: float in _duck_after_blast(40.0, 30):
		assert_almost_eq(db, 0.0, 0.01)


func test_warning_and_blast_do_not_add_up() -> void:
	var audio := get_node("/root/GameAudio") as AudioDirector
	audio.play_ui(SfxSynth.PURGE_SIREN, AudioDirector.BUS_WARNINGS, AudioDirector.SIREN_DB)
	for frame: int in range(90):
		if frame % 20 == 0:
			audio._play_blast(SfxSynth.EXPLOSION, audio._ear(), 0.0)
		audio.tick(STEP)
	assert_almost_eq(audio.theme.volume_db,
			MusicPlayer.MUSIC_DB + AudioDirector.MUSIC_DUCK_DB, 0.3, "Manda el que más baja")
