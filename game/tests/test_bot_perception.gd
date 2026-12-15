extends GutTest
## Percepción de bots: cono, alcance, oclusión, oído, memoria y misiles entrantes.

const VEHICLE := preload("res://entities/runner/runner.tscn")

var bot: Runner
var rival: Runner
var perception: BotPerception


func before_each() -> void:
	bot = _runner(Vector3.ZERO)
	rival = _runner(Vector3(0, 0, -20))
	perception = BotPerception.new(bot)
	await wait_physics_frames(2)


func test_sees_inside_cone_and_not_outside() -> void:
	perception.update(0.1, _rivals())
	assert_true(perception.can_see(rival), "De frente")
	# 60° a la derecha: dentro de ±70°.
	rival.position = Vector3(20 * sin(deg_to_rad(60)), 0, -20 * cos(deg_to_rad(60)))
	await wait_physics_frames(2)
	perception.update(0.1, _rivals())
	assert_true(perception.can_see(rival), "60° dentro del cono")
	rival.position = Vector3(20 * sin(deg_to_rad(80)), 0, -20 * cos(deg_to_rad(80)))
	await wait_physics_frames(2)
	perception.update(0.1, _rivals())
	assert_false(perception.can_see(rival), "80° fuera del cono")
	assert_eq(perception.visible_rivals().size(), 0)


func test_range_limit() -> void:
	rival.position = Vector3(0, 0, -(Balance.get_f("ai.vision_range_m") + 5.0))
	await wait_physics_frames(2)
	perception.update(0.1, _rivals())
	assert_false(perception.can_see(rival))
	assert_false(perception.remembers(rival))


func test_wall_blocks_sight() -> void:
	_wall(Vector3(0, 0.5, -10))
	await wait_physics_frames(2)
	perception.update(0.1, _rivals())
	assert_false(perception.can_see(rival))


func test_hears_laser_behind_within_range_only() -> void:
	rival.position = Vector3(0, 0, 15)
	rival.last_input.laser = true
	await wait_physics_frames(2)
	perception.update(0.1, _rivals())
	assert_false(perception.can_see(rival), "Detrás: no lo ve")
	assert_true(perception.remembers(rival), "Pero lo oye")
	assert_almost_eq(perception.last_known(rival).z, 15.0, 0.01)
	perception.forget_all()
	rival.position = Vector3(0, 0, Balance.get_f("ai.hearing_range_m") + 5.0)
	await wait_physics_frames(2)
	perception.update(0.1, _rivals())
	assert_false(perception.remembers(rival), "Demasiado lejos para oír")


func test_hears_secondary_shot() -> void:
	rival.position = Vector3(0, 0, 10)
	await wait_physics_frames(2)
	EventBus.secondary_fired.emit(rival, &"missile")
	perception.update(0.1, _rivals())
	assert_true(perception.remembers(rival))
	perception.update(0.1, _rivals())
	assert_eq(perception.best_target(), rival, "Recordado aunque ya no dispare")


func test_memory_expires_after_memory_s() -> void:
	perception.update(0.1, _rivals())
	rival.position = Vector3(0, 0, 30)
	await wait_physics_frames(2)
	var memory: float = Balance.get_f("ai.memory_s")
	perception.update(memory - 0.5, _rivals())
	assert_true(perception.remembers(rival))
	assert_almost_eq(perception.last_known(rival).z, -20.0, 0.01, "Última posición vista")
	perception.update(1.0, _rivals())
	assert_false(perception.remembers(rival))
	assert_eq(perception.last_known(rival), Vector3.INF)
	assert_null(perception.best_target())


func test_ignores_destroyed_and_escaped() -> void:
	perception.update(0.1, _rivals())
	assert_true(perception.remembers(rival))
	rival.health.destroyed = true
	perception.update(0.1, _rivals())
	assert_false(perception.can_see(rival))
	assert_false(perception.remembers(rival))
	rival.health.destroyed = false
	rival.remove_from_group("runners")
	perception.update(0.1, _rivals())
	assert_false(perception.can_see(rival), "Escapó por el portal")
	assert_null(perception.best_target())


func test_best_target_prefers_closest_visible() -> void:
	var near: Runner = _runner(Vector3(5, 0, -10))
	await wait_physics_frames(2)
	perception.update(0.1, _rivals())
	assert_eq(perception.best_target(), near)
	near.position = Vector3(0, 0, 40)
	await wait_physics_frames(2)
	perception.update(0.1, _rivals())
	assert_eq(perception.best_target(), rival, "El visible gana al recordado")


func test_incoming_missile_only_when_homing_on_owner() -> void:
	assert_null(perception.incoming_missile())
	var missile := MissileProjectile.new()
	add_child_autofree(missile)
	missile.global_position = rival.global_position + Vector3.UP * 0.35
	missile.setup(rival, Vector3.BACK, bot)
	missile.set_physics_process(false)
	assert_eq(perception.incoming_missile(), missile)
	var other := MissileProjectile.new()
	add_child_autofree(other)
	other.setup(rival, Vector3.BACK, null)
	other.set_physics_process(false)
	missile.queue_free()
	await wait_physics_frames(1)
	assert_null(perception.incoming_missile(), "Sin guía no cuenta")


func _rivals() -> Array[Runner]:
	var result: Array[Runner] = []
	for node: Node in get_tree().get_nodes_in_group("runners"):
		result.append(node as Runner)
	for node: Node in get_children():
		if node is Runner and not node in result:
			result.append(node as Runner)
	return result


func _runner(point: Vector3) -> Runner:
	var result: Runner = VEHICLE.instantiate()
	result.position = point
	add_child_autofree(result)
	result.controller = null
	result.set_physics_process(false)
	result.get_node("RunnerCamera").set_physics_process(false)
	return result


func _wall(point: Vector3) -> StaticBody3D:
	var wall := StaticBody3D.new()
	wall.position = point
	wall.collision_layer = 1
	wall.collision_mask = 0
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(10, 3, 1)
	collider.shape = box
	wall.add_child(collider)
	add_child_autofree(wall)
	return wall
