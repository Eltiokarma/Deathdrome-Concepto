extends GutTest
## Despeje de las bocas de los portales de enlace: ningún pickup (arma u orbe de salud) ni
## placa de antigravedad a menos de `link_portals.pickup_clear_m` del centro de una boca,
## medido en planta. Quien va por un arma o a pisar una placa no debe aparecer en otra sala
## sin quererlo. Se comprueba sobre las tablas del nivel (coordenadas locales de sala: la
## distancia en planta es la misma que en el mundo), así que también vigila las reservas
## que se añadan después.

const Layout := preload("res://levels/domain_01/penal_altiplano_greybox.gd")
## Tiempo de reacción que la regla deja al Runner más torpe a velocidad punta.
const REACTION_S := 0.25


func test_no_pickup_stands_within_the_clear_radius_of_a_mouth() -> void:
	var checked: int = 0
	for gate: int in Layout.LINK_PORTALS:
		var pickups: Dictionary = _pickups(Layout.room_layout(gate).reserves)
		checked += pickups.size()
		for fault: String in _faults(gate, Layout.LINK_PORTALS[gate], pickups):
			fail_test(fault)
	assert_eq(Layout.LINK_PORTALS.size(), Layout.GATES.size(), "Las cuatro salas tienen portales")
	assert_gt(checked, 40, "Se midieron los pickups de las cuatro salas")
	gut.p("%d pickups a %.1f m o más de las %d bocas" % [
			checked, Balance.get_f("link_portals.pickup_clear_m"),
			Layout.LINK_PORTALS.size() * 2])


func test_no_antigrav_button_stands_within_the_clear_radius_of_a_mouth() -> void:
	var checked: int = 0
	for gate: int in Layout.LINK_PORTALS:
		var buttons: Dictionary = {}
		for section: Dictionary in DomainAntigrav.SECTIONS.get(gate, []):
			buttons["placa %s" % section.id] = section.button
		checked += buttons.size()
		for fault: String in _faults(gate, Layout.LINK_PORTALS[gate], buttons):
			fail_test(fault)
	assert_gt(checked, 0)


## La regla sale de lo que tarda un Runner en esquivar la boca después de coger el pickup:
## el más torpe a su velocidad punta necesita su distancia de frenado o de esquiva y, además,
## un cuarto de segundo para reaccionar.
func test_clear_radius_covers_reaction_and_dodge_of_every_runner() -> void:
	var clear: float = Balance.get_f("link_portals.pickup_clear_m")
	var mouth: float = Balance.get_f("link_portals.radius_m")
	# Desde que se coge el pickup (a Pickup.RADIUS_M de su centro) hasta el borde de la boca.
	var room: float = clear - mouth + Pickup.RADIUS_M
	for id: StringName in Balance.runner_ids():
		var stats: RunnerStats = Balance.runner(id)
		var speed: float = stats.max_speed_mps
		var brake: float = speed * stats.accel_time_s / (
				2.0 * Balance.get_f("movement.brake_mult"))
		# Girar a tope hasta salirse del radio de la boca más medio casco con holgura.
		var radius: float = speed / deg_to_rad(stats.turn_rate_deg_s)
		var aside: float = mouth + 1.0
		var dodge: float = radius * sin(acos(clampf(1.0 - aside / radius, -1.0, 1.0)))
		var needed: float = minf(brake, dodge) + speed * REACTION_S
		assert_gt(room, needed, "%s: %.1f m para reaccionar y esquivar o frenar" % [id, needed])


## El caso que motivó la regla: en la sala 2, M8 (−96, 180) y H2 (−96, 200) flanqueaban el
## portal hacia la sala 1 (−96, 187). La comprobación tiene que nombrar a los dos y al portal.
func test_rule_names_the_pickups_that_flanked_the_room_2_portal() -> void:
	var old: Dictionary = {
		"M8": Vector3(-96, 0, 180), "H2": Vector3(-96, 0, 200), "M9": Vector3(84, 0, 200),
		"T4": Vector3(-96, 0, 190),
	}
	var faults: Array[String] = _faults(
			2, {"next": Vector2(96, 187), "prev": Vector2(-96, 187)}, _pickups(old))
	assert_eq(faults.size(), 2, "Solo M8 y H2 incumplen; las torres no son pickups")
	assert_string_contains(faults[0], "M8")
	assert_string_contains(faults[0], "portal 2→1")
	assert_string_contains(faults[0], "7.0 m")
	assert_string_contains(faults[1], "H2")
	assert_string_contains(faults[1], "13.0 m")



## Reservas que se recogen (armas M y orbes de salud H) como posiciones locales (u, d).
func _pickups(reserves: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for id: String in reserves:
		if id.begins_with("T"):
			continue
		var spot: Vector3 = reserves[id]
		result[id] = Vector2(spot.x, spot.z)
	return result


## Una frase por cada marca de `spots` (id → posición local) demasiado cerca de una boca.
func _faults(gate: int, mouths: Dictionary, spots: Dictionary) -> Array[String]:
	var clear: float = Balance.get_f("link_portals.pickup_clear_m")
	var count: int = Layout.GATES.size()
	var targets: Dictionary = {"next": gate % count + 1, "prev": (gate + count - 2) % count + 1}
	var result: Array[String] = []
	for side: String in mouths:
		var mouth: Vector2 = mouths[side]
		for id: String in spots:
			var gap: float = mouth.distance_to(spots[id])
			if gap < clear:
				result.append("Sala %d: %s a %.1f m del portal %d→%d (mínimo %.1f m)" % [
						gate, id, gap, gate, targets[side], clear])
	return result
