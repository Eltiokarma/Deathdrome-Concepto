extends GutTest
## PUR-060: el HUD del jugador sobre el Dominio 1. La interfaz del banco de pruebas (título,
## ayudas de teclas y etiqueta de depuración) solo desaparece en las partidas del menú.

const DOMAIN := preload("res://levels/domain_01/penal_altiplano_sandbox.tscn")


func before_each() -> void:
	MatchSetup.clear()


func after_each() -> void:
	MatchSetup.clear()


func test_menu_match_swaps_the_bench_ui_for_the_player_hud() -> void:
	MatchSetup.request(&"chikchi")
	var sandbox: Node3D = add_child_autofree(DOMAIN.instantiate())
	await wait_physics_frames(4)
	var match_hud: MatchHud = sandbox.get_node("MatchHud")
	assert_not_null(match_hud.player_hud, "La partida del menú crea el HUD del jugador")
	assert_false(sandbox.get_node("UI/Status").visible, "Sin etiqueta de depuración")
	assert_false(sandbox.get_node("UI/Title").visible)
	assert_false(sandbox.get_node("UI/Help").visible)
	assert_eq(match_hud.board.offset_top, MatchHud.MARGIN_PX, "El marcador sube al margen")
	var runner: Runner = sandbox.get_node("Runner")
	var player_hud: PlayerHud = match_hud.player_hud
	assert_eq(player_hud.player, runner)
	assert_eq(player_hud.vitals.integrity_max_text(),
			"/ %d" % roundi(Balance.runner(&"chikchi").max_integrity))
	player_hud.refresh()
	assert_true(player_hud.round_panel.visible, "Visible desde la presentación de la ronda")
	assert_eq(player_hud.round_panel.score_text(), "0", "Con puntaje de la ronda")
	assert_eq(player_hud.round_panel.kills_text(), "0 / %d" % sandbox.clock.quota)
	sandbox.get_node("Overview").make_current()
	player_hud.refresh()
	assert_false(player_hud.round_panel.visible, "Oculto en la vista general")
	await wait_process_frames(2)
	assert_false(sandbox.get_node("UI/Status").visible, "Y la etiqueta no vuelve sola")


func test_bench_without_menu_keeps_its_debug_label() -> void:
	var sandbox: Node3D = add_child_autofree(DOMAIN.instantiate())
	await wait_physics_frames(4)
	sandbox.start_round(1)
	await wait_process_frames(2)
	var match_hud: MatchHud = sandbox.get_node("MatchHud")
	assert_null(match_hud.player_hud, "El banco no lleva HUD del jugador")
	assert_null(match_hud.get_node_or_null("PlayerHud"))
	assert_true(sandbox.get_node("UI/Status").visible, "La etiqueta de depuración sigue")
	assert_true(sandbox.get_node("UI/Title").visible)
	assert_true(sandbox.get_node("UI/Help").visible)
	assert_string_contains(sandbox.get_node("UI/Status").text, "CUOTA 0 / ")
	assert_eq(match_hud.board.offset_top, MatchHud.TOP_PX, "El marcador, bajo el título")
