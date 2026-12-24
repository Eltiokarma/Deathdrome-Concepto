extends SceneTree
## Partida completa del menú, de punta a punta y por guion: tres rondas reales del Dominio 1
## con HUD, arma al aparecer, cuota, portal, espera acelerada, fin de ronda, «Siguiente
## ronda» y resumen del Dominio. Las rondas las terminan los bots, sin atajos de cierre.
## Las bajas del jugador las pone el guion (daño directo) y el portal se cruza por
## teletransporte: comprueba las pantallas y el flujo, no el manejo ni el combate.
##
## Tarda unos 15 minutos y necesita pantalla (xvfb sirve). Desde la raíz del repositorio:
##   xvfb-run -a godot --path game --audio-driver Dummy --fixed-fps 60 \
##       --resolution 1280x720 -s ../scripts/dev/full_match_check.gd -- --out=/tmp/partida
## Escribe una captura por paso en `--out` (por defecto `user://full_match_check`), imprime
## cada comprobación y termina con «PROBLEMAS: n». No forma parte de `check_project.py`.
## Va fuera de `game/` porque un guion `-s` no puede nombrar las clases del proyecto.

const PLAYING := 3
const PURGE := 4
const RESULTS := 5

var out_dir: String = "user://full_match_check"
var sandbox: Node3D
var clock: Node
var runner: Node
var escaped: bool = false
var problems: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _shot(name: String) -> void:
	for i: int in range(3):
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("SHOT ", name)


func _check(ok: bool, text: String) -> void:
	print(("  ok  " if ok else "  FALLA  ") + text)
	if not ok:
		problems.append(text)


func _find(node: Node, script_end: String) -> Node:
	var script: Script = node.get_script()
	if script != null and script.resource_path.ends_with(script_end):
		return node
	for child: Node in node.get_children():
		var found: Node = _find(child, script_end)
		if found != null:
			return found
	return null


func _kills(count: int) -> void:
	var p: Vector2 = sandbox.greybox.room_point(0.0, 120.0)
	runner.global_position = Vector3(p.x, 0.1, p.y)
	runner.velocity = Vector3.ZERO
	for index: int in range(count):
		var prey: Node = sandbox.director.bots[index]
		var q: Vector2 = sandbox.greybox.room_point(12.0 + 8.0 * index, 120.0)
		prey.reset_at(Vector3(q.x, 0.1, q.y), 0.0)
		var hit: Object = load("res://core/damage_info.gd").new()
		hit.type = load("res://core/enums.gd").DamageType.BARRIER
		hit.source = runner
		hit.weapon_id = &"barrier"
		hit.amount = 9999.0
		prey.health.apply(hit)


func _wait_state(wanted: Array, max_frames: int) -> bool:
	for i: int in range(max_frames):
		if clock.state in wanted:
			return true
		await physics_frame
	return clock.state in wanted


func _press(action: String) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame


func _labels(node: Node, into: Array) -> void:
	if node is Label and node.is_visible_in_tree() and node.text != "":
		into.append(node.text)
	elif node is Button and node.is_visible_in_tree():
		into.append("[" + node.text + "]")
	for child: Node in node.get_children():
		_labels(child, into)


func _round(index: int) -> void:
	print("== RONDA ", index, " ==")
	_check(await _wait_state([PLAYING], 1200), "la ronda %d llega a jugarse" % index)
	_check(is_equal_approx(Engine.time_scale, 1.0) and Engine.physics_ticks_per_second == 60,
			"empieza a velocidad normal (escala %s, %d pasos)" % [
			Engine.time_scale, Engine.physics_ticks_per_second])
	for i: int in range(150):
		await physics_frame
	var hud: Node = _find(root, "ui/hud/player_hud.gd")
	_check(hud != null and hud.round_panel.visible and hud.vitals.visible and hud.slots.visible,
			"HUD del jugador a la vista")
	_check(runner.inventory.slots.size() >= 1,
			"sale armado: %s" % [runner.inventory.slots])
	_check(hud.round_panel.status_text() != "ESCAPASTE POR EL PORTAL",
			"el estado no arrastra el escape anterior: «%s»" % hud.round_panel.status_text())
	_check(clock.round_index == index, "es la ronda %d (dice %d)" % [index, clock.round_index])
	await _shot("r%d_1_inicio" % index)
	_kills(clock.quota)
	for i: int in range(20):
		await physics_frame
	_check(sandbox.progress.kills_for(runner) >= clock.quota,
			"cuota hecha: %d de %d" % [sandbox.progress.kills_for(runner), clock.quota])
	print("  estado del HUD: «", hud.round_panel.status_text(), "»")
	_check(hud.round_panel.status_text().begins_with("PORTAL ABIERTO"), "el HUD avisa del portal")
	await _shot("r%d_2_cuota" % index)
	escaped = false
	runner.global_position = sandbox.portal.global_position + Vector3(0, 0.2, 0)
	runner.velocity = Vector3.ZERO
	for i: int in range(900):
		if escaped:
			break
		await physics_frame
	_check(escaped, "escapa por el portal")
	for i: int in range(240):
		await physics_frame
		if sandbox.fast_forward.is_waiting() and Engine.time_scale > 1.5:
			break
	_check(sandbox.fast_forward.is_waiting() and is_equal_approx(Engine.time_scale, 4.0),
			"la espera corre a ×4 (escala %s, %d pasos)" % [
			Engine.time_scale, Engine.physics_ticks_per_second])
	for i: int in range(30):
		await process_frame
	_check(hud.round_panel.visible and not hud.vitals.visible,
			"en la espera queda el reloj y se va lo vital")
	_check(hud.round_panel.status_text() == "ESCAPASTE POR EL PORTAL",
			"el HUD dice que escapó: «%s»" % hud.round_panel.status_text())
	await _shot("r%d_3_espera" % index)
	var t0: int = Time.get_ticks_msec()
	var left: float = clock.seconds_left
	for i: int in range(40000):
		if sandbox.results.is_open():
			break
		await process_frame
	_check(sandbox.results.is_open(),
			"sale la pantalla de fin de ronda (%.0f s de ronda en %d s reales)" % [
			left, (Time.get_ticks_msec() - t0) / 1000])
	for i: int in range(10):
		await process_frame
	_check(is_equal_approx(Engine.time_scale, 1.0) and Engine.physics_ticks_per_second == 60,
			"la velocidad vuelve a la normal en los resultados (escala %s, %d pasos)" % [
			Engine.time_scale, Engine.physics_ticks_per_second])
	var texts: Array = []
	_labels(sandbox.results, texts)
	print("  pantalla: ", " | ".join(texts.slice(0, 16)))
	await _shot("r%d_4_resultados" % index)
	await _press("ui_accept")
	for i: int in range(30):
		await process_frame
	if index < 3 and sandbox.results.is_open():
		print("  (ui_accept no cerró la pantalla: uso flow.advance())")
		problems.append("ui_accept no avanzó tras la ronda %d" % index)
		sandbox.flow.advance()
		for i: int in range(10):
			await process_frame


func _run() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--out="):
			out_dir = argument.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	load("res://core/match_setup.gd").request(&"chikchi")
	change_scene_to_file("res://levels/domain_01/penal_altiplano_sandbox.tscn")
	while current_scene == null:
		await process_frame
	for i: int in range(6):
		await physics_frame
	sandbox = current_scene
	clock = sandbox.get_node("RoundManager")
	runner = sandbox.get_node("Runner")
	root.get_node("EventBus").runner_escaped.connect(
			func(who: Node, _left: float) -> void:
				if who == runner:
					escaped = true)
	for index: int in [1, 2, 3]:
		await _round(index)
	for i: int in range(30):
		await process_frame
	var texts: Array = []
	_labels(sandbox.results, texts)
	print("== DOMINIO ==")
	print("  pantalla: ", " | ".join(texts.slice(0, 24)))
	_check(sandbox.results.is_open(), "sale el resumen del Dominio")
	await _shot("4_dominio")
	print("PROBLEMAS: ", problems.size(), " ", problems)
	quit(1 if problems.size() > 0 else 0)
