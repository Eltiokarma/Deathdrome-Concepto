extends GutTest
## Un solo eco para los sonidos sueltos del mundo, distinto según la zona (RoomEcho).

const STEP := 1.0 / 60.0
const AREA := AmbienceSynth.Area
const INSIDE: Array[int] = [AREA.HUB, AREA.INTAKE, AREA.WORKSHOP, AREA.GALLERY]
const OUTSIDE: Array[int] = [
	AREA.WATCH_YARD, AREA.COURT, AREA.WATER_TANK, AREA.CHIMNEY, AREA.TERRACES,
]

var director: AudioDirector


func before_each() -> void:
	director = add_child_autofree(AudioDirector.new())
	director.set_process(false)


func test_every_zone_has_a_room_and_roofs_ring_longer() -> void:
	assert_eq(RoomEcho.ROOMS.size(), AREA.size())
	assert_eq(INSIDE.size() + OUTSIDE.size(), AREA.size())
	for inside: int in INSIDE:
		for outside: int in OUTSIDE:
			assert_gt(RoomEcho.ROOMS[inside].x, RoomEcho.ROOMS[outside].x + 0.15, "Cola más larga")
			assert_gt(RoomEcho.ROOMS[inside].z, RoomEcho.ROOMS[outside].z * 2.0, "Y más presente")


func test_only_loose_world_sounds_go_through_the_room() -> void:
	assert_eq(director.play_at(&"explosion", Vector3.ZERO).bus, RoomEcho.BUS)
	assert_eq(director.play_impact(ImpactSynth.Surface.METAL, 1.0, Vector3.ZERO, true).bus,
			RoomEcho.BUS)
	assert_eq(director.play_ui(&"pickup").bus, AudioDirector.BUS_UI, "Los botones no")
	assert_eq(director.play_ui(&"purge_siren", AudioDirector.BUS_WARNINGS).bus,
			AudioDirector.BUS_WARNINGS, "Los avisos no")
	var room: int = AudioServer.get_bus_index(RoomEcho.BUS)
	assert_eq(AudioServer.get_bus_send(room), AudioDirector.BUS_SFX, "Obedece a su volumen")
	assert_gt(room, AudioServer.get_bus_index(AudioDirector.BUS_SFX), "Godot mezcla hacia atrás")
	assert_eq(AudioServer.get_bus_effect_count(room), 1, "Un solo eco para todos")


func test_crossing_a_door_changes_the_room_little_by_little() -> void:
	var echo := RoomEcho.new()
	for _frame: int in range(240):
		echo.tick(AREA.COURT, STEP)
	assert_almost_eq(echo.room.x, RoomEcho.ROOMS[AREA.COURT].x, 0.01)
	for _frame: int in range(240):
		var before: Vector3 = echo.room
		echo.tick(AREA.WORKSHOP, STEP)
		assert_lt(absf(echo.room.x - before.x), 0.04, "Sin salto de tamaño")
		assert_lt(absf(echo.room.z - before.z), 0.01, "Ni de cantidad")
	assert_almost_eq(echo.room.z, RoomEcho.ROOMS[AREA.WORKSHOP].z, 0.001)
	for _frame: int in range(240):
		echo.tick(-1, STEP)
	assert_almost_eq(echo.room.z, 0.0, 0.001, "Sin zona conocida, sin eco")
