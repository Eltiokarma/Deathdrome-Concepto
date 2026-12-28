class_name DomainPatios
extends RefCounted
## Los cuatro patios a cielo abierto (2026-12-25) que cierran la cruz del Dominio 1 en un
## anillo: uno en cada esquina, entre dos salas vecinas y pegado a sus muros laterales. El
## patio 4 + g une la sala g con la siguiente y está abierto solo si las dos lo están.
##
## Coordenadas locales con el eje de la sala g: u = −64…64 hacia la sala siguiente, d = 0…128
## hacia afuera. La puerta de la sala g queda en u = −64; la de la siguiente, en d = 0. Mismo
## formato de datos que las salas. Ficha: docs/dominios/01_penal_altiplano.md.

const FIRST := 5
const SIZE := 128.0
const HALF := SIZE / 2.0
## Hueco de cada puerta: de suelo a 8 m, para que en la sala 1 se pase también por la pasarela.
const DOOR_HEIGHT := 8.0
## Tramo [d0, d1] del muro lateral de cada sala donde se abre la puerta (los dos muros).
const DOORS := {1: [70.0, 86.0], 2: [72.0, 88.0], 3: [44.0, 60.0], 4: [70.0, 86.0]}
## Manchas de tierra del piso, en (u, d): las mismas que pinta `art/domain_01/patios.py`.
const EARTH := {
	5: [Rect2(-30, 28, 60, 72)],
	8: [Rect2(-44, 40, 30, 88), Rect2(-14, 40, 78, 36)],
}
const EARTH_TOP := 0.6
## Los dos primeros grupos de bloques de cada patio son sus antesalas: el deflector y las alas
## que alargan cada puerta. Cortan las rectas que de otro modo cruzarían dos salas.
const LAYOUTS := {
	# Cancha: se salta de campo a campo por encima del muro de media cancha.
	5: {
		"blocks": [
			[-45, -43, 98, 128, 0], [-64, -52, 104, 105, 0], [-64, -52, 121, 122, 0],
			[34, 64, 19, 21, 0], [40, 41, 0, 12, 0], [57, 58, 0, 12, 0],
			[-1, 1, 44, 84, 1.2], [-45, -44, 56, 72, 1.2], [45, 46, 56, 72, 1.2],
		],
		"ledges": [[-20, 44, 110, 128]],
		"ramps": [[-8, 101, Vector2(0, 1), 12], [32, 101, Vector2(0, 1), 12]],
		"decks": [], "slabs": [],
		"kickers": [[-17, 56, Vector2(1, 0), 10], [17, 72, Vector2(-1, 0), 10]],
		"pillars": [
			[-40, 34, 2], [30, 34, 2], [-30, 94, 2], [48, 94, 2], [0, 22, 2], [-12, 98, 2],
		],
		"reserves": {
			"T1": Vector3(0, 0, 36), "T2": Vector3(14, 0, 96), "M1": Vector3(-30, 0, 64),
			"M2": Vector3(30, 0, 60), "M3": Vector3(12, 3, 120), "M4": Vector3(-52, 0, 14),
			"H1": Vector3(36, 3, 120),
		},
	},
	# Tanque: se pasa por debajo del tanque y del acueducto.
	6: {
		"blocks": [
			[-45, -43, 100, 128, 0], [-64, -52, 106, 107, 0], [-64, -52, 123, 124, 0],
			[8, 38, 19, 21, 0], [14, 15, 0, 12, 0], [31, 32, 0, 12, 0],
			[-24, -23, 50, 66, 1.2], [23, 24, 62, 78, 1.2], [-22, -6, 32, 33, 1.2],
		],
		"ledges": [[-46, -34, 84, 104], [34, 46, 84, 104]],
		"ramps": [[-40, 75, Vector2(0, 1), 12], [40, 75, Vector2(0, 1), 12]],
		"decks": [], "slabs": [[-34, 34, 90, 98, 3]],
		"kickers": [[0, 108, Vector2(0, -1), 10]],
		"pillars": [
			[-10, 54, 1.5], [10, 54, 1.5], [-10, 74, 1.5], [10, 74, 1.5],
			[-36, 30, 2], [46, 40, 2], [-14, 116, 2], [26, 112, 2], [-24, 12, 2],
		],
		"reserves": {
			"T1": Vector3(-30, 0, 44), "T2": Vector3(30, 0, 50), "M1": Vector3(0, 0, 64),
			"M2": Vector3(-40, 3, 95), "M3": Vector3(40, 3, 95), "M4": Vector3(52, 0, 116),
			"H1": Vector3(-52, 0, 16),
		},
	},
	# Chimenea: una rotonda alrededor de la chimenea, con los hornos por fuera.
	7: {
		"blocks": [
			[-45, -43, 72, 102, 0], [-64, -52, 78, 79, 0], [-64, -52, 95, 96, 0],
			[34, 64, 19, 21, 0], [40, 41, 0, 12, 0], [57, 58, 0, 12, 0],
			[-7, 7, 57, 71, 0],
			[-40, -28, 24, 32, 0], [30, 42, 90, 98, 0],
			[-26, -25, 58, 70, 1.2], [25, 26, 58, 70, 1.2],
		],
		"ledges": [[-36, 4, 110, 128]],
		"ramps": [[-26, 101, Vector2(0, 1), 12], [13, 119, Vector2(-1, 0), 12]],
		"decks": [], "slabs": [],
		"kickers": [[-28, 84, Vector2(1, 0), 8], [40, 42, Vector2(-1, 0), 8]],
		"pillars": [[0, 26, 2], [0, 98, 2], [50, 60, 2], [26, 114, 2], [16, 12, 2]],
		"reserves": {
			"T1": Vector3(-16, 0, 40), "T2": Vector3(16, 0, 94), "M1": Vector3(36, 0, 66),
			"M2": Vector3(-38, 0, 58), "M3": Vector3(-14, 3, 120), "M4": Vector3(52, 0, 114),
			"H1": Vector3(-54, 0, 14),
		},
	},
	# Andenes: se sube por terrazas hasta la chullpa.
	8: {
		"blocks": [
			[-45, -43, 98, 128, 0], [-64, -52, 104, 105, 0], [-64, -52, 121, 122, 0],
			[34, 64, 19, 21, 0], [40, 41, 0, 12, 0], [57, 58, 0, 12, 0],
			[46, 56, 111, 121, 0],
			[-30, -14, 52, 53, 1.2], [6, 22, 40, 41, 1.2], [30, 46, 56, 57, 1.2],
		],
		"ledges": [[-14, 64, 86, 128]],
		"ramps": [
			[-4, 77, Vector2(0, 1), 12], [48, 77, Vector2(0, 1), 12],
			[-23, 112, Vector2(1, 0), 12], [11, 118, Vector2(1, 0), 12, 3],
		],
		"decks": [[20, 64, 104, 128]], "slabs": [],
		"kickers": [[20, 78, Vector2(0, 1), 8]],
		"pillars": [[-38, 76, 2], [-36, 30, 2], [8, 62, 2], [16, 16, 2], [-10, 26, 2]],
		"reserves": {
			"T1": Vector3(-20, 0, 66), "T2": Vector3(54, 0, 36), "M1": Vector3(26, 0, 68),
			"M2": Vector3(4, 3, 96), "M3": Vector3(34, 6, 116), "M4": Vector3(-52, 0, 14),
			"H1": Vector3(60, 6, 107),
		},
	},
}


## Sala que da el eje de un patio, y la siguiente del anillo.
static func rooms_of(patio: int) -> Array[int]:
	var base: int = patio - FIRST + 1
	return [base, base % LAYOUTS.size() + 1] as Array[int]


static func is_patio(area: int) -> bool:
	return LAYOUTS.has(area)


## Patio al que da un muro lateral de la sala: el derecho (`side` > 0) o el izquierdo.
static func beside(room: int, side: float) -> int:
	return FIRST + (room - 1 if side > 0.0 else (room + 2) % LAYOUTS.size())


## Distancia del centro del hub a las caras interiores del patio, igual en los dos ejes.
static func near(greybox: PenalAltiplanoGreybox) -> float:
	return greybox.room_half + PenalAltiplanoGreybox.WALL


## Pisa tierra o pasto: `point` cae en una mancha de EARTH y no está subido a nada.
static func on_earth(greybox: PenalAltiplanoGreybox, point: Vector3) -> bool:
	if point.y > EARTH_TOP:
		return false
	for patio: int in EARTH:
		var axis: Vector3 = PenalAltiplanoGreybox.area_axis(patio)
		var local := Vector2(point.dot(axis.cross(Vector3.UP)) - near(greybox) - HALF,
				point.dot(axis) - near(greybox))
		for patch: Rect2 in EARTH[patio]:
			if patch.has_point(local):
				return true
	return false


## Tramos de las dos puertas en coordenadas del patio: d en u = −64 y u en d = 0.
static func doors(greybox: PenalAltiplanoGreybox, patio: int) -> Array:
	var rooms: Array[int] = rooms_of(patio)
	var shift: float = greybox.corridor_end - near(greybox)
	var a: Array = DOORS[rooms[0]]
	var b: Array = DOORS[rooms[1]]
	return [[a[0] + shift, a[1] + shift], [b[0] + shift - HALF, b[1] + shift - HALF]]


static func contains(
	greybox: PenalAltiplanoGreybox, patio: int, point: Vector3, inset: float,
) -> bool:
	# El grueso del muro compartido, donde está la puerta, cuenta como patio.
	var start: float = greybox.room_half + inset
	var end: float = near(greybox) + SIZE
	for room: int in rooms_of(patio):
		var along: float = point.dot(PenalAltiplanoGreybox.GATES[room])
		if along <= start or along >= end:
			return false
	return true


## Muros, puertas e interior de un patio. El suelo que choca es el de todo el nivel.
static func build(greybox: PenalAltiplanoGreybox, patio: int) -> void:
	var root := Node3D.new()
	root.name = "Patio%d" % patio
	greybox.add_child(root)
	var wall: float = PenalAltiplanoGreybox.WALL
	var height: float = greybox.room_ceiling
	var outer: float = HALF + wall
	# Los muros laterales de las salas cierran el resto de los lados interiores.
	var shared: float = greybox.corridor_end - wall - near(greybox)
	greybox.local_box(root, "Floor", patio, [-outer, outer, -wall, SIZE + wall], 0.1, "floor",
			-0.1, false)
	var ceiling: StaticBody3D = greybox.local_box(root, "Ceiling", patio,
			[-outer, outer, -wall, SIZE + wall], 0.5, "ceiling", height)
	ceiling.add_to_group(&"greybox_ceiling")
	greybox.local_box(root, "WallFar", patio, [-outer, outer, SIZE, SIZE + wall], height, "wall")
	greybox.local_box(root, "WallRight", patio, [HALF, outer, -wall, SIZE], height, "wall")
	greybox.local_box(root, "WallNear", patio, [-HALF, shared - HALF, -wall, 0], height, "wall")
	greybox.local_box(root, "WallLeft", patio, [-outer, -HALF, -wall, shared], height, "wall")
	greybox.build_interior(root, patio, LAYOUTS[patio])


## Muro lateral de una sala partido por la puerta de su patio, con su dintel.
static func build_room_wall(
	greybox: PenalAltiplanoGreybox, room: Node3D, gate: int, side: float,
) -> void:
	var id: String = "WallRight" if side > 0.0 else "WallLeft"
	var inner: float = side * greybox.room_half
	var outer: float = side * near(greybox)
	var u: Array = [minf(inner, outer), maxf(inner, outer)]
	var door: Array = DOORS[gate]
	var height: float = greybox.room_ceiling
	greybox.local_box(room, id, gate, [u[0], u[1], 0, door[0]], height, "wall")
	greybox.local_box(room, id + "Far", gate, [u[0], u[1], door[1], 2.0 * greybox.room_half],
			height, "wall")
	greybox.local_box(room, id + "Lintel", gate, [u[0], u[1], door[0], door[1]],
			height - DOOR_HEIGHT, "wall", DOOR_HEIGHT)
	var patio: int = beside(gate, side)
	var slab: StaticBody3D = greybox.local_box(greybox, "PatioGate%d_%d" % [patio, gate], gate,
			[u[0], u[1], door[0], door[1]], DOOR_HEIGHT, "closed")
	slab.get_child(1).name = "Collision"
	slab.add_to_group(&"greybox_gate")
