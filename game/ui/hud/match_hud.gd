class_name MatchHud
extends CanvasLayer
## HUD de partida: marcador arriba a la derecha, registro de bajas debajo y mensajes
## centrales. Solo ESCUCHA a EventBus; nunca modifica el estado del juego.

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
var board := MatchBoard.new()
var feed := KillFeed.new()
var messages := CenterMessages.new()


func _ready() -> void:
	board.name = "MatchBoard"
	feed.name = "KillFeed"
	messages.name = "CenterMessages"
	add_child(messages)
	add_child(board)
	add_child(feed)
	_pin_top_right(board, TOP_PX, MatchBoard.WIDTH_PX)
	_pin_top_right(feed, TOP_PX + MatchBoard.full_height() + GAP_PX, KillFeed.WIDTH_PX)


func _pin_top_right(control: Control, top: float, width: float) -> void:
	control.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	control.offset_left = -MARGIN_PX - width
	control.offset_right = -MARGIN_PX
	control.offset_top = top
	control.offset_bottom = top + control.custom_minimum_size.y
