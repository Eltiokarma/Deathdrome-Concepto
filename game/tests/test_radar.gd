extends GutTest
## PUR-062: radar del HUD. Conversión pura de mundo a radar y marcas sobre el Dominio 1.

const SANDBOX := preload("res://levels/domain_01/penal_altiplano_sandbox.tscn")
const YAWS: Array[float] = [0.0, 0.9, PI / 2.0, PI, -2.3]
const RANGE_M := 150.0
const RADIUS_PX := 57.6

var sandbox: Node3D
var player: Runner
var radar: Radar


func before_each() -> void:
	sandbox = add_child_autofree(SANDBOX.instantiate())
	await wait_physics_frames(2)
	player = sandbox.get_node("Runner")
	radar = Radar.new()
	radar.setup(player, sandbox.get_node("Portal"), sandbox.get_node("DomainPurgeField"))
	sandbox.get_node("UI").add_child(radar)


func _rival() -> Runner:
	var spawned: Array[Runner] = sandbox.spawn_targets([Vector2(0, 30)])
	spawned[0].set_physics_process(false)
	return spawned[0]


func _of_kind(kind: Radar.Kind) -> Array[Dictionary]:
	return radar.blips().filter(func(blip: Dictionary) -> bool: return blip.kind == kind)


func _start_playing() -> void:
	sandbox.start_round(1)
	var clock: RoundManager = sandbox.get_node("RoundManager")
	clock.tick(Balance.get_f("round.intro_s") + Balance.get_f("round.countdown_s") + 0.001)
	assert_eq(clock.state, RoundManager.State.PLAYING)


func test_range_comes_from_balance() -> void:
	assert_eq(radar.range_m(), Balance.get_f("hud.radar_range_m"))
	assert_eq(radar.range_m(), RANGE_M, "docs/05: 150 m de alcance")


func test_pure_conversion_puts_what_is_ahead_on_top() -> void:
	for yaw: float in YAWS:
		var forward: Vector2 = Vector2(-sin(yaw), -cos(yaw))
		var right := Vector2(-forward.y, forward.x)
		var ahead: Dictionary = Radar.world_to_radar(forward * 75.0, forward, RANGE_M, RADIUS_PX)
		assert_almost_eq(ahead.position, Vector2(0, -RADIUS_PX / 2.0), Vector2(0.01, 0.01))
		assert_false(ahead.clipped)
		var beside: Dictionary = Radar.world_to_radar(right * 30.0, forward, RANGE_M, RADIUS_PX)
		assert_almost_eq(beside.position, Vector2(RADIUS_PX / 5.0, 0), Vector2(0.01, 0.01))
		var behind: Dictionary = Radar.world_to_radar(-forward * 150.0, forward, RANGE_M, RADIUS_PX)
		assert_almost_eq(behind.position, Vector2(0, RADIUS_PX), Vector2(0.01, 0.01))
		assert_false(behind.clipped, "El alcance exacto todavía está dentro")


func test_pure_conversion_clips_to_the_edge() -> void:
	var far: Dictionary = Radar.world_to_radar(Vector2(300, -400), Vector2.UP, RANGE_M, RADIUS_PX)
	assert_true(far.clipped)
	assert_almost_eq(far.position.length(), RADIUS_PX, 0.01)
	assert_almost_eq(far.position.normalized(), Vector2(0.6, -0.8), Vector2(0.001, 0.001))
	var still: Dictionary = Radar.world_to_radar(Vector2(10, 0), Vector2.ZERO, RANGE_M, RADIUS_PX)
	assert_false(is_nan(still.position.x), "Un rumbo nulo no rompe la conversión")


func test_rival_ahead_is_on_top_for_any_heading() -> void:
	var rival: Runner = _rival()
	for yaw: float in YAWS:
		player.rotation.y = yaw
		rival.global_position = player.global_position - player.global_basis.z * 60.0
		var marks: Array[Dictionary] = _of_kind(Radar.Kind.RUNNER)
		assert_eq(marks.size(), 1)
		assert_almost_eq(marks[0].position.x, 0.0, 0.05, "Centrado con rumbo %.1f" % yaw)
		assert_almost_eq(marks[0].position.y, -radar.dial_radius_px() * 60.0 / RANGE_M, 0.05)
		assert_false(marks[0].clipped)
		assert_eq(marks[0].color, rival.stats.color, "El punto lleva el color del rival")
	rival.global_position = player.global_position + player.global_basis.x * 60.0
	assert_gt(_of_kind(Radar.Kind.RUNNER)[0].position.x, 0.0, "A la derecha, a la derecha")


func test_rival_out_of_range_is_an_edge_marker() -> void:
	var rival: Runner = _rival()
	player.rotation.y = 0.7
	rival.global_position = player.global_position - player.global_basis.z * 400.0
	var mark: Dictionary = _of_kind(Radar.Kind.RUNNER)[0]
	assert_true(mark.clipped)
	assert_almost_eq(mark.position.length(), radar.dial_radius_px(), 0.05)
	assert_almost_eq(mark.position.x, 0.0, 0.05, "El marcador de borde conserva la dirección")
	assert_lt(mark.position.y, 0.0)


func test_cloaked_destroyed_and_escaped_rivals_are_hidden() -> void:
	var rival: Runner = _rival()
	assert_eq(_of_kind(Radar.Kind.RUNNER).size(), 1)
	rival.health.cloaked = true
	assert_eq(_of_kind(Radar.Kind.RUNNER).size(), 0, "Camuflado: fuera del radar")
	rival.health.cloaked = false
	rival.health.destroyed = true
	assert_eq(_of_kind(Radar.Kind.RUNNER).size(), 0, "Destruido: fuera del radar")
	rival.health.destroyed = false
	rival.remove_from_group("runners")
	assert_eq(_of_kind(Radar.Kind.RUNNER).size(), 0, "Escapado: fuera del radar")
	assert_eq(player.health.cloaked, false, "El radar no toca el estado")


func test_pickups_are_crosses_only_while_available_and_in_range() -> void:
	var pickup: Pickup = null
	for candidate: Pickup in get_tree().get_nodes_in_group("pickups"):
		if sandbox.is_ancestor_of(candidate):
			pickup = candidate
			break
	assert_not_null(pickup)
	player.rotation.y = 0.0
	player.global_position = pickup.global_position + Vector3(0, 0, 30)
	var near: Array[Dictionary] = _of_kind(Radar.Kind.PICKUP).filter(
		func(blip: Dictionary) -> bool:
			return blip.position.distance_to(
				Vector2(0, -radar.dial_radius_px() * 30.0 / RANGE_M)) < 0.05)
	assert_eq(near.size(), 1, "El pickup está delante, a 30 m")
	var before: int = _of_kind(Radar.Kind.PICKUP).size()
	pickup.available = false
	assert_eq(_of_kind(Radar.Kind.PICKUP).size(), before - 1, "Recogido: desaparece")
	pickup.available = true
	player.global_position += Vector3(5000, 0, 0)
	assert_eq(_of_kind(Radar.Kind.PICKUP).size(), 0, "Los pickups lejanos no van al borde")


func test_portal_shows_only_when_open_for_the_player() -> void:
	_start_playing()
	var progress: RoundProgress = sandbox.get_node("RoundManager/RoundProgress")
	assert_eq(_of_kind(Radar.Kind.PORTAL).size(), 0, "Sin cuota el portal está cerrado")
	progress._kills[player.get_instance_id()] = progress.manager.quota
	var portal: RoundPortal = sandbox.get_node("Portal")
	assert_true(portal.eligible(player))
	var marks: Array[Dictionary] = _of_kind(Radar.Kind.PORTAL)
	assert_eq(marks.size(), 1)
	assert_eq(marks[0].color, player.stats.color, "Portal abierto en el color del jugador")
	player.global_position = portal.global_position + Vector3(0, 0, 500)
	player.rotation.y = 0.0
	var far: Dictionary = _of_kind(Radar.Kind.PORTAL)[0]
	assert_true(far.clipped, "Lejos, el portal queda como marcador de borde")
	assert_almost_eq(far.position, Vector2(0, -radar.dial_radius_px()), Vector2(0.05, 0.05))


func test_purge_front_is_drawn_only_during_the_purge() -> void:
	_start_playing()
	assert_eq(radar.purge_fronts().size(), 0, "Sin Purga no hay frente")
	var clock: RoundManager = sandbox.get_node("RoundManager")
	var purge: DomainPurgeField = sandbox.get_node("DomainPurgeField")
	var greybox: PenalAltiplanoGreybox = sandbox.get_node("Greybox")
	clock.tick(Balance.get_f("round.duration_s") + 0.001)
	assert_eq(clock.state, RoundManager.State.PURGE)
	purge.tick(1.0)
	var fronts: Array[PackedVector2Array] = radar.purge_fronts()
	assert_gt(fronts.size(), 0, "Un frente por sala abierta")
	var open_gate: int = -1
	for gate: int in greybox.GATES:
		if greybox.is_gate_open(gate):
			open_gate = gate
			break
	var axis: Vector3 = greybox.GATES[open_gate]
	var middle: Vector2 = fronts[0][fronts[0].size() / 2]
	assert_almost_eq(Vector3(middle.x, 0, middle.y).dot(axis), purge.front_along(), 0.01,
		"El frente del radar está donde mata la Purga")
	# Con el jugador 40 m por delante del frente, la línea cruza el dial por detrás.
	player.global_position = axis * (purge.front_along() - 40.0)
	player.look_at(Vector3.ZERO, Vector3.UP)
	var segments: Array[PackedVector2Array] = radar.purge_segments()
	assert_gt(segments.size(), 0)
	for point: Vector2 in segments[0]:
		assert_almost_eq(point.y, radar.dial_radius_px() * 40.0 / RANGE_M, 0.05)
		assert_lte(point.length(), radar.dial_radius_px() + 0.01, "Recortado al dial")
	# Cuando el frente entra a los patios, el radar dibuja sus dos brazos y ahí es donde mata.
	var salas: int = fronts.size()
	purge.travel = greybox.area_far_edge() - 200.0
	purge.tick(0.01)
	fronts = radar.purge_fronts()
	assert_eq(fronts.size(), salas + 2, "Ronda 1: solo el patio 5")
	for line: PackedVector2Array in fronts.slice(salas):
		var point: Vector2 = line[line.size() / 2]
		assert_true(purge.contains(Vector3(point.x, 0, point.y) * 1.01))
		assert_false(purge.contains(Vector3(point.x, 0, point.y) * 0.99))
	# Al llegar los frentes al hub, queda el cierre radial.
	purge.travel = purge.max_travel()
	purge.radius = 5.0
	var ring: Array[PackedVector2Array] = radar.purge_fronts()
	assert_eq(ring.size(), 1)
	assert_almost_eq(ring[0][0].length(), 5.0, 0.01)


func test_hidden_without_a_living_player() -> void:
	assert_true(radar.should_show(), "Visible con el jugador vivo y su cámara activa")
	player.health.destroyed = true
	assert_false(radar.should_show(), "Oculto con el jugador destruido")
	player.health.destroyed = false
	sandbox.get_node("Overview").make_current()
	assert_false(radar.should_show(), "Oculto si la cámara activa no es la del jugador")
	var orphan := Radar.new()
	add_child_autofree(orphan)
	assert_false(orphan.should_show(), "Oculto sin jugador")
	assert_eq(orphan.blips().size(), 0)
	await wait_process_frames(2)
	assert_false(orphan.visible)
	assert_false(radar.visible)


func test_radar_key_enlarges_it_in_the_bottom_right_corner() -> void:
	player.set_physics_process(false)
	await wait_process_frames(2)
	var base: float = Radar.BASE_SIDE_PX * Radar.HUD_SCALE
	assert_eq(radar.size, Vector2(base, base), "64×64 px del HUD a escala ×2")
	var screen: Vector2 = radar.get_viewport_rect().size
	assert_almost_eq(radar.get_global_rect().end, screen - Vector2.ONE * Radar.MARGIN_PX,
		Vector2(0.5, 0.5), "Abajo a la derecha")
	player.last_input.radar = true
	await wait_process_frames(2)
	assert_true(radar.expanded)
	assert_eq(radar.size, Vector2(base, base) * Radar.EXPANDED_MULT, "Radar ampliado")
	assert_almost_eq(radar.get_global_rect().end, screen - Vector2.ONE * Radar.MARGIN_PX,
		Vector2(0.5, 0.5), "Sigue anclado a la esquina")
	player.last_input.radar = false
	await wait_process_frames(2)
	assert_eq(radar.size, Vector2(base, base))
