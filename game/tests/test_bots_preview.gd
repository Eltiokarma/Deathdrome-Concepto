extends GutTest
## --bots-preview: siete bots con BotBrain, jugador aparcado y cámara de seguimiento activa.

const SANDBOX := preload("res://levels/domain_01/penal_altiplano_sandbox.tscn")

var sandbox: Node3D


func before_each() -> void:
	sandbox = add_child_autofree(SANDBOX.instantiate())
	await wait_physics_frames(2)


func test_preview_follows_bots_without_player_control() -> void:
	sandbox.add_bots(7)
	sandbox.start_round(1)
	var camera: BotsPreviewCamera = sandbox.start_bots_preview()
	var runner: Runner = sandbox.get_node("Runner")
	assert_null(runner.controller, "El jugador queda aparcado sin control")
	assert_eq(camera.bots.size(), 7)
	for bot: Runner in camera.bots:
		assert_true(bot.controller is BotBrain)
	assert_true(camera.current, "La cámara de seguimiento es la activa")
	await wait_physics_frames(2)
	assert_not_null(camera.followed, "Sigue a un bot desde el primer fotograma")
	for ceiling: Node3D in get_tree().get_nodes_in_group(&"greybox_ceiling"):
		if sandbox.is_ancestor_of(ceiling):
			assert_false(ceiling.visible, "Sin techos para ver a los bots")
			break
	assert_false(sandbox.get_node("UI/Status").visible, "Sin HUD del jugador aparcado")
	assert_false(sandbox.get_node("UI/Help").visible, "Sin ayuda de teclas")
	assert_eq(camera.clock, sandbox.get_node("RoundManager"), "El rótulo lleva el reloj")


func test_camera_stays_close_and_clear_of_world() -> void:
	sandbox.add_bots(7)
	sandbox.start_round(1)
	var camera: BotsPreviewCamera = sandbox.start_bots_preview()
	await wait_physics_frames(90)
	assert_not_null(camera.followed)
	var bot_pos: Vector3 = camera.followed.global_position
	var distance: float = camera.global_position.distance_to(bot_pos)
	assert_lt(distance, 25.0, "Plano cercano al bot seguido")
	var probe := PhysicsPointQueryParameters3D.new()
	probe.position = camera.global_position
	probe.collision_mask = BotsPreviewCamera.WORLD_MASK
	var inside: Array = camera.get_world_3d().direct_space_state.intersect_point(probe)
	assert_eq(inside.size(), 0, "La cámara no queda dentro de un muro o techo")
