extends GutTest
## PUR-062: el sandbox del Dominio 1 monta el radar en el HUD y lo oculta sin jugador a la vista.

const SANDBOX := preload("res://levels/domain_01/penal_altiplano_sandbox.tscn")

var sandbox: Node3D
var radar: Radar


func before_each() -> void:
	sandbox = add_child_autofree(SANDBOX.instantiate())
	await wait_physics_frames(2)
	radar = sandbox.get_node_or_null("UI/Radar") as Radar


func test_sandbox_mounts_the_radar_wired_to_the_round() -> void:
	assert_not_null(radar, "El nivel crea el radar dentro de la capa UI")
	assert_eq(radar.player, sandbox.get_node("Runner"))
	assert_eq(radar.portal, sandbox.get_node("Portal"))
	assert_eq(radar.purge, sandbox.get_node("DomainPurgeField"))
	await wait_process_frames(2)
	assert_true(radar.visible, "Visible al conducir")
	var screen: Rect2 = radar.get_viewport_rect()
	assert_true(screen.encloses(radar.get_global_rect()), "Entero dentro de la pantalla")
	assert_gt(radar.get_global_rect().position.y, screen.size.y * 0.5, "Mitad inferior")
	assert_gt(radar.get_global_rect().position.x, screen.size.x * 0.5, "Mitad derecha")


func test_bots_show_up_and_radar_does_not_change_the_round() -> void:
	sandbox.add_bots(7)
	sandbox.start_round(1)
	var clock: RoundManager = sandbox.get_node("RoundManager")
	var runner: Runner = sandbox.get_node("Runner")
	var state: int = clock.state
	var where: Vector3 = runner.global_position
	var integrity: float = runner.health.current
	var rivals: Array = radar.blips().filter(
		func(blip: Dictionary) -> bool: return blip.kind == Radar.Kind.RUNNER)
	assert_eq(rivals.size(), 7, "Los siete bots aparecen en el radar")
	radar.purge_segments()
	assert_eq(clock.state, state, "El radar solo escucha")
	assert_eq(runner.global_position, where)
	assert_eq(runner.health.current, integrity)


func test_radar_hides_in_bots_preview() -> void:
	sandbox.add_bots(7)
	sandbox.start_round(1)
	sandbox.start_bots_preview()
	await wait_process_frames(2)
	assert_false(radar.visible, "Sin radar con la cámara de espectador")


func test_radar_hides_in_overview() -> void:
	sandbox._show_overview()
	await wait_process_frames(2)
	assert_false(radar.visible, "Sin radar en la vista general tras escapar")
