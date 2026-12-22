extends GutTest
## Secciones antigravedad y botones (2026-12-22): gravedad reducida solo dentro y solo
## mientras dura, placa con tres estados, supersalto real y colocación libre en las cuatro salas.

const VEHICLE := preload("res://entities/runner/runner.tscn")
const ARENA := preload("res://levels/_test/test_arena.tscn")
const SANDBOX := preload("res://levels/domain_01/penal_altiplano_sandbox.tscn")
const Layout := preload("res://levels/domain_01/penal_altiplano_greybox.gd")
const STEP := 1.0 / 60.0
const START := Vector3(-20, 0.05, 20)
## Franja lateral del fondo reservada a los portales de enlace: |u| ≥ 80, d 145…209.
const LINK_STRIP_U := 80.0
const LINK_STRIP_D := Vector2(145.0, 209.0)
const PICKUP_CLEARANCE_M := 3.0
const TOWER_CLEARANCE_M := 3.0

var runner: Runner
var started: Array = []
var ended: Array = []


func before_each() -> void:
	started = []
	ended = []
	EventBus.antigrav_started.connect(_on_started)
	EventBus.antigrav_ended.connect(_on_ended)


func after_each() -> void:
	EventBus.antigrav_started.disconnect(_on_started)
	EventBus.antigrav_ended.disconnect(_on_ended)


func _on_started(zone: Node3D, trigger: Runner, seconds: float) -> void:
	started.append([zone, trigger, seconds])


func _on_ended(zone: Node3D) -> void:
	ended.append(zone)


func test_gravity_scale_only_inside_an_active_zone() -> void:
	var zone: AntigravZone = _zone(Vector3(10, 0, 0), Vector3(8, 6, 12))
	var mult: float = Balance.get_f("antigrav.gravity_mult")
	var inside := Vector3(10, 2, 3)
	assert_eq(AntigravZone.gravity_scale_at(inside), 1.0, "Apagada no cambia la gravedad")
	zone.activate(5.0)
	assert_almost_eq(AntigravZone.gravity_scale_at(inside), mult, 0.0001)
	assert_almost_eq(AntigravZone.gravity_scale_at(Vector3(10, 0, 0)), mult, 0.0001, "A ras")
	assert_eq(AntigravZone.gravity_scale_at(Vector3(15, 2, 3)), 1.0, "Fuera por un lado")
	assert_eq(AntigravZone.gravity_scale_at(Vector3(10, 2, 7)), 1.0, "Fuera por delante")
	assert_eq(AntigravZone.gravity_scale_at(Vector3(10, 6.5, 3)), 1.0, "Por encima de la caja")
	zone.tick(4.0)
	assert_true(zone.active)
	zone.tick(1.5)
	assert_false(zone.active, "Se apaga al terminar el plazo")
	assert_eq(AntigravZone.gravity_scale_at(inside), 1.0, "Al apagarse vuelve la gravedad")
	assert_eq(started.size(), 1, "Una señal al encender")
	assert_eq(ended, [zone], "Una señal al apagar")


func test_overlapping_zones_do_not_stack_and_freed_zones_release() -> void:
	var first: AntigravZone = _zone(Vector3.ZERO, Vector3(10, 6, 10))
	var second: AntigravZone = _zone(Vector3(4, 0, 0), Vector3(10, 6, 10))
	var mult: float = Balance.get_f("antigrav.gravity_mult")
	var shared := Vector3(2, 1, 0)
	first.activate(10.0)
	second.activate(10.0)
	assert_almost_eq(AntigravZone.gravity_scale_at(shared), mult, 0.0001, "No se acumulan")
	first.free()
	assert_almost_eq(AntigravZone.gravity_scale_at(shared), mult, 0.0001, "Queda la otra")
	assert_eq(AntigravZone.gravity_scale_at(Vector3(-3, 1, 0)), 1.0, "La liberada ya no actúa")
	second.get_parent().remove_child(second)
	assert_eq(AntigravZone.gravity_scale_at(shared), 1.0, "Fuera del árbol no actúa")
	second.free()
	assert_eq(AntigravZone.gravity_scale_at(shared), 1.0)


func test_button_presses_lasts_and_cools_down() -> void:
	add_child_autofree(ARENA.instantiate())
	runner = _runner(START)
	await wait_physics_frames(12)
	var zone: AntigravZone = _zone(START + Vector3(0, -0.05, -8), Vector3(10, 6, 12))
	var button: ZoneButton = _button(zone, START + Vector3(0, -0.05, -3))
	var active_s: float = Balance.get_f("antigrav.active_s")
	var cooldown_s: float = Balance.get_f("antigrav.cooldown_s")
	button.tick(STEP)
	assert_eq(button.state, ZoneButton.State.READY, "Nadie encima: sigue lista")
	runner.global_position = button.global_position + Vector3(1.0, 3.0, 0)
	button.tick(STEP)
	assert_eq(button.state, ZoneButton.State.READY, "Pasar volando por encima no pulsa")
	runner.global_position = button.global_position + Vector3(1.0, 0.05, 0.5)
	button.tick(STEP)
	assert_eq(button.state, ZoneButton.State.ACTIVE, "Un Runner sobre la placa la pulsa")
	assert_true(zone.active)
	assert_almost_eq(zone.time_left, active_s, 0.001)
	assert_eq(started.size(), 1)
	assert_eq(started[0][1], runner, "La señal lleva a quien pulsó")
	assert_almost_eq(float(started[0][2]), active_s, 0.001)
	zone.tick(active_s - 0.5)
	button.tick(STEP)
	assert_eq(button.state, ZoneButton.State.ACTIVE, "Dura antigrav.active_s")
	zone.tick(0.6)
	button.tick(STEP)
	assert_eq(button.state, ZoneButton.State.COOLDOWN, "Al apagarse la sección, enfría")
	assert_false(zone.active)
	assert_false(button.press(runner), "En enfriamiento no se puede pulsar")
	button.tick(cooldown_s - 1.0)
	assert_eq(button.state, ZoneButton.State.COOLDOWN, "Con el Runner encima sigue enfriando")
	runner.global_position = START
	button.tick(1.5)
	assert_eq(button.state, ZoneButton.State.READY, "Tras antigrav.cooldown_s vuelve a estar lista")
	assert_false(zone.active)
	assert_eq(started.size(), 1, "Sin Runner encima no se enciende sola")


func test_destroyed_runner_does_not_press_and_round_intro_resets() -> void:
	add_child_autofree(ARENA.instantiate())
	runner = _runner(START)
	await wait_physics_frames(12)
	var zone: AntigravZone = _zone(START + Vector3(0, -0.05, -8), Vector3(10, 6, 12))
	var button: ZoneButton = _button(zone, START + Vector3(0, -0.05, 0))
	runner.health.destroyed = true
	button.tick(STEP)
	assert_eq(button.state, ZoneButton.State.READY, "Un Runner destruido no pulsa")
	runner.health.destroyed = false
	button.tick(STEP)
	assert_eq(button.state, ZoneButton.State.ACTIVE)
	EventBus.round_intro_started.emit(1, 2, 3)
	assert_false(zone.active, "La ronda nueva apaga la sección")
	assert_eq(button.state, ZoneButton.State.READY, "Y deja la placa lista")
	assert_eq(ended, [zone])


func test_super_jump_reaches_deck_height_only_inside_the_zone() -> void:
	add_child_autofree(ARENA.instantiate())
	runner = _runner(START)
	runner.set_physics_process(false)
	await _drive(InputFrame.new(), 12)
	var origin: float = runner.position.y
	var normal: Dictionary = await _jump_profile()
	assert_almost_eq(float(normal.peak) - origin, 2.5, 0.1, "Fuera de la sección: salto normal")
	var zone: AntigravZone = _zone(Vector3(START.x, origin, START.z),
			Vector3(12, Balance.get_f("antigrav.ceiling_m"), 12))
	await _drive(InputFrame.new(), 80)
	assert_almost_eq(runner.position.y, origin, 0.02, "Encender la sección no levanta al Runner")
	zone.activate(30.0)
	await _drive(InputFrame.new(), 30)
	assert_true(runner.is_on_floor(), "Dentro y sin saltar sigue pegado al suelo")
	assert_almost_eq(runner.position.y, origin, 0.02)
	var boosted: Dictionary = await _jump_profile()
	var apex: float = float(boosted.peak) - origin
	gut.p("Supersalto: apogeo %.2f m, %.2f s en el aire, %.2f s sobre +6 m" % [
		apex, boosted.air_s, boosted.above_deck_s])
	assert_gt(apex, Layout.LARGE_DECK_HEIGHT + 1.0, "Supera el mirador de +6 m con margen")
	assert_lt(apex, Layout.LARGE_ROOM_CEILING - 3.0, "Lejos del techo de 12 m")
	assert_gt(float(boosted.above_deck_s), 0.6, "Tiempo sobre +6 m para alcanzar el mirador")
	assert_true(runner.is_on_floor(), "Aterriza")
	zone.deactivate()
	var after: Dictionary = await _jump_profile()
	assert_almost_eq(float(after.peak) - origin, 2.5, 0.1, "Apagada: otra vez salto normal")


func test_zone_switching_off_mid_air_restores_gravity_without_a_jolt() -> void:
	add_child_autofree(ARENA.instantiate())
	runner = _runner(START)
	runner.set_physics_process(false)
	await _drive(InputFrame.new(), 12)
	var zone: AntigravZone = _zone(Vector3(START.x, runner.position.y, START.z),
			Vector3(12, 6, 12))
	zone.activate(30.0)
	var frame := InputFrame.new()
	frame.jump = true
	await _drive(frame, 1)
	frame.jump = false
	await _drive(frame, 20)
	var before: float = runner.velocity.y
	zone.deactivate()
	await _drive(frame, 1)
	var gravity: float = Balance.get_f("movement.gravity_mps2")
	assert_almost_eq(runner.velocity.y, before - gravity * STEP, 0.01,
			"Solo cambia la aceleración: la velocidad no da saltos")
	await _drive(frame, 90)
	assert_true(runner.is_on_floor())


func test_glide_falls_slower_inside_an_active_zone() -> void:
	add_child_autofree(ARENA.instantiate())
	runner = _runner(START)
	runner.set_physics_process(false)
	await _drive(InputFrame.new(), 12)
	var zone: AntigravZone = _zone(Vector3(START.x, runner.position.y, START.z),
			Vector3(12, 6, 12))
	zone.activate(30.0)
	runner.position.y += 5.0
	runner.velocity = Vector3.ZERO
	var frame := InputFrame.new()
	frame.glide = true
	var fastest: float = 0.0
	for i: int in 60:
		await _drive(frame, 1)
		fastest = minf(fastest, runner.velocity.y)
	var limit: float = (Balance.get_f("movement.glide.max_fall_mps")
			* Balance.get_f("antigrav.glide_fall_mult"))
	assert_true(runner.motor.gliding)
	assert_gt(fastest, -limit - 0.05, "Planeo dentro: caída limitada a la mitad")
	zone.deactivate()
	await _drive(frame, 40)
	assert_almost_eq(runner.velocity.y, -Balance.get_f("movement.glide.max_fall_mps"), 0.1,
			"Apagada: planeo normal")


func test_sections_sit_on_free_floor_in_the_four_rooms() -> void:
	var sandbox: Node3D = add_child_autofree(SANDBOX.instantiate())
	var greybox: PenalAltiplanoGreybox = sandbox.get_node("Greybox")
	await wait_physics_frames(3)
	var space: PhysicsDirectSpaceState3D = greybox.get_world_3d().direct_space_state
	var total: int = 0
	var rects: Array = []
	for gate: int in Layout.GATES:
		var sections: Array = DomainAntigrav.SECTIONS[gate]
		assert_eq(sections.size(), 2, "Sala %d: dos secciones" % gate)
		var layout: Dictionary = Layout.room_layout(gate)
		for section: Dictionary in sections:
			total += 1
			var tag: String = "Sala %d sección %s" % [gate, section.id]
			var rect: Array = section.rect
			var zone: AntigravZone = greybox.get_node("Antigrav/Zone%d%s" % [gate, section.id])
			var button: ZoneButton = greybox.get_node("Antigrav/Button%d%s" % [gate, section.id])
			assert_eq(button.zone, zone, tag + ": botón enlazado")
			assert_true(rect[0] > -108.0 and rect[1] < 108.0 and rect[2] > 10.0
					and rect[3] < 216.0, tag + ": dentro de la sala")
			assert_false(maxf(absf(rect[0]), absf(rect[1])) >= LINK_STRIP_U
					and rect[3] > LINK_STRIP_D.x and rect[2] < LINK_STRIP_D.y,
					tag + ": fuera de la franja de portales de enlace")
			var spot: Vector2 = section.button
			assert_true(spot.x > rect[0] and spot.x < rect[1] and spot.y > rect[2]
					and spot.y < rect[3], tag + ": botón dentro de su sección")
			assert_true(zone.contains(button.global_position + Vector3.UP), tag + ": mundo")
			var base: float = section.get("base", 0.0)
			assert_almost_eq(zone.global_position.y + zone.size.y,
					Balance.get_f("antigrav.ceiling_m"), 0.001, tag + ": techo de la caja")
			_assert_clear_of_layout(tag, rect, layout)
			for other: Array in rects:
				assert_false(other[0] == gate and _overlap(rect, other[1]), tag + ": sin solape")
			rects.append([gate, rect])
			# Placa sobre suelo libre: nada sólido encima y suelo a cota 0 alrededor.
			var shape := CylinderShape3D.new()
			shape.radius = Balance.get_f("antigrav.button_radius_m") + 1.0
			shape.height = 2.0
			var query := PhysicsShapeQueryParameters3D.new()
			query.shape = shape
			query.collision_mask = 1
			query.transform = Transform3D(Basis.IDENTITY,
					button.global_position + Vector3.UP * 1.2)
			assert_eq(space.intersect_shape(query).size(), 0, tag + ": placa despejada")
			for offset: Vector3 in [Vector3.ZERO, Vector3(3, 0, 0), Vector3(-3, 0, 0),
					Vector3(0, 0, 3), Vector3(0, 0, -3)]:
				assert_almost_eq(_ground(space, button.global_position + offset), base, 0.01,
						tag + ": suelo libre junto a la placa")
			# Dentro de la caja solo hay suelo o los niveles +3/+6 a los que lleva.
			var u: float = rect[0] + 1.0
			while u < rect[1]:
				var d: float = rect[2] + 1.0
				while d < rect[3]:
					var point: Vector2 = greybox.room_point(u, d, gate)
					var height: float = _ground(space, Vector3(point.x, 0, point.y))
					assert_true(is_equal_approx(height, base)
							or is_equal_approx(height, Layout.LARGE_LEDGE_HEIGHT),
							"%s: cota %.2f en (%.0f, %.0f)" % [tag, height, u, d])
					d += 3.0
				u += 3.0
	assert_eq(total, 8, "Ocho secciones en el dominio")
	assert_eq(get_tree().get_nodes_in_group("zone_buttons").size(), 8)


func test_real_super_jump_lands_on_the_deck_in_the_level() -> void:
	var sandbox: Node3D = add_child_autofree(SANDBOX.instantiate())
	var greybox: PenalAltiplanoGreybox = sandbox.get_node("Greybox")
	runner = sandbox.get_node("Runner")
	runner.controller = null
	await wait_physics_frames(3)
	# Sala 2, sección A: mirador sureste del anillo (u 48…60, d 50…62).
	var deck_face: float = 50.0
	var start: Vector2 = greybox.room_point(54, 2, 2)
	var axis: Vector3 = Layout.GATES[2]
	runner.reset_at(Vector3(start.x, 0.1, start.y), atan2(-axis.x, -axis.z))
	var button: ZoneButton = greybox.get_node("Antigrav/Button2A")
	var zone: AntigravZone = greybox.get_node("Antigrav/Zone2A")
	var frame := InputFrame.new()
	frame.throttle = 1.0
	runner.input_frame = frame
	var peak: float = 0.0
	var jumped: bool = false
	var on_deck: bool = false
	for i: int in 300:
		await wait_physics_frames(1)
		var along: float = runner.global_position.dot(axis) - greybox.corridor_end
		var speed: float = runner.velocity.dot(axis)
		frame = InputFrame.new()
		frame.throttle = 1.0
		# Salta cuando el tramo por encima de +6 m (0.67…1.45 s tras saltar) cae sobre el mirador.
		if not jumped and zone.active and along > deck_face - 1.2 * speed:
			jumped = true
			frame.jump = true
		elif jumped:
			frame.throttle = 0.0
			frame.brake = 1.0
		runner.input_frame = frame
		peak = maxf(peak, runner.global_position.y)
		on_deck = on_deck or (runner.is_on_floor()
				and absf(runner.global_position.y - Layout.LARGE_DECK_HEIGHT) < 0.05)
	assert_eq(button.state, ZoneButton.State.ACTIVE, "Pasar por la placa enciende la sección")
	assert_true(jumped, "Saltó dentro de la sección")
	assert_true(on_deck, "Del suelo al mirador de +6 m de un supersalto")
	assert_lt(peak, Layout.LARGE_ROOM_CEILING - 3.0, "Sin rozar el techo")
	gut.p("Supersalto al mirador sala 2: pico %.2f m, queda a %.2f m" % [
		peak, runner.global_position.y])


func test_player_gets_message_and_sound_exists() -> void:
	var messages := CenterMessages.new()
	add_child_autofree(messages)
	add_child_autofree(ARENA.instantiate())
	runner = _runner(START)
	messages.player = runner
	await wait_physics_frames(2)
	var zone: AntigravZone = _zone(START, Vector3(10, 6, 10))
	zone.activate(15.0, null)
	assert_eq(messages.message_text(), "", "Si pulsa otro, sin mensaje")
	zone.deactivate()
	zone.activate(15.0, runner)
	assert_eq(messages.message_text(), "ANTIGRAVEDAD · 15 s")
	assert_not_null(SfxSynth.stream(SfxSynth.ANTIGRAV_ON))
	assert_not_null(SfxSynth.stream(SfxSynth.ANTIGRAV_OFF))


func _assert_clear_of_layout(tag: String, rect: Array, layout: Dictionary) -> void:
	for id: String in layout.reserves:
		var reserve: Vector3 = layout.reserves[id]
		var margin: float = TOWER_CLEARANCE_M if id.begins_with("T") else PICKUP_CLEARANCE_M
		assert_false(_overlap(rect, [reserve.x - margin, reserve.x + margin,
				reserve.z - margin, reserve.z + margin]), "%s: lejos de %s" % [tag, id])
	for ramp: Array in layout.ramps:
		assert_false(_overlap(rect, _ramp_rect(ramp, Layout.LARGE_RAMP_RUN)),
				"%s: sin rampa dentro (%s)" % [tag, ramp])
	for kicker: Array in layout.get("kickers", []):
		assert_false(_overlap(rect, _ramp_rect(kicker, Layout.KICKER_RUN)),
				"%s: sin rampa de salto dentro" % tag)
	for block: Array in layout.blocks:
		assert_false(_overlap(rect, block.slice(0, 4)), "%s: sin muros dentro" % tag)
	for pillar: Array in layout.pillars:
		assert_false(_overlap(rect, [pillar[0] - pillar[2], pillar[0] + pillar[2],
				pillar[1] - pillar[2], pillar[1] + pillar[2]]), "%s: sin pilares dentro" % tag)


## Huella [u0, u1, d0, d1] de una rampa [u_pie, d_pie, dirección, ancho].
func _ramp_rect(ramp: Array, run: float) -> Array:
	var direction: Vector2 = ramp[2]
	var foot := Vector2(ramp[0], ramp[1])
	var top: Vector2 = foot + direction * run
	var half: Vector2 = Vector2(absf(direction.y), absf(direction.x)) * float(ramp[3]) * 0.5
	return [minf(foot.x, top.x) - half.x, maxf(foot.x, top.x) + half.x,
			minf(foot.y, top.y) - half.y, maxf(foot.y, top.y) + half.y]


func _overlap(a: Array, b: Array) -> bool:
	return a[0] < b[1] and b[0] < a[1] and a[2] < b[3] and b[2] < a[3]


func _ground(space: PhysicsDirectSpaceState3D, point: Vector3) -> float:
	var origin := Vector3(point.x, 5.5, point.z)
	var query := PhysicsRayQueryParameters3D.create(origin, origin + Vector3.DOWN * 10.0, 1)
	var hit: Dictionary = space.intersect_ray(query)
	return hit.get("position", Vector3(0, -100, 0)).y


func _zone(at: Vector3, box: Vector3) -> AntigravZone:
	var zone := AntigravZone.new()
	zone.size = box
	zone.position = at
	add_child_autofree(zone)
	zone.set_physics_process(false)
	return zone


func _button(zone: AntigravZone, at: Vector3) -> ZoneButton:
	var button := ZoneButton.new()
	button.zone = zone
	button.position = at
	add_child_autofree(button)
	button.set_physics_process(false)
	return button


func _runner(at: Vector3) -> Runner:
	var vehicle: Runner = VEHICLE.instantiate()
	vehicle.position = at
	add_child_autofree(vehicle)
	vehicle.controller = null
	return vehicle


## Salta una vez y mide pico, tiempo en el aire y tiempo por encima de +6 m.
func _jump_profile() -> Dictionary:
	var origin: float = runner.position.y
	var frame := InputFrame.new()
	frame.jump = true
	await _drive(frame, 1)
	frame.jump = false
	var result := {"peak": runner.position.y, "air_s": 0.0, "above_deck_s": 0.0}
	for i: int in 400:
		await _drive(frame, 1)
		result.peak = maxf(result.peak, runner.position.y)
		result.air_s += STEP
		if runner.position.y - origin > Layout.LARGE_DECK_HEIGHT:
			result.above_deck_s += STEP
		if runner.is_on_floor():
			break
	# Deja pasar el enfriamiento del salto antes de la medida siguiente.
	await _drive(InputFrame.new(), 80)
	return result


func _drive(frame: InputFrame, ticks: int) -> void:
	for i: int in ticks:
		runner.last_input = frame.sanitized()
		runner.motor.step(runner, runner.last_input, STEP)
		await wait_physics_frames(1)
