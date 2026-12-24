class_name MatchHud
extends CanvasLayer
## HUD de partida: marcador arriba a la derecha, registro de bajas debajo y mensajes
## centrales. Solo ESCUCHA a EventBus; nunca modifica el estado del juego. En las partidas
## del menú suma el HUD del jugador (`PlayerHud`) y retira la interfaz del banco de pruebas.

const MARGIN_PX := 16.0
## Bajo el título y la ayuda del banco de pruebas, que llegan hasta el borde derecho.
const TOP_PX := 100.0
const GAP_PX := 8.0

## Runner del jugador (fila resaltada y mensajes propios). Solo se lee.
var player: Runner:
	set(value):
		player = value
		board.player = value
		messages.player = value
		letters.player = value
var board := MatchBoard.new()
var feed := KillFeed.new()
var messages := CenterMessages.new()
var subtitles := SoundSubtitles.new()
var letters := RunnerLetters.new()
## HUD del jugador; null en el banco de pruebas, que conserva su etiqueta de depuración.
var player_hud: PlayerHud
var _board_top: float = TOP_PX


func _ready() -> void:
	board.name = "MatchBoard"
	feed.name = "KillFeed"
	messages.name = "CenterMessages"
	subtitles.name = "SoundSubtitles"
	letters.name = "RunnerLetters"
	add_child(letters)
	add_child(messages)
	add_child(board)
	add_child(feed)
	add_child(subtitles)
	_pin_board(TOP_PX)
	UserSettings.changed.connect(func(key: StringName) -> void:
		if key == UserSettingsStore.HUD_SCALE:
			_pin_board(_board_top))


## Partida del menú: crea el HUD del jugador y oculta `bench_ui` (título, ayudas de teclas y
## etiqueta de depuración del banco). Sin el título, el marcador sube al margen superior.
func start_player_hud(
	clock: RoundManager, progress: RoundProgress, score: RoundScore,
	respawner: RoundRespawner, bench_ui: Array[CanvasItem] = [],
) -> PlayerHud:
	if player_hud == null:
		player_hud = PlayerHud.new()
		player_hud.name = "PlayerHud"
		add_child(player_hud)
		move_child(player_hud, 0)
	player_hud.setup(player, clock, progress, score, respawner)
	for item: CanvasItem in bench_ui:
		item.hide()
	_pin_board(MARGIN_PX)
	return player_hud


func _pin_board(top: float) -> void:
	_board_top = top
	_pin_top_right(board, top, MatchBoard.WIDTH_PX)
	_pin_top_right(feed, top + MatchBoard.full_height() + GAP_PX, KillFeed.WIDTH_PX)


func _pin_top_right(control: Control, top: float, width: float) -> void:
	control.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	control.offset_left = -MARGIN_PX - width
	control.offset_right = -MARGIN_PX
	control.offset_top = top
	control.offset_bottom = top + control.custom_minimum_size.y
	HudDraw.scale_from_anchor(control)
