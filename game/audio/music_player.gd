class_name MusicPlayer
extends AudioStreamPlayer
## PUR-073: música del jugador. Reproduce en bucle, en orden aleatorio, los OGG y MP3 que el
## jugador ponga en `user://music/`. Sin archivos calla, y entonces toca la música propia del
## juego (ThemePlayer). Ningún archivo de audio se incluye en el repositorio.

const MUSIC_DIR := "user://music"
const EXTENSIONS: Array[String] = ["ogg", "mp3"]
const MUSIC_DB := -12.0

var tracks: Array[String] = []
var _next: int = 0


func _ready() -> void:
	bus = AudioDirector.BUS_MUSIC
	volume_db = MUSIC_DB
	# La música sigue sonando con el juego en pausa.
	process_mode = Node.PROCESS_MODE_ALWAYS
	finished.connect(play_next)
	DirAccess.make_dir_recursive_absolute(MUSIC_DIR)
	start(MUSIC_DIR)


## Rutas de las pistas de `directory`, ordenadas; ignora lo que no sea OGG o MP3.
static func list_tracks(directory: String) -> Array[String]:
	var found: Array[String] = []
	var folder: DirAccess = DirAccess.open(directory)
	if folder == null:
		return found
	for file: String in folder.get_files():
		if file.get_extension().to_lower() in EXTENSIONS:
			found.append(directory.path_join(file))
	found.sort()
	return found


static func load_track(path: String) -> AudioStream:
	if path.get_extension().to_lower() == "mp3":
		return AudioStreamMP3.load_from_file(path)
	return AudioStreamOggVorbis.load_from_file(path)


## Baraja las pistas de `directory` y empieza por la primera. Devuelve cuántas encontró.
func start(directory: String) -> int:
	stop()
	stream = null
	tracks = list_tracks(directory)
	tracks.shuffle()
	_next = 0
	play_next()
	return tracks.size()


## Hay música del jugador que de verdad se pudo leer: la del juego se calla.
func has_tracks() -> bool:
	return stream != null


## Pasa a la pista siguiente; una pista ilegible se salta sin detener la lista.
func play_next() -> void:
	for _attempt: int in range(tracks.size()):
		var track: AudioStream = load_track(tracks[_next])
		_next = (_next + 1) % tracks.size()
		if track != null:
			stream = track
			play()
			return
