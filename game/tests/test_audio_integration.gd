extends GutTest
## PUR-073: el director global (autoload GameAudio) suena en las escenas jugables sin que
## ninguna lo instancie, y la música del jugador sale de `user://music/`.

const DOMAIN := preload("res://levels/domain_01/penal_altiplano_sandbox.tscn")
const SANDBOXES: Array[String] = [
	"res://levels/_test/driving_sandbox.tscn",
	"res://levels/_test/weapons_sandbox.tscn",
	"res://levels/_test/round_sandbox.tscn",
]
const TRACKS_DIR := "user://test_music_tracks"

var audio: AudioDirector


func before_each() -> void:
	audio = get_node("/root/GameAudio") as AudioDirector


func after_each() -> void:
	var folder: DirAccess = DirAccess.open(TRACKS_DIR)
	if folder != null:
		for file: String in folder.get_files():
			folder.remove(file)
		DirAccess.remove_absolute(TRACKS_DIR)


func test_global_director_is_registered() -> void:
	assert_not_null(audio, "GameAudio es un AudioDirector")
	assert_not_null(audio.music, "Y lleva la música del jugador")
	assert_eq(audio.music.bus, AudioDirector.BUS_MUSIC)
	assert_true(DirAccess.dir_exists_absolute(MusicPlayer.MUSIC_DIR), "Crea user://music/")


func test_domain_scene_sounds_without_own_audio_node() -> void:
	var sandbox: Node3D = add_child_autofree(DOMAIN.instantiate())
	await wait_physics_frames(3)
	var runner: Runner = sandbox.get_node("Runner")
	assert_eq(audio.listener_runner(), runner, "El jugador es quien oye los avisos")
	var engine: AudioStreamPlayer3D = audio.engine_voice(runner)
	assert_not_null(engine, "El motor del jugador existe")
	assert_true(engine.playing)
	assert_eq(engine.attenuation_model, AudioStreamPlayer3D.ATTENUATION_DISABLED,
			"El motor propio no se atenúa con la cámara")
	var before: int = audio.world_voice_count()
	EventBus.fusion_tower_detonated.emit(runner, null)
	assert_eq(audio.world_voice_count(), before + 1)


func test_eight_runners_keep_a_conservative_mix() -> void:
	var sandbox: Node3D = add_child_autofree(DOMAIN.instantiate())
	await wait_physics_frames(3)
	var bots: Array[Runner] = sandbox.add_bots(7)
	sandbox.start_round(1)
	await wait_physics_frames(40)
	assert_eq(bots.size(), 7)
	var audible: int = 0
	for bot: Runner in bots:
		var engine: AudioStreamPlayer3D = audio.engine_voice(bot)
		assert_not_null(engine, "Cada bot tiene su motor")
		assert_eq(engine.attenuation_model, AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE)
		audible += int(engine.playing)
	assert_lte(audible, AudioDirector.MAX_REMOTE_ENGINES, "Solo los bots cercanos zumban")
	assert_lte(audio.world_voice_count(), AudioDirector.MAX_WORLD_VOICES)
	assert_lte(audio.ui_voice_count(), AudioDirector.MAX_UI_VOICES)


func test_test_sandboxes_sound_too() -> void:
	for path: String in SANDBOXES:
		var scene: Node = (load(path) as PackedScene).instantiate()
		add_child(scene)
		await wait_physics_frames(3)
		var runners: Array[Node] = get_tree().get_nodes_in_group("runners")
		assert_gt(runners.size(), 0, path)
		assert_not_null(audio.engine_voice(runners[0] as Runner), "Motor en %s" % path)
		scene.queue_free()
		await wait_physics_frames(2)
		assert_null(audio.listener_runner(), "Al cerrar la escena no queda a quién oír")


func test_music_folder_lists_only_ogg_and_mp3() -> void:
	DirAccess.make_dir_recursive_absolute(TRACKS_DIR)
	for file: String in ["b.ogg", "a.MP3", "notes.txt", "cover.png"]:
		FileAccess.open(TRACKS_DIR.path_join(file), FileAccess.WRITE).close()
	var tracks: Array[String] = MusicPlayer.list_tracks(TRACKS_DIR)
	assert_eq(tracks, [TRACKS_DIR.path_join("a.MP3"), TRACKS_DIR.path_join("b.ogg")])
	assert_eq(MusicPlayer.list_tracks("user://no_such_folder").size(), 0)


func test_music_stays_silent_without_tracks() -> void:
	var music: MusicPlayer = add_child_autofree(MusicPlayer.new())
	DirAccess.make_dir_recursive_absolute(TRACKS_DIR)
	assert_eq(music.start(TRACKS_DIR), 0)
	assert_false(music.playing, "Sin archivos no suena nada")


func test_only_real_tracks_silence_the_own_theme() -> void:
	var music: MusicPlayer = add_child_autofree(MusicPlayer.new())
	DirAccess.make_dir_recursive_absolute(TRACKS_DIR)
	assert_eq(music.start(TRACKS_DIR), 0)
	assert_false(music.has_tracks(), "Carpeta vacía: toca la música del juego")
	music.stream = AudioStreamMP3.new()
	assert_true(music.has_tracks())


func test_global_director_carries_theme_ambience_and_bank() -> void:
	assert_eq(audio.theme.bus, AudioDirector.BUS_MUSIC)
	assert_not_null(audio.ambience)
	assert_not_null(audio.bank)
	var own: AudioDirector = add_child_autofree(AudioDirector.new())
	assert_null(own.theme, "Un director de escena no duplica la música")


func test_volume_zero_mutes_theme_and_ambience() -> void:
	var settings_path: String = UserSettings.path
	UserSettings.path = "user://test_volume.json"
	var before: Dictionary = {}
	for key: StringName in [UserSettingsStore.MUSIC_VOLUME, UserSettingsStore.SFX_VOLUME]:
		before[key] = UserSettings.get_value(key)
		UserSettings.set_value(key, 0)
	for bus: StringName in [audio.theme.bus, audio.ambience.voice().bus]:
		assert_true(AudioServer.is_bus_mute(AudioServer.get_bus_index(bus)), "%s a cero" % bus)
	for key: StringName in before:
		UserSettings.set_value(key, before[key])
	DirAccess.remove_absolute(UserSettings.path)
	UserSettings.path = settings_path


func test_warnings_duck_the_own_theme() -> void:
	var calm_db: float = MusicPlayer.MUSIC_DB
	audio.play_ui(SfxSynth.PURGE_SIREN, AudioDirector.BUS_WARNINGS, AudioDirector.SIREN_DB)
	for _frame: int in range(60):
		audio.tick(1.0 / 60.0)
	assert_lt(audio.theme.volume_db, calm_db + AudioDirector.MUSIC_DUCK_DB + 1.0)
	for _frame: int in range(200):
		audio.tick(1.0 / 60.0)
	assert_almost_eq(audio.theme.volume_db, calm_db, 0.5)
