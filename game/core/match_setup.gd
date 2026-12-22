class_name MatchSetup
extends RefCounted
## Encargo de partida que el menú deja para la escena del Dominio (sin autoload).
## La escena lo consume al cargar; sin encargo pendiente se comporta como un banco de pruebas.

## Ocho Runners por ronda (GDD §4): el jugador y siete bots.
const DEFAULT_BOTS: int = 7

static var pending: bool = false
static var runner_id: StringName = &""
static var bot_count: int = DEFAULT_BOTS


static func request(id: StringName, bots: int = DEFAULT_BOTS) -> void:
	runner_id = id
	bot_count = bots
	pending = true


## Devuelve si había un encargo y lo da por atendido; `runner_id` y `bot_count` se conservan
## para que la selección recuerde el último Runner.
static func consume() -> bool:
	var was_pending: bool = pending
	pending = false
	return was_pending


static func clear() -> void:
	pending = false
	runner_id = &""
	bot_count = DEFAULT_BOTS
