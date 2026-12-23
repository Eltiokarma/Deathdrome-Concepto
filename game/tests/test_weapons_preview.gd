extends GutTest
## La demostración usa InputFrame y las armas reales; sus resultados también se verifican.

const SCENE := preload("res://levels/_test/weapons_sandbox.tscn")


func test_preview_shows_every_weapon_working() -> void:
	var scene: Node3D = add_child_autofree(SCENE.instantiate())
	scene.start_preview()
	await wait_physics_frames(32 * 60)
	var events: Dictionary = scene.preview_events
	gut.p("Weapons demo: %s" % events)
	assert_eq(events.get("missile", 0), 1)
	assert_eq(events.get("shockwave", 0), 2)
	assert_eq(events.get("towers", 0), 4, "Dos torres por onda y luego dos por láser")
	assert_almost_eq(events.get("missile_damage", 0.0), Balance.get_f("weapons.missile.damage"), 0.01)
	assert_gt(events.get("ground_damage", 0.0), 0.0)
	assert_eq(events.get("jumper_damage", -1.0), 0.0, "El salto evita la onda")
	# Embestida: un golpe, con su daño, su autodaño y el blanco empujado hacia delante.
	assert_eq(events.get("ram", 0), 1, "Embiste una vez, con el blanco fijado")
	assert_almost_eq(events.get("ram_damage", 0.0), Balance.get_f("weapons.ram.damage"), 0.01)
	assert_almost_eq(events.get("ram_self_damage", 0.0), Balance.get_f("weapons.ram.self_damage"),
			0.01)
	assert_gt(events.get("ram_push_m", 0.0), 1.0, "El golpe empuja al blanco")
	# Látigo: daño, aturdimiento de `stun_s` sin moverse pese a pisar a fondo, y después se va.
	assert_eq(events.get("ion_whip", 0), 1)
	assert_almost_eq(events.get("whip_damage", 0.0), Balance.get_f("weapons.ion_whip.damage"), 0.01)
	assert_almost_eq(events.get("whip_stunned_s", 0.0), Balance.get_f("weapons.ion_whip.stun_s"),
			0.05)
	assert_lt(events.get("whip_stunned_move_m", 99.0), 0.05, "Aturdido no arranca")
	assert_gt(events.get("whip_escape_m", 0.0), 2.0, "Pasado el aturdimiento, se va")
	# Drenador: un proyectil, la barrera a cero y todo el daño por segundo.
	assert_eq(events.get("drainer", 0), 1)
	assert_eq(events.get("drain_barrier", -1.0), 0.0, "El impacto vacía la barrera")
	assert_almost_eq(events.get("drain_damage", 0.0), Balance.get_f(
			"weapons.drainer.damage_per_s") * Balance.get_f("weapons.drainer.duration_s"), 0.01)
