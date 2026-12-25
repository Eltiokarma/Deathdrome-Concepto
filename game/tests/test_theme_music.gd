extends GutTest
## Música propia por capas (ThemeSynth, ThemePlayer).

const RUNNER := preload("res://entities/runner/runner.tscn")
const L := ThemeSynth.Layer
const M := ThemePlayer.Mood
const S := RoundManager.State

var theme: ThemePlayer
var runner: Runner


func before_all() -> void:
	for id: ThemeSynth.Layer in L.values():
		ThemeSynth.layer(id)


func before_each() -> void:
	theme = add_child_autofree(ThemePlayer.new())
	runner = add_child_autofree(RUNNER.instantiate())
	runner.controller = null
	runner.set_physics_process(false)


func test_layers_fit_together_and_are_clean() -> void:
	for id: ThemeSynth.Layer in L.values():
		var samples: PackedFloat32Array = SfxSynth.samples_of(ThemeSynth.layer(id))
		assert_eq(ThemeSynth.LOOP % samples.size(), 0, "La capa %d cabe justa en el bucle" % id)
		assert_between(SfxSynth.peak_of(samples), 0.5, 0.9)
		assert_gt(SfxSynth.rms_of(samples), 0.05)
		var largest: float = 0.0
		for index: int in range(samples.size() - 1):
			largest = maxf(largest, absf(samples[index + 1] - samples[index]))
		assert_lte(absf(samples[0] - samples[-1]), largest, "La capa %d empalma" % id)


func test_theme_is_pentatonic_and_one_thing_changes_each_turn() -> void:
	for turn: int in range(ThemeSynth.TURNS):
		var next: int = (turn + 1) % ThemeSynth.TURNS
		var changes: int = 0
		for index: int in range(2):
			changes += int(ThemeSynth.FORM[turn][index] != ThemeSynth.FORM[next][index])
		assert_eq(changes, 1, "Vuelta %d: un solo cambio" % turn)
		for note: Array in ThemeSynth.melody(turn):
			assert_has([2, 5, 7, 9, 0], note[2] % 12, "Re menor pentatónico")
			assert_lte(note[0] + note[1], float(ThemeSynth.PHRASE_BEATS))


func test_arrangement_grows_by_adding_and_drops_the_pulse() -> void:
	var table: Dictionary = ThemePlayer.ARRANGEMENT
	assert_eq(table.size(), M.size())
	assert_gt(table[M.READY].size(), table[M.CALM].size())
	assert_gt(table[M.FIGHT].size(), table[M.ROUND].size(), "Pelear suma")
	assert_gt(table[M.QUOTA].size(), table[M.ROUND].size(), "Cumplir la cuota suma")
	assert_gt(table[M.QUOTA_FIGHT].size(), table[M.FIGHT].size())
	for mood: ThemePlayer.Mood in [M.CALM, M.DOWN, M.PURGE]:
		for id: ThemeSynth.Layer in ThemePlayer.PULSE:
			assert_does_not_have(table[mood], id, "Sin ritmo")
	for id: ThemeSynth.Layer in L.values():
		var used: int = 0
		for mood: ThemePlayer.Mood in M.values():
			used += int(id in table[mood])
		assert_between(used, 1, M.size() - 1, "La capa %d entra y también se calla" % id)


func test_mood_follows_the_round() -> void:
	assert_eq(ThemePlayer.mood_for(S.INTRO, true, false, false), M.CALM)
	assert_eq(ThemePlayer.mood_for(S.COUNTDOWN, true, false, false), M.READY)
	assert_eq(ThemePlayer.mood_for(S.PLAYING, true, false, false), M.ROUND)
	assert_eq(ThemePlayer.mood_for(S.PLAYING, true, false, true), M.FIGHT)
	assert_eq(ThemePlayer.mood_for(S.PLAYING, true, true, false), M.QUOTA)
	assert_eq(ThemePlayer.mood_for(S.PLAYING, true, true, true), M.QUOTA_FIGHT)
	assert_eq(ThemePlayer.mood_for(S.PLAYING, false, true, true), M.DOWN)
	assert_eq(ThemePlayer.mood_for(S.PURGE, true, true, true), M.PURGE)
	assert_eq(ThemePlayer.mood_for(S.RESULTS, true, true, true), M.CALM)


func test_layers_come_and_go_with_the_player() -> void:
	theme.note_round_state(S.PLAYING)
	_advance(1.0)
	assert_true(theme.playing)
	assert_eq(theme.bus, AudioDirector.BUS_MUSIC)
	assert_eq(theme.layer_gain(L.BOMBO), 1.0)
	assert_eq(theme.layer_gain(L.BASS), 0.0)
	theme.note_fight()
	_advance(1.0)
	assert_eq(theme.layer_gain(L.BASS), 1.0, "La pelea suma el bajo")
	_advance(ThemePlayer.FIGHT_HOLD_S)
	assert_eq(theme.layer_gain(L.BASS), 0.0, "Y se va cuando acaba")
	runner.health.destroyed = true
	_advance(0.4)
	assert_eq(theme.layer_gain(L.BOMBO), 0.0, "Destruido, sin pulso")
	_advance(0.6)
	assert_eq(theme.layer_gain(L.FAR), 1.0, "Y el tema, lejos")
	theme.note_round_state(S.PLAYING)
	theme.has_quota = true
	theme.tick(0.1, null, false)
	assert_eq(theme.mood, M.CALM, "En el menú se olvida la partida")
	assert_false(theme.has_quota)


func test_player_files_take_over() -> void:
	_advance(0.5)
	assert_true(theme.playing)
	theme.tick(0.1, runner, true)
	assert_false(theme.playing, "Con música del jugador, la propia calla")


func test_loudest_arrangement_does_not_clip() -> void:
	var mixed: PackedFloat32Array = SynthKit.silence(ThemeSynth.PHRASE)
	for id: ThemeSynth.Layer in ThemePlayer.ARRANGEMENT[M.QUOTA_FIGHT]:
		var samples: PackedFloat32Array = SfxSynth.samples_of(ThemeSynth.layer(id))
		SynthKit.add_wrapped(mixed, samples.slice(0, ThemeSynth.PHRASE), 0,
				ThemeSynth.GAINS[id])
	assert_lt(SfxSynth.peak_of(mixed), 1.0)


func _advance(seconds: float) -> void:
	for _step: int in range(roundi(seconds / 0.05)):
		theme.tick(0.05, runner, false)
