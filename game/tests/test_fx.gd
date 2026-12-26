extends GutTest
## Los efectos son dibujo, pero lo que enseñan tiene que ser cierto: la onda se ve justo hasta
## donde daña, la explosión sale donde murió el Runner y nada queda vivo de más.


func test_the_wave_is_drawn_up_to_what_it_hurts() -> void:
	var pulse := BlastPulse.new()
	add_child_autofree(pulse)
	pulse.set_process(false)
	pulse.setup(6.0, 1.8, Color.CYAN)
	pulse._process(BlastPulse.DURATION_S * 0.999)
	var box: AABB = pulse._mesh.transform * pulse._mesh.get_aabb()
	assert_almost_eq(box.end.x, 6.0, 0.05, "Radio")
	assert_almost_eq(box.end.y, 1.8, 0.01, "Alto")
	assert_almost_eq(box.position.y, 0.0, 0.01, "Desde el piso")


func test_the_burst_goes_where_the_pyre_is_moved_after_creating_it() -> void:
	var pyre := Pyre.new()
	add_child_autofree(pyre)
	pyre.global_position = Vector3(30, 0, 12)
	for spray: CPUParticles3D in pyre.find_children("*", "CPUParticles3D", true, false):
		assert_true(spray.local_coords, "En coordenadas propias: sigue a la pira")
	assert_gt(pyre._flames.size(), 0)
	pyre.set_process(false)
	pyre.tick(Pyre.EXPLOSION_S + 0.01)
	assert_false(pyre._flash.visible, "La bola de fuego ya pasó")
	assert_true(pyre._flames[0].visible, "Quedan las llamas")


func test_the_whip_bolt_is_one_draw() -> void:
	var arc := IonArc.new()
	add_child_autofree(arc)
	arc.setup(Vector3(0, 1, 0), Vector3(20, 1, 3), Color.BLUE)
	var bolts: Array[Node] = arc.find_children("*", "MeshInstance3D", true, false)
	assert_eq(bolts.size(), 1)
	var box: AABB = (bolts[0] as MeshInstance3D).get_aabb()
	assert_almost_eq(box.end.x, 20.0, 0.6)


func test_effects_never_collide() -> void:
	var missile := MissileProjectile.new()
	add_child_autofree(missile)
	missile.set_physics_process(false)
	var flare := DecoyFlare.new()
	add_child_autofree(flare)
	for effect: Node in [missile, flare]:
		assert_eq(effect.find_children("*", "CollisionObject3D", true, false).size(), 0)
