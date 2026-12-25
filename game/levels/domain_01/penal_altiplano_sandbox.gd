extends Node3D
## Banco del greybox hub + sala 1. Piloto automático y vista aérea son herramientas de revisión.
## Argumentos: --overview-preview (vista aérea sin techos), --route-a/b/2/3/4 (piloto),
## --round=N (ronda N con compuertas, reloj, Purga, portal y cuota), --quota-preview (caza de
## dos blancos y ascenso por el portal), --purge-preview (huida de la Purga hasta el portal),
## --death-preview (un blanco artillado derriba al jugador y remata a su piloto; reaparición),
## --strafe-preview (ronda 2: tres blancos derribados disparando en marcha en la sala 3),
## --bots=N (ronda 1 con N bots rivales; F8 añade siete en una ronda interactiva),
## --bots-debug (capa F4 visible: estado, ruta y cono de cada bot), --bots-log (CSV en user://logs).
## --bots-preview (siete bots sin techos, jugador aparcado y cámara que sigue a un bot).
## --antigrav-preview (supersalto al mirador de la sala 2 desde su sección antigravedad).
## --link-preview=S,D[,R] (ronda R, 1 si no se da: el piloto va recto al portal de enlace de
## la sala S hacia D; `1,2` cruza, `4,1` sale apagado en la ronda 1 y `4,1,3` cruza).

## Ruta A (alta) y B (suelo) de la ficha, como puntos de paso en X/Z del mundo.
const ROUTES := {
	"a": [
		Vector2(2, -24), Vector2(-2, -34), Vector2(-14, -43), Vector2(-14, -50),
		Vector2(-14, -60), Vector2(-7, -65), Vector2(13, -66.5), Vector2(14, -56),
		Vector2(14, -45), Vector2(3, -38), Vector2(0, -26), Vector2(0, -12), Vector2(0, -2),
	],
	"b": [
		Vector2(-2, -24), Vector2(2, -34), Vector2(14, -43), Vector2(13, -50), Vector2(5, -53),
		Vector2(-6, -54), Vector2(-9, -46), Vector2(-14, -43), Vector2(-3, -36),
		Vector2(0, -26), Vector2(0, -12), Vector2(0, -2),
	],
}
## Variante grande: tramo dentro de la sala en coordenadas locales (u, d); la entrada y la
## vuelta por conexión y hub reutilizan los puntos de la ruta normal.
const LARGE_ROUTES := {
	"a": [
		Vector2(-20, 5), Vector2(-102, 10), Vector2(-102, 30), Vector2(-102, 120),
		Vector2(-100, 208), Vector2(-40, 210), Vector2(-40, 190), Vector2(0, 160),
		Vector2(0, 146), Vector2(0, 114), Vector2(0, 88), Vector2(0, 30), Vector2(14, 16),
		Vector2(3, 3),
	],
	"b": [
		Vector2(20, 5), Vector2(14, 20), Vector2(14, 84), Vector2(35, 92), Vector2(40, 114),
		Vector2(40, 138),
		Vector2(56, 146), Vector2(56, 162), Vector2(56, 178), Vector2(16, 178),
		# Rodea T3 (0, 160) por el este antes de cruzar el paso central (u = -8..8).
		Vector2(8, 160), Vector2(0, 146), Vector2(-36, 140), Vector2(-36, 90),
		Vector2(-14, 80), Vector2(-14, 12), Vector2(-3, 3),
	],
	# Taller: sube al anillo, recorre su lado oeste, cae al centro y vuelve por el este.
	"2": [
		Vector2(-20, 5), Vector2(-26, 20), Vector2(-33, 34), Vector2(-33, 48), Vector2(-45, 55),
		Vector2(-54, 66), Vector2(-54, 95), Vector2(-40, 104), Vector2(0, 110), Vector2(0, 150),
		Vector2(0, 172),
		Vector2(20, 186), Vector2(45, 186), Vector2(70, 180), Vector2(75, 150), Vector2(75, 70),
		Vector2(70, 36), Vector2(20, 36), Vector2(14, 16), Vector2(12, 5), Vector2(2, 2),
	],
	# Galería: plataforma oeste, galería central y canal este.
	"3": [
		Vector2(-20, 5), Vector2(-50, 30), Vector2(-70, 40), Vector2(-70, 70), Vector2(-70, 136),
		Vector2(-45, 136), Vector2(-25, 136), Vector2(-25, 150), Vector2(8, 148),
		Vector2(8, 172), Vector2(56, 172), Vector2(94, 168), Vector2(104, 150),
		Vector2(104, 62), Vector2(90, 40), Vector2(30, 30), Vector2(14, 16), Vector2(12, 5),
		Vector2(2, 2),
	],
	# Sala 1: plataforma central, puente oeste a +3, pasarela oeste y bajada por la esquina.
	"1p": [
		Vector2(-20, 5), Vector2(0, 24), Vector2(0, 80), Vector2(0, 90), Vector2(-12, 98),
		Vector2(-14, 124), Vector2(-60, 124), Vector2(-102, 124),
		Vector2(-102, 30), Vector2(-102, 8), Vector2(-30, 6), Vector2(-12, 5), Vector2(-2, 2),
	],
	# Sala 2: rampa de salto al anillo, puente sobre el hueco y salida por el hueco sur.
	"2s": [
		Vector2(20, 5), Vector2(90, 20), Vector2(104, 40), Vector2(104, 80), Vector2(88, 80),
		Vector2(54, 80),
		Vector2(54, 110), Vector2(-54, 110), Vector2(-54, 140), Vector2(-40, 140),
		Vector2(-40, 100), Vector2(0, 70), Vector2(0, 45), Vector2(14, 30), Vector2(12, 5),
		Vector2(2, 2),
	],
	# Sala 3: túnel bajo la plataforma oeste hasta el canal y vuelta por el canal.
	"3t": [
		Vector2(-20, 5), Vector2(-15, 30), Vector2(-15, 96), Vector2(-40, 101),
		Vector2(-104, 102), Vector2(-104, 60), Vector2(-90, 40), Vector2(-30, 20),
		Vector2(-12, 5), Vector2(-2, 2),
	],
	# Sala 4: rampa de salto desde el patio sureste a la torre y bajada por su rampa sur.
	"4s": [
		Vector2(20, 5), Vector2(14, 20), Vector2(40, 24), Vector2(55, 40), Vector2(75, 70),
		# Por el centro de la rampa de salto (d 104): entrar 2 m descentrado rozaba su borde y
		# el salto quedaba corto contra la torre.
		Vector2(75, 98), Vector2(70, 104), Vector2(27.5, 104), Vector2(0, 104),
		Vector2(0, 92), Vector2(0, 85),
		Vector2(6, 80), Vector2(14, 60), Vector2(14, 20), Vector2(12, 5), Vector2(2, 2),
	],
	# Patio de vigilancia: patio sureste, torre central, patio noroeste y portón oeste.
	"4": [
		Vector2(20, 5), Vector2(14, 20), Vector2(14, 60), Vector2(14, 70), Vector2(4, 82),
		Vector2(0, 90), Vector2(0, 108), Vector2(0, 128), Vector2(0, 134), Vector2(-14, 138),
		Vector2(-35, 165), Vector2(-60, 160), Vector2(-92, 125), Vector2(-92, 95),
		Vector2(-60, 60), Vector2(-60, 40), Vector2(-30, 16), Vector2(-12, 5), Vector2(-2, 2),
	],
}
## Huida de la Purga desde el fondo de la sala 1 hasta el portal (coordenadas locales).
const ESCAPE_START := Vector2(10, 195)
const ESCAPE_ROUTE := [
	Vector2(8, 160), Vector2(4, 150), Vector2(28, 140), Vector2(28, 84), Vector2(28, 40),
	Vector2(14, 16), Vector2(12, 5), Vector2(2, 2),
]
## Caza de prueba: el piloto se detiene en HUNT_POINT y derriba los blancos con el láser.
const HUNT_POINT := Vector2(-20, 12)
const QUOTA_TARGETS := [Vector2(-45, 30), Vector2(40, 30)]
const RUNNER_SCENE := preload("res://entities/runner/runner.tscn")
const AIM_TOLERANCE_DEG := 8.0
## Muerte de prueba: el jugador queda quieto frente a un blanco que dispara el láser.
const DEATH_SPOT := Vector2(0, 30)
## Tiro en marcha (sala 3, ronda 2, cuota 3): blancos al fondo de las calles de la galería.
const STRAFE_GATE := 3
const STRAFE_TARGETS := [Vector2(10, 195), Vector2(-96, 175), Vector2(-10, 16)]
## [punto, índice del blanco que se remata quieto si sobrevive a la pasada, o -1].
const STRAFE_ROUTE := [
	[Vector2(16, 6), -1], [Vector2(10, 24), -1], [Vector2(10, 170), 0], [Vector2(60, 172), -1],
	[Vector2(-40, 175), 1], [Vector2(-30, 158), -1], [Vector2(-10, 150), -1],
	[Vector2(-10, 40), 2], [Vector2(-22, 28), -1], [Vector2(-12, 5), -1], [Vector2(-2, 2), -1],
]
## Acelerador mientras dispara en marcha: más tiempo de fuego por pasada sin detenerse.
const STRAFE_THROTTLE := 0.6
const GUNNER_SPOT := Vector2(0, 70)
## Demos de láser (cuota, muerte y tiro en marcha): desde 2026-12-17 el láser es daño bajo
## y la integridad se duplicó, así que blancos y piloto llegan tocados, con un tercio de su PI;
## los blancos de práctica no se reparan solos mientras esperan la pasada.
const DEMO_INTEGRITY_FRACTION := 1.0 / 3.0
const ARRIVE_M := 3.0
## Distancia de salida del piloto en `--link-preview`.
const LINK_PREVIEW_M := 40.0
## Distancia al centro donde termina una ruta de exploración: rampa del podio, junto al portal.
const PORTAL_FOOT_M := 7.5
const CORNER_LOOKAHEAD_M := 10.0
const CORNER_SPEED_MPS := 14.0

var route_events: Dictionary = {}
var route_finished: bool = false
var director: BotDirector
var bot_debug: BotDebugOverlay
var flow: MatchFlow
var results: MatchResultsScreen
var fast_forward: RoundFastForward
var spectator: MatchSpectator
var _route: Array = []
var _route_name: String = ""
var _waypoint: int = 0
var _time: float = 0.0
var _wall_hits: int = 0
var _was_on_wall: bool = false
var _overview_angle: float = 0.6
var _gate: int = 1
var _escaped: bool = false
var _overview_requested: bool = false
var _hunt_at: int = -1
var _hunt_points: Dictionary = {}
var _strafing: bool = false
var _prey_focus: Array = []
var _airborne_s: float = 0.0
var _hunting: bool = false
var _prey: Array[Runner] = []
var _prey_lives: Dictionary = {}
@onready var greybox: PenalAltiplanoGreybox = $Greybox
@onready var runner: Runner = $Runner
@onready var overview: Camera3D = $Overview
@onready var clock: RoundManager = $RoundManager
@onready var tracker: AreaTracker = $AreaTracker
@onready var purge: DomainPurgeField = $DomainPurgeField
@onready var status: Label = $UI/Status
@onready var progress: RoundProgress = $RoundManager/RoundProgress
@onready var score: RoundScore = $RoundManager/RoundProgress/RoundScore
@onready var portal: RoundPortal = $Portal
@onready var link_portals: DomainLinkPortals = DomainLinkPortals.build(self, greybox, clock)


func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_overview_requested = "--overview-preview" in args
	$SafeZone.radius = greybox.hub_radius
	if greybox.has_node("Art"):
		$SafeZone.floor_alpha = 0.03
	progress.register(runner)
	_setup_match_hud()
	_setup_match_flow()
	for tower: FusionTower in get_tree().get_nodes_in_group("fusion_towers"):
		if is_ancestor_of(tower):
			tower.enabled = false
	EventBus.runner_escaped.connect(_on_escaped)
	EventBus.round_state_changed.connect(_on_round_state)
	EventBus.runner_destroyed.connect(_on_preview_destroyed)
	EventBus.mercy_kill.connect(_on_preview_mercy)
	EventBus.runner_respawned.connect(_on_preview_respawn)
	EventBus.pickup_collected.connect(func(collector: Runner, id: StringName) -> void:
		if collector == runner:
			_log("recoge %s" % id))
	_reset_runner()
	_setup_radar()
	if "--overview-preview" in args:
		greybox.set_ceilings_visible(false)
		overview.make_current()
		runner.controller = null
		if "--purge-preview" in args:
			start_purge_preview()
		return
	for key: String in LARGE_ROUTES:
		if "--route-" + key in args:
			start_route(key)
	for arg: String in args:
		if arg.begins_with("--round="):
			start_round(arg.get_slice("=", 1).to_int())
	if "--purge-preview" in args:
		start_purge_preview()
	if "--quota-preview" in args:
		start_quota_preview()
	if "--death-preview" in args:
		start_death_preview()
	if "--strafe-preview" in args:
		start_strafe_preview()
	if "--antigrav-preview" in args:
		add_child(AntigravPreview.new())
	for arg: String in args:
		if arg.begins_with("--link-preview="):
			var rooms: PackedStringArray = arg.get_slice("=", 1).split(",")
			var round_index: int = rooms[2].to_int() if rooms.size() > 2 else 1
			start_link_preview(rooms[0].to_int(), rooms[1].to_int(), round_index)
	_start_bots_from_args(args)
	_start_from_match_setup()
	runner.get_node("RunnerCamera/SpringArm3D/Camera3D").make_current()


## Los CSG del greybox se construyen al primer fotograma: hornear antes deja fuera las rampas.
func _start_bots_from_args(args: PackedStringArray) -> void:
	var simulate: bool = false
	var count: int = 0
	for arg: String in args:
		if arg.begins_with("--bots-sim="):
			simulate = true
			count = arg.get_slice("=", 1).to_int()
		elif arg.begins_with("--bots="):
			count = arg.get_slice("=", 1).to_int()
		elif arg == "--bots-preview":
			count = 7
	if count <= 0:
		return
	await get_tree().physics_frame
	await get_tree().physics_frame
	if simulate:
		start_bot_simulation(count)
		return
	add_bots(count)
	if clock.state == RoundManager.State.LOADING:
		start_round(1)
	if "--bots-preview" in args:
		start_bots_preview()


## Partida encargada desde el menú (MatchSetup): el jugador lleva el Runner elegido antes de
## crear los bots, para que el director no lo repita, y empieza la ronda 1. Sin encargo no
## hace nada: la escena sigue siendo el banco de pruebas.
func _start_from_match_setup() -> void:
	if not MatchSetup.consume():
		return
	runner.setup(MatchSetup.runner_id)
	flow.begin_match(runner)
	fast_forward.watch(runner)
	var bench_ui: Array[CanvasItem] = [$UI/Title, $UI/Help, status]
	($MatchHud as MatchHud).start_player_hud(clock, progress, score, $RoundRespawner, bench_ui)
	await get_tree().physics_frame
	await get_tree().physics_frame
	add_bots(MatchSetup.bot_count)
	start_round(1)


## Vista de revisión: el jugador queda aparcado en la zona franca sin control y una cámara
## sigue a los bots sin techos. No regala cuotas ni adelanta el reloj.
func start_bots_preview() -> BotsPreviewCamera:
	runner.controller = null
	greybox.set_ceilings_visible(false)
	# El HUD del jugador aparcado (área 0, cuota 0/2) no describe lo que se ve: solo el título.
	$UI/Help.hide()
	status.hide()
	var camera := BotsPreviewCamera.new()
	camera.name = "BotsPreviewCamera"
	camera.fov = 65.0
	camera.bots = director.bots
	camera.clock = clock
	add_child(camera)
	camera.make_current()
	return camera


## Crea el director (y hornea la navegación) la primera vez; los bots se suman al reinicio.
func add_bots(count: int) -> Array[Runner]:
	if director == null:
		director = BotDirector.new()
		director.name = "BotDirector"
		director.greybox_path = ^"../Greybox"
		director.manager_path = ^"../RoundManager"
		director.progress_path = ^"../RoundManager/RoundProgress"
		director.portal_path = ^"../Portal"
		director.player_path = ^"../Runner"
		add_child(director)
	var spawned: Array[Runner] = director.spawn_bots(count - director.bots.size())
	_ensure_bot_debug().refresh()
	return spawned


## Capa F4 de depuración de bots (solo lectura); `--bots-debug` la muestra al iniciar y
## `--bots-log` escribe el CSV de transiciones sin mostrarla.
func _ensure_bot_debug() -> BotDebugOverlay:
	if bot_debug == null:
		var args: PackedStringArray = OS.get_cmdline_user_args()
		bot_debug = BotDebugOverlay.new()
		bot_debug.name = "BotDebugOverlay"
		bot_debug.director = director
		bot_debug.logging = "--bots-log" in args
		add_child(bot_debug)
		bot_debug.set_shown("--bots-debug" in args)
	bot_debug.director = director
	return bot_debug


## Marcador, registro de bajas y mensajes centrales: solo escuchan a EventBus. Siguen
## visibles en `--bots-preview` porque describen la partida, no al jugador aparcado.
func _setup_match_hud() -> MatchHud:
	var hud := MatchHud.new()
	hud.name = "MatchHud"
	add_child(hud)
	hud.player = runner
	return hud


## Flujo de partida (PUR-064): MatchFlow recibe las órdenes de la pausa y de las pantallas
## de fin de ronda y de Dominio, y pide aquí cada ronda. Sin partida encargada desde el menú
## (bancos, vistas de revisión, `--bots-sim`) no publica resúmenes ni muestra pantallas.
func _setup_match_flow() -> void:
	flow = MatchFlow.new()
	flow.name = "MatchFlow"
	flow.manager_path = ^"../RoundManager"
	flow.progress_path = ^"../RoundManager/RoundProgress"
	flow.score_path = ^"../RoundManager/RoundProgress/RoundScore"
	flow.resolution_path = ^"../RoundResolution"
	add_child(flow)
	flow.round_requested.connect(start_round)
	results = MatchResultsScreen.new()
	results.name = "MatchResultsScreen"
	add_child(results)
	results.flow = flow
	($PauseMenu as PauseMenu).flow = flow
	fast_forward = RoundFastForward.new()
	fast_forward.name = "RoundFastForward"
	fast_forward.manager_path = flow.manager_path
	fast_forward.progress_path = flow.progress_path
	fast_forward.resolution_path = flow.resolution_path
	add_child(fast_forward)
	spectator = MatchSpectator.new()
	spectator.name = "MatchSpectator"
	spectator.fast_forward = fast_forward
	spectator.bots_source = func() -> Array[Runner]: return director.bots
	spectator.started.connect(greybox.set_ceilings_visible.bind(false))
	add_child(spectator)


## Medición sin jugador: siete bots juegan `rounds` rondas; el Runner del jugador queda
## aparcado en la zona franca sin control. Imprime SIM/SIM_SUMMARY y cierra el juego.
func start_bot_simulation(rounds: int) -> BotSimulation:
	add_bots(7)
	var simulation := BotSimulation.new()
	simulation.name = "BotSimulation"
	add_child(simulation)
	simulation.setup(self, rounds)
	if "--bots-sim-quit" in OS.get_cmdline_user_args():
		simulation.finished.connect(func(_summary: Dictionary) -> void: get_tree().quit())
	start_round(1)
	runner.controller = null
	return simulation


## Ronda de prueba: compuertas por ronda, reloj, Purga, portal y cuota del dominio.
func start_round(round_index: int) -> void:
	if clock.state in [RoundManager.State.INTRO, RoundManager.State.COUNTDOWN]:
		# RoundManager solo termina rondas en juego: se adelanta la intro antes de reiniciar.
		var countdown: float = Balance.get_f("round.countdown_s")
		clock.tick(clock.phase_left + (countdown if clock.state == RoundManager.State.INTRO
				else 0.0) + 0.001)
	if clock.state not in [RoundManager.State.LOADING, RoundManager.State.RESULTS]:
		clock.finish({"reason": MatchFlow.RESTART_REASON})
	clock.begin(1, round_index)


## Coloca al Runner al fondo de la sala 1 con el reloj a punto de terminar; al empezar la
## Purga, el piloto automático huye hacia el portal por delante del frente.
func start_purge_preview() -> void:
	start_round(1)
	clock.tick(Balance.get_f("round.intro_s") + Balance.get_f("round.countdown_s")
			+ Balance.get_f("round.duration_s") - 3.0)
	var start: Vector2 = greybox.room_point(ESCAPE_START.x, ESCAPE_START.y)
	runner.reset_at(Vector3(start.x, 0.1, start.y), 0.0)
	runner.rotation.y = PI
	runner.controller = null
	# Cuota cumplida de antemano por el camino normal: dos blancos derribados por este Runner.
	for prey: Runner in spawn_targets([ESCAPE_START + Vector2(-6, 0), ESCAPE_START + Vector2(6, 0)]):
		var hit := DamageInfo.new()
		hit.type = Enums.DamageType.BARRIER
		hit.source = runner
		hit.weapon_id = &"barrier"
		hit.amount = prey.health.current
		prey.health.apply(hit)
	EventBus.purge_started.connect(_start_escape, CONNECT_ONE_SHOT)


## Ronda 1 en juego: el piloto entra en la sala 1, derriba dos blancos con el láser para
## cumplir la cuota y vuelve al portal, que solo entonces le deja pasar.
func start_quota_preview() -> void:
	start_round(1)
	clock.tick(Balance.get_f("round.intro_s") + Balance.get_f("round.countdown_s") + 0.001)
	_prey = spawn_targets(QUOTA_TARGETS)
	for prey: Runner in _prey:
		_prey_lives[prey] = prey.health.life_id
		prey.health.current = prey.health.maximum * DEMO_INTEGRITY_FRACTION
		prey.health.repairs = false
	_gate = 1
	_reset_runner()
	_route_name = "cuota"
	_route = [greybox.corridor_point(1, 2, 24), greybox.corridor_point(1, -2, 84),
			greybox.room_point(-14, 5), greybox.room_point(HUNT_POINT.x, HUNT_POINT.y)]
	_hunt_at = _route.size() - 1
	for point: Vector2 in [Vector2(-12, 5), Vector2(-2, 2)]:
		_route.append(greybox.room_point(point.x, point.y))
	_route.append(greybox.corridor_point(1, 0, 36))
	_route.append(Vector2(0, -20))
	_route.append(Vector2(0, -2))
	_waypoint = 0
	_time = 0.0
	route_events = {}
	route_finished = false
	runner.controller = null


## Ronda 1 en juego: el jugador queda quieto en la sala 1 frente a un blanco artillado que
## dispara el láser sin parar. Muere, deja pira, su piloto huye y el blanco lo remata
## (mercy kill, +2 s); reaparece en el hub con escudo.
func start_death_preview() -> void:
	start_round(1)
	clock.tick(Balance.get_f("round.intro_s") + Balance.get_f("round.countdown_s") + 0.001)
	var gunner: Runner = spawn_targets([GUNNER_SPOT])[0]
	gunner.name = "Gunner"
	# En la sala 1, d crece hacia −Z: el artillero mira al hub (yaw π) y el jugador, a él.
	gunner.rotation.y = PI
	gunner.input_frame.laser = true
	var spot: Vector2 = greybox.room_point(DEATH_SPOT.x, DEATH_SPOT.y)
	runner.reset_at(Vector3(spot.x, 0.1, spot.y), 0.0)
	runner.health.current = runner.health.maximum * DEMO_INTEGRITY_FRACTION
	runner.controller = null
	_route_name = "muerte"
	route_events = {}


func _on_preview_destroyed(victim: Runner, _killer: Runner, _weapon: StringName) -> void:
	if _route_name == "muerte" and victim == runner:
		_log_at("muere")


func _on_preview_mercy(_killer: Runner, victim: Runner) -> void:
	if _route_name == "muerte" and victim == runner:
		_log_at("piloto rematado")


func _on_preview_respawn(respawned: Runner) -> void:
	if _route_name == "muerte" and respawned == runner:
		_log_at("reaparece")


## Ronda `round_index` en juego: el piloto sale a LINK_PREVIEW_M del portal de enlace
## `room` → `target` y va recto hacia él. Encendido, cruza a la otra sala; apagado (alguna de
## sus dos salas sigue cerrada en esa ronda), lo atraviesa sin efecto.
func start_link_preview(room: int, target: int, round_index: int = 1) -> void:
	start_round(round_index)
	clock.tick(Balance.get_f("round.intro_s") + Balance.get_f("round.countdown_s") + 0.001)
	var entry: LinkPortal = link_portals.portal(room, target)
	var start: Vector3 = entry.global_position + entry.normal() * LINK_PREVIEW_M
	runner.reset_at(start + Vector3.UP * 0.1, entry.exit_yaw() + PI)
	runner.controller = null
	runner.input_frame.throttle = 1.0


## Ronda 2: el piloto entra en la sala 3 y derriba tres blancos disparando el láser sin
## detenerse; solo frena para rematar si un blanco sobrevive a la pasada. Luego, al portal.
func start_strafe_preview() -> void:
	start_round(2)
	clock.tick(Balance.get_f("round.intro_s") + Balance.get_f("round.countdown_s") + 0.001)
	_gate = STRAFE_GATE
	_prey = spawn_targets(STRAFE_TARGETS, STRAFE_GATE)
	for prey: Runner in _prey:
		_prey_lives[prey] = prey.health.life_id
		prey.health.current = prey.health.maximum * DEMO_INTEGRITY_FRACTION
		prey.health.repairs = false
	_reset_runner()
	_route_name = "tiro en marcha"
	_route = [greybox.corridor_point(_gate, 2, 24), greybox.corridor_point(_gate, -2, 84)]
	_hunt_points = {}
	for step: Array in STRAFE_ROUTE:
		var point: Vector2 = step[0]
		if step[1] >= 0:
			_hunt_points[_route.size()] = [_prey[step[1]]]
		_route.append(greybox.room_point(point.x, point.y, _gate))
	var axis: Vector3 = greybox.GATES[_gate]
	_route.append(greybox.corridor_point(_gate, 0, 36))
	_route.append(Vector2(axis.x, axis.z) * 20.0)
	_route.append(Vector2(axis.x, axis.z) * 2.0)
	_strafing = true
	_waypoint = 0
	_time = 0.0
	route_events = {}
	route_finished = false
	runner.controller = null
	EventBus.runner_destroyed.connect(_on_strafe_kill)


func _on_strafe_kill(victim: Runner, killer: Runner, _weapon: StringName) -> void:
	if killer != runner or victim not in _prey:
		return
	var speed: float = Vector2(runner.velocity.x, runner.velocity.z).length()
	var index: int = _prey.find(victim)
	_log("blanco %d a %.0f m/s" % [index + 1, speed])
	if speed > 1.0:
		route_events["bajas en marcha"] = route_events.get("bajas en marcha", 0) + 1


## Blancos de práctica: Runners quietos que participan en la ronda (sus bajas cuentan).
func spawn_targets(points: Array, gate: int = 1) -> Array[Runner]:
	var spawned: Array[Runner] = []
	for point: Vector2 in points:
		var target: Runner = RUNNER_SCENE.instantiate()
		target.name = "Target%d" % spawned.size()
		add_child(target)
		target.controller = null
		target.get_node("RunnerCamera").set_physics_process(false)
		var world: Vector2 = greybox.room_point(point.x, point.y, gate)
		target.reset_at(Vector3(world.x, 0.1, world.y), PI / 2.0)
		progress.register(target)
		target.set_physics_process(clock.state in [RoundManager.State.LOADING,
				RoundManager.State.PLAYING, RoundManager.State.PURGE])
		spawned.append(target)
	return spawned


func _start_escape() -> void:
	_gate = 1
	_route_name = "huida"
	_route = []
	for point: Vector2 in ESCAPE_ROUTE:
		_route.append(greybox.room_point(point.x, point.y))
	_route.append(greybox.corridor_point(1, 0, 36))
	_route.append(Vector2(0, -20))
	_route.append(Vector2(0, -2))
	_waypoint = 0
	_time = 0.0
	route_events = {}
	route_finished = false


## Rutas "a" y "b" recorren la sala 1; "2", "3" y "4" las salas homónimas.
func start_route(key: String) -> void:
	_gate = key.left(1).to_int() if key.left(1).is_valid_int() else 1
	_reset_runner()
	_route_name = key
	_route = []
	if greybox.is_large():
		_route.append(greybox.corridor_point(_gate, 2, 24))
		_route.append(greybox.corridor_point(_gate, -2, 84))
		for point: Vector2 in LARGE_ROUTES[key]:
			_route.append(greybox.room_point(point.x, point.y, _gate))
		var axis: Vector3 = greybox.GATES[_gate]
		_route.append(greybox.corridor_point(_gate, 0, 36))
		_route.append(Vector2(axis.x, axis.z) * 20.0)
		# Sin cuota el portal no deja pasar: la exploración termina en la rampa, al pie del portal.
		_route.append(Vector2(axis.x, axis.z) * PORTAL_FOOT_M)
	else:
		for point: Vector2 in ROUTES[key]:
			_route.append(greybox.map_point(point))
	_waypoint = 0
	_time = 0.0
	_wall_hits = 0
	route_events = {}
	route_finished = false
	runner.controller = null


func _process(_delta: float) -> void:
	var area: int = tracker.area_of(runner)
	var text: String = "ÁREA %s" % (str(area) if area >= 0 else "—")
	if clock.state != RoundManager.State.LOADING:
		var phase: String = RoundManager.State.keys()[clock.state]
		var seconds: int = ceili(clock.seconds_left)
		text += "   |   R%d · %s · %02d:%02d" % [clock.round_index, phase, seconds / 60,
				seconds % 60]
		if clock.state == RoundManager.State.PURGE:
			text += "   |   FRENTE A %.0f m DEL HUB" % purge.front_along()
	if clock.state != RoundManager.State.LOADING:
		text += "\nCUOTA %d / %d   |   VIDAS %d   |   PUNTAJE %d" % [progress.kills_for(runner),
				clock.quota, progress.lives_left(runner), score.points_for(runner)]
		text += "   |   PORTAL ABIERTO" if portal.eligible(runner) else ""
	var slots: Array[String] = []
	for index: int in range(runner.inventory.capacity()):
		var name: String = (KillFeed.weapon_name(runner.inventory.slots[index]).to_upper()
				if index < runner.inventory.slots.size() else "—")
		var chosen: bool = index == runner.inventory.selected and index < runner.inventory.slots.size()
		slots.append("[%s]" % name if chosen else " %s " % name)
	text += "\nSECUNDARIAS %s   ·   Q/E: cambiar · K/clic derecho: disparar" % " ".join(slots)
	if runner.missile_lock.target != null:
		text += "\n%s · " % KillFeed.weapon_name(runner.missile_lock.weapon_id).to_upper() + (
				"FIJADO" if runner.missile_lock.progress >= 1.0
				else "FIJANDO %d %%" % roundi(runner.missile_lock.progress * 100.0))
	if runner.health.destroyed and clock.state == RoundManager.State.PURGE:
		text += "   |   PURGADO"
	elif runner.health.destroyed:
		var wait: float = $RoundRespawner.time_left(runner)
		text += "   |   DESTRUIDO" + (" · REAPARECES EN %.1f s" % wait if is_finite(wait) else "")
	elif runner.health.spawn_shield_s > 0.0:
		text += "   |   ESCUDO %.1f s" % runner.health.spawn_shield_s
	elif _escaped:
		text += "   |   ESCAPÓ POR EL PORTAL"
	if clock.state == RoundManager.State.RESULTS:
		text += "\nRESULTADOS · %s · F7: siguiente ronda" % (
				"ESCAPASTE" if _escaped else "PURGADO")
	elif _escaped:
		var remaining: int = $RoundResolution.counts().pending
		text += "\nQUEDAN %d PARTICIPANTES · F7: siguiente ensayo" % remaining
	status.text = text
	status.modulate = (Color(1, 0.3, 0.3) if clock.state == RoundManager.State.PURGE
			or (clock.state == RoundManager.State.PLAYING
			and clock.seconds_left <= Balance.get_f("round.warning_at_s"))
			else Color(1, 0.85, 0.4))


func _physics_process(delta: float) -> void:
	if get_tree().paused:
		return
	if overview.current:
		_overview_angle += delta * 0.25
		var focus := Vector3.ZERO if greybox.is_large() else Vector3(0, 0, greybox.room_center_z / 2.0)
		var reach: float = absf(greybox.room_center_z) * (1.6 if greybox.is_large() else 1.05)
		overview.position = focus + Vector3(sin(_overview_angle) * reach, reach * 1.25,
				cos(_overview_angle) * reach)
		overview.look_at(focus)
	if runner.position.y < -8.0 and _can_recover():
		_reset_runner()
	if clock.state not in [RoundManager.State.LOADING, RoundManager.State.PLAYING,
			RoundManager.State.PURGE]:
		return
	if _route.is_empty() or _waypoint >= _route.size():
		return
	_time += delta
	if _hunting:
		_hunt()
	else:
		_drive_toward(_route[_waypoint])
	_track_events()


func _drive_toward(target: Vector2) -> void:
	var here := Vector2(runner.global_position.x, runner.global_position.z)
	if here.distance_to(target) < ARRIVE_M:
		_hunting = _waypoint == _hunt_at
		if _hunt_points.has(_waypoint):
			_prey_focus = _hunt_points[_waypoint]
			_hunting = _prey_focus.any(_prey_alive)
		_waypoint += 1
		if _waypoint >= _route.size():
			runner.input_frame = InputFrame.new()
			_log("fin de ruta")
			route_finished = true
			print("ROUTE %s %s paredes=%d" % [
				_route_name.to_upper(), JSON.stringify(route_events), _wall_hits])
		return
	var forward: Vector3 = -runner.global_basis.z
	var wanted := Vector3(target.x - here.x, 0, target.y - here.y).normalized()
	var flat := Vector3(forward.x, 0, forward.z).normalized()
	var angle: float = atan2(flat.cross(wanted).y, flat.dot(wanted))
	var frame := InputFrame.new()
	frame.steering = clampf(-angle * 2.5, -1.0, 1.0)
	frame.throttle = 1.0 if absf(angle) < 0.6 else 0.4
	# Frenada previa a curvas cerradas, como haría un piloto: mira el ángulo del tramo siguiente.
	var speed: float = Vector2(runner.velocity.x, runner.velocity.z).length()
	var corner: float = _corner_angle()
	if here.distance_to(target) < CORNER_LOOKAHEAD_M and corner > deg_to_rad(50.0):
		frame.throttle = 0.5
		frame.brake = 0.5 if speed > CORNER_SPEED_MPS else 0.0
	if absf(angle) > 1.2:
		frame.brake = 0.6
	# Poder de la moto: saltar sobre la rampa de salto suma el impulso del salto al de la rampa.
	if _floor_name().begins_with("Kicker"):
		# Saltar en el labio (último tercio), no al pisar el pie: ahí la rampa ya aportó su altura.
		frame.jump = runner.global_position.y > greybox.KICKER_RISE * 0.66
		frame.throttle = 1.0
		frame.brake = 0.0
	if _strafing and runner.laser.acquire_target() != null:
		frame.laser = true
		frame.throttle = minf(frame.throttle, STRAFE_THROTTLE)
	runner.input_frame = frame


## Apunta al primer blanco vivo sin avanzar y dispara cuando está dentro del margen de mira.
func _hunt() -> void:
	# Un blanco cuenta como derribado aunque luego reaparezca en el hub (otra vida).
	var pool: Array = _prey_focus if not _prey_focus.is_empty() else _prey
	var alive: Array = pool.filter(_prey_alive)
	if alive.is_empty():
		_hunting = false
		if _prey_focus.is_empty():
			_log("cuota cumplida")
		_prey_focus = []
		return
	var offset: Vector3 = alive[0].global_position - runner.global_position
	var forward: Vector3 = -runner.global_basis.z
	var flat := Vector3(forward.x, 0, forward.z).normalized()
	var wanted := Vector3(offset.x, 0, offset.z).normalized()
	var angle: float = atan2(flat.cross(wanted).y, flat.dot(wanted))
	var frame := InputFrame.new()
	frame.steering = clampf(-angle * 2.5, -1.0, 1.0)
	frame.brake = 1.0
	frame.laser = absf(angle) < deg_to_rad(AIM_TOLERANCE_DEG)
	runner.input_frame = frame


func _prey_alive(prey: Runner) -> bool:
	return is_instance_valid(prey) and not prey.health.destroyed and (
		prey.health.life_id == _prey_lives.get(prey, prey.health.life_id))


func _on_escaped(escapee: Runner, _time_left: float) -> void:
	if escapee == runner:
		_escaped = true
		_log("escapa por el portal")
		_show_overview()


func _show_overview() -> void:
	portal.release_view()
	greybox.set_ceilings_visible(false)
	overview.make_current()


## Radar del HUD (PUR-062): solo lee al jugador, el portal y la Purga; se oculta solo cuando
## la cámara activa no es la del jugador (`--bots-preview`, vista general, ascenso).
func _setup_radar() -> void:
	var radar := Radar.new()
	radar.name = "Radar"
	radar.setup(runner, portal, purge, link_portals.portals)
	$UI.add_child(radar)


func _on_round_state(state: int) -> void:
	if clock.state != state:
		return
	if state == RoundManager.State.INTRO:
		_prepare_round()
	var playing: bool = state in [RoundManager.State.PLAYING, RoundManager.State.PURGE]
	for participant: Runner in progress.participants():
		participant.set_physics_process(playing and participant.is_in_group("runners"))
		if not playing:
			if participant.health.destroyed:
				participant.model.hide()
				participant.set_collision_layer_value(2, false)
			participant.input_frame = InputFrame.new()
			participant.last_input = InputFrame.new()
			participant.velocity = Vector3.ZERO
			participant.laser.reset()
			participant.barrier.reset()
			participant.secondary.reset()
	for tower: FusionTower in get_tree().get_nodes_in_group("fusion_towers"):
		if is_ancestor_of(tower):
			tower.enabled = playing
	for pickup: Pickup in get_tree().get_nodes_in_group("pickups"):
		if is_ancestor_of(pickup):
			pickup.collection_enabled = playing
			pickup.set_physics_process(playing)
	if state == RoundManager.State.RESULTS:
		_route.clear()
		_clear_death_effects()
		_clear_weapon_objects()
		_show_overview()


## Reinicio colectivo: incluye vivos y escapados fuera del grupo `runners`.
func _prepare_round() -> void:
	portal.reset()
	_clear_weapon_objects()
	for tower: FusionTower in get_tree().get_nodes_in_group("fusion_towers"):
		if is_ancestor_of(tower):
			tower.reset()
	if EventBus.purge_started.is_connected(_start_escape):
		EventBus.purge_started.disconnect(_start_escape)
	if EventBus.runner_destroyed.is_connected(_on_strafe_kill):
		EventBus.runner_destroyed.disconnect(_on_strafe_kill)
	_clear_death_effects()
	var spawns: Array[Node] = greybox.get_node("Spawns").get_children()
	var participants: Array[Runner] = progress.participants()
	for index: int in range(participants.size()):
		var marker: Node3D = spawns[index % spawns.size()]
		participants[index].reset_at(marker.global_position + Vector3.UP * 0.1,
				marker.global_rotation.y)
	for pickup: Pickup in get_tree().get_nodes_in_group("pickups"):
		if is_ancestor_of(pickup):
			pickup.reset()
	_escaped = false
	_gate = 1
	_route.clear()
	_route_name = ""
	_waypoint = 0
	_time = 0.0
	_wall_hits = 0
	_was_on_wall = false
	_airborne_s = 0.0
	_hunt_at = -1
	_hunt_points.clear()
	_hunting = false
	_strafing = false
	_prey.clear()
	_prey_lives.clear()
	_prey_focus.clear()
	route_events.clear()
	route_finished = false
	runner.controller = runner.get_node("PlayerInput") as PlayerInput
	greybox.set_ceilings_visible(not _overview_requested)
	if _overview_requested:
		overview.make_current()


func _clear_death_effects() -> void:
	for group: StringName in [&"pilots", &"pyres"]:
		for effect: Node in get_tree().get_nodes_in_group(group):
			if is_ancestor_of(effect):
				effect.remove_from_group(group)
				effect.process_mode = Node.PROCESS_MODE_DISABLED
				effect.queue_free()


func _can_recover() -> bool:
	return clock.state in [RoundManager.State.LOADING, RoundManager.State.PLAYING] and (
			not runner.health.destroyed and not _escaped and not portal.is_ascending(runner))


func _clear_weapon_objects() -> void:
	for group: StringName in [&"weapon_projectiles", &"weapon_effects"]:
		for object: Node in get_tree().get_nodes_in_group(group):
			if is_ancestor_of(object):
				object.remove_from_group(group)
				object.process_mode = Node.PROCESS_MODE_DISABLED
				object.queue_free()


func _floor_name() -> String:
	var p: Vector3 = runner.global_position
	var down := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.5, p + Vector3.DOWN * 0.6, 1)
	var hit: Dictionary = runner.get_world_3d().direct_space_state.intersect_ray(down)
	return str(hit.collider.name) if not hit.is_empty() else ""


func _corner_angle() -> float:
	if _waypoint == 0 or _waypoint + 1 >= _route.size():
		return 0.0
	var a: Vector2 = _route[_waypoint] - _route[_waypoint - 1]
	var b: Vector2 = _route[_waypoint + 1] - _route[_waypoint]
	return absf(a.angle_to(b))


func _track_events() -> void:
	var p: Vector3 = runner.global_position
	var along: float = p.dot(greybox.GATES[_gate])
	var room_key: String = "entra sala %d" % _gate
	if along > greybox.corridor_end:
		_log(room_key)
	if greybox.is_large():
		if p.y > greybox.LARGE_LEDGE_HEIGHT - 0.3 and along > greybox.corridor_end:
			_log("sobre pasarela/plataforma")
		if p.y > greybox.LARGE_DECK_HEIGHT - 0.3 and along > greybox.corridor_end:
			_log("sobre mirador")
	else:
		var platform: Rect2 = greybox.map_rect(greybox.PLATFORM)
		if p.y > greybox.PLATFORM_HEIGHT - 0.2 and platform.has_point(Vector2(p.x, p.z)):
			_log("sobre P1")
	if route_events.has(room_key) and Vector2(p.x, p.z).length() < greybox.hub_radius:
		_log("vuelve al hub")
	var radial: float = Vector2(p.x, p.z).length()
	if radial <= PORTAL_FOOT_M + ARRIVE_M + 0.5 and route_events.has(room_key):
		_log("llega al portal")
	if p.y > greybox.PODIUM_HEIGHT - 0.2 and radial < greybox.PODIUM_RADIUS:
		_log("sobre podio")
	# Vuelos (rampas de salto) y pasos bajo puentes o túneles, para verificar el recorrido.
	if runner.is_on_floor():
		if _airborne_s >= 0.4:
			_log("vuelo %.1f s" % _airborne_s)
			if p.y > greybox.LARGE_LEDGE_HEIGHT - 0.3:
				_log("aterriza en altura")
			route_events["vuelos"] = route_events.get("vuelos", 0) + 1
		_airborne_s = 0.0
	else:
		_airborne_s += get_physics_process_delta_time()
	if _floor_name().begins_with("Slab"):
		_log("cruza un puente")
	var up := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.8, p + Vector3.UP * 3.0, 1)
	if not runner.get_world_3d().direct_space_state.intersect_ray(up).is_empty():
		_log("pasa bajo puente o túnel")
	if runner.is_on_wall() and not _was_on_wall:
		_wall_hits += 1
		var hit: String = ""
		for index: int in range(runner.get_slide_collision_count()):
			var collision: KinematicCollision3D = runner.get_slide_collision(index)
			if absf(collision.get_normal().y) < 0.7:
				hit = str(collision.get_collider().get_path()).get_slice("Greybox/", 1)
		_log("pared %d (%.1f, %.1f) %s" % [_wall_hits, p.x, p.z, hit])
	_was_on_wall = runner.is_on_wall()


## Registra un evento con el reloj de juego (para escenas sin ruta de piloto automático).
func _log_at(event: String) -> void:
	var elapsed: float = Balance.get_f("round.duration_s") - clock.seconds_left
	if not route_events.has(event):
		route_events[event] = snappedf(elapsed, 0.01)
		if "--route-log" in OS.get_cmdline_user_args():
			print("EVENT %.2f %s" % [elapsed, event])


func _log(event: String) -> void:
	if not route_events.has(event):
		route_events[event] = snappedf(_time, 0.01)
		if "--route-log" in OS.get_cmdline_user_args():
			print("EVENT %.2f %s wp=%d %s" % [_time, event, _waypoint, runner.global_position])


func _reset_runner() -> void:
	var spawn: Dictionary = PenalAltiplanoGreybox.spawn_transforms()[2 * (_gate - 1)]
	runner.reset_at(spawn.position + Vector3.UP * 0.1, spawn.yaw)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		# Las pantallas de fin de ronda y de Dominio no se pausan: ya no hay partida en curso.
		if not results.is_open():
			get_tree().paused = not get_tree().paused
		return
	if get_tree().paused:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F9:
		get_tree().change_scene_to_file("res://levels/_test/weapons_sandbox.tscn")
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F4:
		_ensure_bot_debug().toggle()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F8:
		add_bots(7)
		start_round(1)
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F7:
		start_round(clock.round_index % 3 + 1 if clock.state != RoundManager.State.LOADING else 1)
	elif event.is_action_pressed("reset_runner") and _can_recover():
		_reset_runner()

