class_name MatchFlow
extends Node
## Flujo de una partida con jugador (PUR-064): reiniciar ronda, pasar a la siguiente y cerrar
## el Dominio. Es quien recibe las órdenes de los menús; la UI no toca la ronda por su cuenta.
## Hasta `begin_match()` no publica resúmenes: los bancos de prueba y `--bots-sim` siguen igual.
## No arranca rondas él mismo: pide `round_requested` al nivel, que es quien las prepara.

signal round_requested(round_index: int)
signal round_summary_ready(summary: Dictionary)
signal domain_summary_ready(summary: Dictionary)

enum Outcome { ESCAPED, ELIMINATED, PURGED }
enum Next { NEXT_ROUND, DOMAIN_SUMMARY, RETRY, GAME_OVER }

const MENU_SCENE := "res://ui/menus/main_menu.tscn"
## Rondas por Dominio: las que admite RoundManager.
const ROUNDS_PER_DOMAIN: int = RoundManager.ROUNDS_PER_DOMAIN
## Motivo con que el nivel corta una ronda para empezar otra: no es un final de ronda.
const RESTART_REASON := "sandbox_restart"
## Cierre pedido por el jugador con la ronda ya perdida.
const LOST_REASON := "player_lost"

@export var manager_path: NodePath
@export var progress_path: NodePath
@export var score_path: NodePath
@export var resolution_path: NodePath
var active: bool = false
var player: Runner
## Último resumen de ronda publicado; vacío mientras se juega.
var last_round: Dictionary = {}
var _baseline: Dictionary = {}
var _breakdown: Dictionary = {}
var _escape_time_left: float = -1.0
## Rondas superadas: índice de ronda → {id de Runner → puntos de esa ronda}.
var _cleared: Dictionary = {}
@onready var manager: RoundManager = get_node(manager_path)
@onready var progress: RoundProgress = get_node(progress_path)
@onready var score: RoundScore = get_node(score_path)
@onready var resolution: RoundResolution = get_node(resolution_path)


func _ready() -> void:
	# Las órdenes de la pausa llegan con el árbol detenido.
	process_mode = Node.PROCESS_MODE_ALWAYS
	EventBus.round_intro_started.connect(_on_intro)
	EventBus.score_changed.connect(_on_score)
	EventBus.runner_escaped.connect(_on_escaped)
	EventBus.round_ended.connect(_on_round_ended)


## Partida con jugador humano: desde aquí cada final de ronda publica su resumen.
func begin_match(human: Runner) -> void:
	player = human
	active = true
	last_round = {}
	_cleared.clear()
	GameState.begin_domain()


func can_restart() -> bool:
	return manager.state != RoundManager.State.LOADING


## La ronda ya está perdida para el jugador aunque los bots sigan: sin vidas o muerto en la
## Purga. Desde ahí, reiniciar o salir no puede ahorrarse el crédito.
func is_lost() -> bool:
	if not active or not is_instance_valid(player) or resolution.has_escaped(player):
		return false
	return player.health.destroyed and (manager.state == RoundManager.State.PURGE
			or (manager.state == RoundManager.State.PLAYING and progress.is_eliminated(player)))


## Orden «Reiniciar ronda»: quita la pausa y repite la ronda en curso desde su intro. Una
## ronda ya perdida no se reinicia gratis: se cierra y sale su fin de ronda.
func restart_round() -> bool:
	if not can_restart():
		return false
	get_tree().paused = false
	if is_lost():
		return manager.finish({"reason": LOST_REASON})
	last_round = {}
	round_requested.emit(manager.round_index)
	return true


## Orden del botón principal del fin de ronda: ronda siguiente, resumen del Dominio tras la
## última, repetir la ronda fallida (GDD §3.2: fallar una ronda la reinicia) o, sin créditos,
## volver al inicio del Dominio.
func advance() -> bool:
	if last_round.is_empty():
		return false
	var next: Next = last_round.next
	var index: int = last_round.round_index
	if next == Next.DOMAIN_SUMMARY:
		domain_summary_ready.emit(domain_summary())
		return true
	last_round = {}
	if next == Next.GAME_OVER:
		_cleared.clear()
		GameState.refill()
		index = 1
	round_requested.emit(index + 1 if next == Next.NEXT_ROUND else index)
	return true


## Orden «Salir al menú principal».
func quit_to_menu() -> void:
	get_tree().paused = false
	if is_lost():
		manager.finish({"reason": LOST_REASON})
	active = false
	get_tree().change_scene_to_file(MENU_SCENE)


## Tabla del Dominio: puntos de cada ronda superada y total, de mayor a menor total.
func domain_summary() -> Dictionary:
	var rows: Array[Dictionary] = []
	for runner: Runner in progress.participants():
		var id: int = runner.get_instance_id()
		var per_round: Array[int] = []
		var total: int = 0
		for index: int in range(1, ROUNDS_PER_DOMAIN + 1):
			var points: int = _cleared.get(index, {}).get(id, 0)
			per_round.append(points)
			total += points
		var row: Dictionary = _identity(runner)
		row["rounds"] = per_round
		row["total"] = total
		rows.append(row)
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.total > b.total if a.total != b.total else a.order < b.order)
	var player_total: int = 0
	var place: int = 0
	for index: int in range(rows.size()):
		if rows[index].is_player:
			player_total = rows[index].total
			place = index + 1
	return {"domain_id": manager.domain_id, "rounds_cleared": _cleared.size(),
			"player_total": player_total, "player_place": place, "rows": rows,
			"password": _next_domain_password()}


## Clave del Dominio siguiente (05 §4), con los créditos que quedan; "" tras el último.
func _next_domain_password() -> String:
	if manager.domain_id >= RoundManager.DOMAINS:
		return ""
	return DomainPassword.encode(manager.domain_id + 1, GameState.credits)


## Puntos del jugador en las rondas superadas de este Dominio.
func _player_total() -> int:
	var total: int = 0
	for points_by_id: Dictionary in _cleared.values():
		total += points_by_id.get(player.get_instance_id(), 0)
	return total


func _identity(runner: Runner) -> Dictionary:
	var named: bool = runner.stats != null
	return {
		"order": progress.participants().find(runner),
		"name": runner.stats.display_name if named else str(runner.runner_id),
		"color": runner.stats.color if named else Color.WHITE,
		"is_player": runner == player,
	}


func _outcome(runner: Runner) -> Outcome:
	if resolution.has_escaped(runner):
		return Outcome.ESCAPED
	return Outcome.ELIMINATED if progress.is_eliminated(runner) else Outcome.PURGED


func _on_intro(_domain: int, _round: int, _quota: int) -> void:
	last_round = {}
	_baseline.clear()
	_breakdown.clear()
	_escape_time_left = -1.0
	for runner: Runner in progress.participants():
		_baseline[runner.get_instance_id()] = score.points_for(runner)


func _on_score(runner: Runner, delta: int, reason: StringName) -> void:
	if active and runner == player:
		_breakdown[reason] = int(_breakdown.get(reason, 0)) + delta


func _on_escaped(runner: Runner, time_left: float) -> void:
	if active and runner == player:
		_escape_time_left = time_left


func _on_round_ended(result: Dictionary) -> void:
	if not active or not is_instance_valid(player) or result.get("reason") == RESTART_REASON:
		return
	var rows: Array[Dictionary] = []
	var points_by_id: Dictionary = {}
	for runner: Runner in progress.participants():
		var id: int = runner.get_instance_id()
		var row: Dictionary = _identity(runner)
		row["kills"] = progress.kills_for(runner)
		row["outcome"] = _outcome(runner)
		row["points"] = score.points_for(runner) - int(_baseline.get(id, 0))
		points_by_id[id] = row.points
		rows.append(row)
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.points != b.points:
			return a.points > b.points
		return a.kills > b.kills if a.kills != b.kills else a.order < b.order)
	var outcome: Outcome = _outcome(player)
	var index: int = manager.round_index
	var next: Next = Next.RETRY
	if outcome == Outcome.ESCAPED:
		_cleared[index] = points_by_id
		next = Next.NEXT_ROUND
		if index >= ROUNDS_PER_DOMAIN:
			next = Next.DOMAIN_SUMMARY
			GameState.complete_domain(manager.domain_id, _player_total())
	elif GameState.spend_failed_round() <= 0:
		next = Next.GAME_OVER
	last_round = {
		"domain_id": manager.domain_id, "round_index": index, "quota": manager.quota,
		"outcome": outcome, "next": next, "kills": progress.kills_for(player),
		"points": points_by_id.get(player.get_instance_id(), 0),
		"breakdown": _breakdown.duplicate(), "time_left": _escape_time_left, "rows": rows,
		"credits": GameState.credits,
	}
	round_summary_ready.emit(last_round)
