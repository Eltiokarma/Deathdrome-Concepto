extends GutTest
## Ruido de combate (CombatHeat): focos con posición, calor y enfriamiento, y la elección
## del foco más conveniente por calor y longitud de ruta.

var heat: CombatHeat


func before_each() -> void:
	heat = CombatHeat.new()


func test_nearby_events_merge_into_one_focus_that_moves_toward_them() -> void:
	var radius: float = Balance.get_f("ai.heat.merge_radius_m")
	heat.add(Vector3.ZERO, 30.0)
	heat.add(Vector3(radius * 0.5, 0, 0), 10.0)
	var foci: Array[Dictionary] = heat.foci()
	assert_eq(foci.size(), 1, "Dentro del radio es la misma pelea")
	assert_almost_eq(float(foci[0].heat), 40.0, 0.001)
	assert_almost_eq(foci[0].position.x, radius * 0.5 * 0.25, 0.001, "Se desplaza según el peso")
	heat.add(Vector3(radius * 3.0, 0, 0), 12.0)
	assert_eq(heat.foci().size(), 2, "Lejos es otra pelea")


func test_heat_halves_every_half_life_and_quiet_fights_are_forgotten() -> void:
	var half_life: float = Balance.get_f("ai.heat.half_life_s")
	var audible: float = Balance.get_f("ai.heat.min_heat")
	heat.add(Vector3.ZERO, audible * 4.0)
	heat.tick(half_life)
	assert_almost_eq(float(heat.foci()[0].heat), audible * 2.0, 0.01)
	heat.tick(half_life * 1.5)
	assert_eq(heat.foci().size(), 0, "Por debajo del mínimo ya no se oye")
	heat.add(Vector3.ZERO, audible * 0.6)
	assert_eq(heat.foci().size(), 1, "Pero aún suma con lo que quedaba")
	heat.tick(half_life * 10.0)
	heat.add(Vector3.ZERO, audible * 0.6)
	assert_eq(heat.foci().size(), 0, "Una pelea apagada se olvida del todo")


func test_invalid_events_are_ignored_and_clear_empties_the_register() -> void:
	heat.add(Vector3.ZERO, 0.0)
	heat.add(Vector3.ZERO, -5.0)
	heat.add(Vector3.ZERO, NAN)
	heat.add(Vector3(INF, 0, 0), 50.0)
	heat.tick(-1.0)
	assert_eq(heat.foci().size(), 0)
	heat.add(Vector3.ZERO, 50.0)
	heat.clear()
	assert_eq(heat.foci().size(), 0)


func test_foci_returns_copies() -> void:
	heat.add(Vector3.ZERO, 50.0)
	heat.foci()[0].heat = 0.0
	assert_almost_eq(float(heat.foci()[0].heat), 50.0, 0.001)


func test_choose_prefers_heat_over_route_length_and_skips_unreachable() -> void:
	var bias: float = Balance.get_f("ai.heat.distance_bias_m")
	var foci: Array[Dictionary] = [
		{"position": Vector3.ZERO, "heat": 20.0},
		{"position": Vector3.ONE, "heat": 60.0},
		{"position": Vector3.UP, "heat": 500.0},
	]
	var near: Array[float] = [bias, bias * 2.0, INF]
	assert_eq(CombatHeat.choose(foci, near), 1, "Más calor compensa algo más de ruta")
	var far: Array[float] = [bias, bias * 9.0, INF]
	assert_eq(CombatHeat.choose(foci, far), 0, "Demasiado lejos, gana la pelea cercana")
	var none: Array[float] = [INF, INF, INF]
	assert_eq(CombatHeat.choose(foci, none), -1, "Sin ruta a ninguna, no elige")
	var empty: Array[Dictionary] = []
	assert_eq(CombatHeat.choose(empty, none), -1)
