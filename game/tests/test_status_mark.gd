extends GutTest
## PUR-046/047: marca visible sobre el Runner aturdido o drenado, mientras dura el estado.

const RUNNER := preload("res://entities/runner/runner.tscn")
const STEP := 1.0 / 60.0

var arena: Node3D
var shooter: Runner
var rival: Runner


func before_each() -> void:
	arena = add_child_autofree(Node3D.new())
	shooter = RUNNER.instantiate()
	rival = RUNNER.instantiate()
	arena.add_child(shooter)
	arena.add_child(rival)
	for who: Runner in [shooter, rival]:
		who.controller = null
		who.set_physics_process(false)
	shooter.reset_at(Vector3.ZERO)
	rival.reset_at(Vector3(0, 0, -10))
	await wait_physics_frames(2)


func test_stun_mark_orbits_the_runner_while_the_stun_lasts() -> void:
	assert_null(rival.status.mark(StatusMark.Kind.STUN), "Sin estado no hay marca")
	rival.status.stun(1.5, 3.0)
	rival.status.tick(STEP)
	var mark: StatusMark = rival.status.mark(StatusMark.Kind.STUN)
	assert_not_null(mark)
	assert_eq(mark.get_parent(), rival.model, "Va con el modelo: se oculta con él")
	assert_eq(mark.kind, StatusMark.Kind.STUN)
	assert_eq(mark.get_child_count(), StatusMark.SPARKS)
	assert_gt(mark.position.y, 1.0, "Sobre el casco")
	assert_null(rival.status.mark(StatusMark.Kind.DRAIN))
	var before: float = mark.rotation.y
	rival.status.tick(STEP)
	assert_eq(rival.status.mark(StatusMark.Kind.STUN), mark, "La misma marca, no otra nueva")
	assert_gt(mark.rotation.y, before, "Las chispas giran")
	# Termina el aturdimiento y queda la inmunidad: la marca se va con el aturdimiento.
	rival.status.tick(1.5)
	assert_false(rival.status.is_stunned())
	assert_gt(rival.status.stun_immune_left, 0.0)
	assert_null(rival.status.mark(StatusMark.Kind.STUN))
	assert_true(mark.is_queued_for_deletion())


func test_drain_mark_closes_on_the_runner_until_the_drain_ends() -> void:
	assert_true(rival.status.drain(shooter))
	rival.status.tick(STEP)
	var mark: StatusMark = rival.status.mark(StatusMark.Kind.DRAIN)
	assert_not_null(mark)
	assert_eq(mark.kind, StatusMark.Kind.DRAIN)
	assert_null(rival.status.mark(StatusMark.Kind.STUN))
	var widest: float = mark.scale.x
	rival.status.tick(StatusMark.RING_PERIOD_S * 0.5)
	assert_lt(mark.scale.x, widest, "El aro se cierra")
	assert_gte(mark.scale.x, StatusMark.RING_MIN_SCALE)
	assert_eq(mark.scale.y, 1.0)
	rival.status.tick(Balance.get_f("weapons.drainer.duration_s"))
	assert_eq(rival.status.drain_left, 0.0)
	assert_null(rival.status.mark(StatusMark.Kind.DRAIN))


func test_both_marks_show_together_and_go_with_the_life() -> void:
	rival.status.stun(1.5, 3.0)
	rival.status.drain(shooter)
	rival.status.tick(STEP)
	var stun: StatusMark = rival.status.mark(StatusMark.Kind.STUN)
	var drain: StatusMark = rival.status.mark(StatusMark.Kind.DRAIN)
	assert_not_null(stun)
	assert_not_null(drain)
	assert_ne(stun, drain)
	rival.status.reset()
	assert_null(rival.status.mark(StatusMark.Kind.STUN))
	assert_null(rival.status.mark(StatusMark.Kind.DRAIN))
	assert_true(stun.is_queued_for_deletion())
	assert_true(drain.is_queued_for_deletion())
