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
