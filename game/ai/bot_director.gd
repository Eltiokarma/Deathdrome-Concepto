class_name BotDirector
extends Node
## PUR-055: crea los bots de un Dominio y reparte lo que comparten: salas, pickups (BotScout),
## presión sobre el jugador (≤ 2 bots lo eligen como objetivo) y el ruido de combate
## (CombatHeat) que lleva a los bots sin blanco hacia las peleas en curso.
## No decide por los bots: solo responde consultas de BotBrain. Hornea la navegación una vez,
## al crear los primeros bots, para que las pruebas sin bots no paguen el horneado.

const RUNNER_SCENE := preload("res://entities/runner/runner.tscn")
## Profundidad (m desde la entrada) del destino de salida del hub en cada sala.
const ROOM_GOAL_DEPTH_M := 40.0

@export var greybox_path: NodePath
@export var manager_path: NodePath
@export var progress_path: NodePath
@export var portal_path: NodePath
@export var player_path: NodePath
## PUR-054: ayuda invisible tras varias muertes seguidas del jugador sin una baja. Las
## opciones del juego la apagan aquí (ajuste `mercy_assist` de UserSettings, que nace como
## diga `ai.mercy_assist_enabled`), también a media partida.
var mercy_assist_enabled: bool = true
var navigation: DomainNavigation
## Dónde se pelea ahora: lo alimentan los hechos de combate de EventBus (ver `_on_damaged`).
var heat := CombatHeat.new()
## Elección de pickups y de pelea por longitud de ruta.
var scout := BotScout.new(self)
## Placas de antigravedad que a un bot le conviene pisar.
var plates := BotPlates.new(self)
var bots: Array[Runner] = []
var _rooms: Dictionary = {}
var _targets: Dictionary = {}
var _rng := RandomNumberGenerator.new()
## Muertes seguidas del jugador humano sin una baja suya. No se reinicia entre rondas.
var _player_deaths_without_kill: int = 0
@onready var greybox: PenalAltiplanoGreybox = get_node(greybox_path)
@onready var manager: RoundManager = get_node(manager_path)
@onready var progress: RoundProgress = get_node(progress_path)
@onready var portal: RoundPortal = get_node(portal_path)
@onready var player: Runner = get_node_or_null(player_path) as Runner


func _ready() -> void:
	mercy_assist_enabled = UserSettings.flag(UserSettingsStore.MERCY_ASSIST)
	UserSettings.changed.connect(_on_setting_changed)
	EventBus.round_intro_started.connect(_on_intro)
	EventBus.runner_destroyed.connect(_on_runner_destroyed)
	EventBus.runner_damaged.connect(_on_damaged)
	EventBus.secondary_fired.connect(_on_secondary_fired)
	EventBus.fusion_tower_detonated.connect(_on_tower_detonated)


func _on_setting_changed(key: StringName) -> void:
	if key == UserSettingsStore.MERCY_ASSIST:
		mercy_assist_enabled = UserSettings.flag(key)


func _physics_process(delta: float) -> void:
	heat.tick(delta)
	scout.tick(delta)
	plates.tick(delta)


## Añade `count` bots (máx. 7 en total) con Runners y dificultades variadas; hornea la navegación.
## Sin semilla explícita usa la de `--bots-seed=N` (1 si no se pasa).
func spawn_bots(count: int, seed_value: int = 0) -> Array[Runner]:
	if seed_value == 0:
		seed_value = _seed_from_args()
	_rng.seed = seed_value
	ensure_navigation()
	var ids: Array[StringName] = []
	for id: StringName in Balance.runner_ids():
		if player == null or id != player.runner_id:
			ids.append(id)
	var spawns: Array[Node] = greybox.get_node("Spawns").get_children()
	var mix: Array = Balance.get_a("ai.difficulty_by_domain.%d" % manager.domain_id)
	for index: int in range(bots.size(), mini(bots.size() + count, 7)):
		var bot: Runner = RUNNER_SCENE.instantiate()
		bot.name = "Bot%d" % (index + 1)
		bot.runner_id = ids[index % ids.size()]
		get_parent().add_child(bot)
		bot.get_node("RunnerCamera").set_physics_process(false)
		var brain := BotBrain.new()
		brain.name = "BotBrain"
		brain.director = self
		brain.difficulty = int(mix[index % mix.size()])
		brain.rng.seed = seed_value * 101 + index
		brain.duel_side = 1.0 if index % 2 == 0 else -1.0
		bot.add_child(brain)
		bot.controller = brain
		var marker: Node3D = spawns[(index + 1) % spawns.size()]
		bot.reset_at(marker.global_position + Vector3.UP * 0.1, marker.global_rotation.y)
		progress.register(bot)
		bot.set_physics_process(manager.state in [RoundManager.State.LOADING,
				RoundManager.State.PLAYING, RoundManager.State.PURGE])
		bots.append(bot)
	return bots


## Semilla de la tanda: `--bots-seed=N` repite la misma partida de bots en `--bots-sim`.
static func _seed_from_args() -> int:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--bots-seed="):
			return maxi(1, arg.get_slice("=", 1).to_int())
	return 1


func ensure_navigation() -> void:
	if navigation != null:
		return
	navigation = DomainNavigation.new()
	navigation.name = "Navigation"
	add_child(navigation)
	navigation.bake_from(greybox)


## Rivales atacables: en la arena (no en el portal) y fuera de la zona franca, donde nadie
## recibe daño; perseguir a alguien allí dejaría al bot girando frente al hub.
func rivals_of(runner: Runner) -> Array[Runner]:
	var result: Array[Runner] = []
	for other: Runner in progress.participants():
		if other != runner and other.is_in_group("runners") and not other.health.in_safe_zone:
			result.append(other)
	return result


func open_rooms() -> Array[int]:
	var result: Array[int] = []
	for gate: int in PenalAltiplanoGreybox.areas():
		if greybox.is_gate_open(gate):
			result.append(gate)
	return result


## Sala para un bot que sale del hub o se quedó sin nada que hacer: la de la pelea que
## más le conviene; sin peleas, la abierta con más rivales vivos; con todas vacías (inicio
## de ronda), llena salas de a `ai.states.max_bots_per_room` antes de usar otra, para que
## nadie arranque solo. El mismo tope vale para acudir a una pelea: los que ya no caben
## van a la siguiente, y así no entran los siete en caravana por un corredor de 8 m.
func claim_room(bot: Runner) -> int:
	release_room(bot)
	var fight: Vector3 = scout.fight_point(bot) if navigation != null else Vector3.INF
	var best: int = area_at(fight) if fight != Vector3.INF else scout.busiest_room(bot)
	if best <= 0:
		best = _fill_room()
	if best != -1:
		_rooms[bot.get_instance_id()] = best
	return best


## Reparto inicial: la sala con más bots asignados que aún no llega al tope; con todas en
## el tope, la menos cargada.
func _fill_room() -> int:
	var best: int = -1
	var best_load: int = -1
	var spare: int = -1
	var spare_load: int = 1 << 20
	var limit: int = Balance.get_i("ai.states.max_bots_per_room")
	var rooms: Array[int] = open_rooms()
	# Baraja con la semilla del director (no la global): la tanda se puede repetir.
	for index: int in range(rooms.size() - 1, 0, -1):
		var other: int = _rng.randi_range(0, index)
		var swap: int = rooms[index]
		rooms[index] = rooms[other]
		rooms[other] = swap
	for gate: int in rooms:
		var load: int = room_load(gate)
		if load < limit and load > best_load:
			best = gate
			best_load = load
		if load < spare_load:
			spare = gate
			spare_load = load
	return best if best != -1 else spare


## Bots en juego asignados a una sala, sin contar a `except`.
func room_load(gate: int, except: Runner = null) -> int:
	var count: int = 0
	for bot: Runner in bots:
		if bot != except and room_of(bot) == gate and bot.is_in_group("runners") and (
				not bot.health.destroyed):
			count += 1
	return count


## El bot cambia de sala por su cuenta (va hacia una pelea en otra).
func assign_room(bot: Runner, gate: int) -> void:
	if gate > 0:
		_rooms[bot.get_instance_id()] = gate


func release_room(bot: Runner) -> void:
	_rooms.erase(bot.get_instance_id())


func room_of(bot: Runner) -> int:
	return _rooms.get(bot.get_instance_id(), -1)


func room_goal(gate: int) -> Vector3:
	var point: Vector2 = greybox.room_point(_rng.randf_range(-10.0, 10.0), ROOM_GOAL_DEPTH_M,
			gate)
	return navigation.closest_point(Vector3(point.x, 0.0, point.y))


## Conexiones de 8 m entre el hub y cada sala: ahí no se duela (ver BotBrain._combat).
func is_corridor(point: Vector3) -> bool:
	var reach: float = Vector2(point.x, point.z).length()
	return reach > greybox.hub_radius and reach < greybox.corridor_end


## Punto fijo dentro de una sala (sin el azar de room_goal), ajustado a la malla.
func room_center(gate: int) -> Vector3:
	var point: Vector2 = greybox.room_point(0.0, ROOM_GOAL_DEPTH_M, gate)
	return navigation.closest_point(Vector3(point.x, 0.0, point.y))


func area_at(point: Vector3) -> int:
	return greybox.area_at(point, 0.0)


## Un punto es alcanzable si está en el hub o en una sala con la compuerta abierta.
func is_reachable(point: Vector3) -> bool:
	var area: int = area_at(point)
	return area == 0 or (area > 0 and greybox.is_gate_open(area))


## Reparto de presión: como máximo `ai.max_bots_targeting_player` contra el jugador
## (anti-frustración) y `ai.states.max_bots_per_target` contra cualquier otro. Sin este tope
## todos persiguen al mismo rival y avanzan en caravana por un corredor.
func may_target(bot: Runner, target: Runner) -> bool:
	if target == null:
		return true
	var count: int = 0
	for id: int in _targets:
		if id != bot.get_instance_id() and _targets[id] == target.get_instance_id():
			count += 1
	var limit: String = "ai.max_bots_targeting_player" if target == player and (
			player != null) else "ai.states.max_bots_per_target"
	return count < Balance.get_i(limit)


func set_target(bot: Runner, target: Runner) -> void:
	if target == null:
		_targets.erase(bot.get_instance_id())
	else:
		_targets[bot.get_instance_id()] = target.get_instance_id()


## El jugador es el Runner con mando humano; aparcado (sin controlador) o bot no cuenta.
func _has_human_player() -> bool:
	return is_instance_valid(player) and player.controller is PlayerInput


## Ayuda activa: el jugador acumula `ai.mercy_assist_deaths_without_kill` muertes sin baja.
func mercy_assist_active() -> bool:
	return mercy_assist_enabled and _has_human_player() and (
			_player_deaths_without_kill >= Balance.get_i("ai.mercy_assist_deaths_without_kill"))


## Dificultad con la que juega ahora un bot de dificultad base `base`: con la ayuda activa
## baja `ai.mercy_assist_levels`, sin pasar de `ai.min_difficulty`.
func effective_difficulty(base: int) -> int:
	if not mercy_assist_active():
		return base
	var floor_level: int = mini(base, Balance.get_i("ai.min_difficulty"))
	return maxi(floor_level, base - Balance.get_i("ai.mercy_assist_levels"))


func hub_center() -> Vector3:
	return Vector3.ZERO


func portal_point() -> Vector3:
	return portal.global_position


func _on_intro(_domain: int, _round: int, _quota: int) -> void:
	_rooms.clear()
	_targets.clear()
	heat.clear()
	scout.clear()
	plates.clear()


## Ruido de combate: daño entre Runners (en el sitio de la víctima), secundarias (donde se
## disparan), bajas y torres. El daño sin autor (Purga, caídas) no es una pelea.
func _on_damaged(victim: Runner, info: DamageInfo, _remaining: float) -> void:
	if is_instance_valid(victim) and info != null and is_instance_valid(info.source) and (
			info.source != victim):
		heat.add(victim.global_position, info.amount * Balance.get_f("ai.heat.per_damage"))


func _on_secondary_fired(shooter: Runner, _weapon_id: StringName) -> void:
	if is_instance_valid(shooter) and not shooter.health.in_safe_zone:
		heat.add(shooter.global_position, Balance.get_f("ai.heat.shot"))


func _on_tower_detonated(tower: Node3D, _trigger: Runner) -> void:
	if is_instance_valid(tower) and tower.is_inside_tree():
		heat.add(tower.global_position, Balance.get_f("ai.heat.explosion"))


## Cuenta muertes y bajas del jugador humano. Su baja apaga la ayuda al instante; morir
## (por un rival, por la Purga o por un peligro) la acerca. Sin jugador humano no cuenta.
func _on_runner_destroyed(victim: Runner, killer: Runner, _weapon: StringName) -> void:
	if is_instance_valid(victim) and is_instance_valid(killer) and killer != victim:
		heat.add(victim.global_position, Balance.get_f("ai.heat.kill"))
	if not _has_human_player():
		return
	if killer == player and victim != player:
		_player_deaths_without_kill = 0
	elif victim == player:
		_player_deaths_without_kill += 1
