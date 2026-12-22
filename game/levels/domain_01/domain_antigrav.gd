class_name DomainAntigrav
extends RefCounted
## Secciones antigravedad del Dominio 1 (2026-12-22): dos por sala, cada una con su botón.
## Datos de geometría en coordenadas locales de sala (u = derecha mirando desde el hub,
## d = metros desde la entrada), como las demás tablas del greybox. La altura de la caja y
## los tiempos son balance (`antigrav.*`). Ficha: docs/dominios/01_penal_altiplano.md.

const ROOT_NAME := "Antigrav"
## Por sala: id, rect = [u0, u1, d0, d1] de la sección, button = (u, d) de su placa y,
## si no están a ras del suelo de la sala, base = cota del piso sobre el que se apoyan.
## Las placas de las «A» quedan a 29–31 m de la cara a la que se salta desde el suelo
## (24 m desde +3): a cualquier velocidad punta (21–28.5 m/s), pisar y saltar enseguida
## pasa de +6 m antes de la cara y baja de +6 m ya encima del mirador.
## «A» pega a una estructura elevada (supersalto al nivel +3 o +6); «B» es un corredor de vuelo.
const SECTIONS := {
	1: [
		# Bolsillo frente al mirador noroeste: del suelo a la pasarela norte o al mirador.
		{"id": "A", "rect": [-29.0, -7.0, 172.0, 204.0], "button": Vector2(-18, 175)},
		# Calle central del campo de pilares: vuelo de la entrada a la plataforma central.
		{"id": "B", "rect": [-4.5, 4.5, 14.0, 84.0], "button": Vector2(0, 17)},
	],
	2: [
		# Esquina sureste del anillo, por fuera: del suelo al mirador de +6 m.
		{"id": "A", "rect": [46.0, 62.0, 15.0, 50.0], "button": Vector2(54, 19)},
		# Hueco del anillo de lado a lado: de una pasarela a la otra sin tocar el suelo.
		{"id": "B", "rect": [-48.0, 48.0, 83.0, 93.0], "button": Vector2(0, 88)},
	],
	3: [
		# Sobre la plataforma este, al desembarcar de la rampa de la galería: de +3 al
		# mirador este (+6) sin rodear hasta su rampa.
		{"id": "A", "rect": [55.0, 84.0, 86.0, 99.0], "button": Vector2(60, 92.5), "base": 3.0},
		# Cruce de la galería entre las dos plataformas, por encima de la calle central.
		{"id": "B", "rect": [-46.0, 46.0, 143.5, 150.5], "button": Vector2(0, 147)},
	],
	4: [
		# Cara sur de la torre central y su franja oeste: del patio suroeste a la torre o,
		# por encima de ella, al patio noroeste (el único paso aéreo sobre la cruz de muros).
		{"id": "A", "rect": [-12.0, -4.5, 58.0, 120.0], "button": Vector2(-8.25, 61)},
		# Portón este: vuelo del patio sureste al noreste a través del portón.
		{"id": "B", "rect": [86.0, 98.0, 56.0, 144.0], "button": Vector2(92, 59)},
	],
}


## Construye las secciones y botones de una sala como hijos de `greybox/Antigrav`.
static func build_room(greybox: PenalAltiplanoGreybox, gate: int) -> void:
	var root: Node3D = greybox.get_node_or_null(ROOT_NAME)
	if root == null:
		root = Node3D.new()
		root.name = ROOT_NAME
		greybox.add_child(root)
	var axis: Vector3 = greybox.GATES[gate]
	for section: Dictionary in SECTIONS.get(gate, []):
		var rect: Array = section.rect
		var center: Vector2 = greybox.room_point((rect[0] + rect[1]) * 0.5,
				(rect[2] + rect[3]) * 0.5, gate)
		var across: float = rect[1] - rect[0]
		var along: float = rect[3] - rect[2]
		var base: float = section.get("base", 0.0)
		# La caja llega hasta `antigrav.ceiling_m` sobre el suelo de la sala, no sobre su base.
		var height: float = Balance.get_f("antigrav.ceiling_m") - base
		var zone := AntigravZone.new()
		zone.name = "Zone%d%s" % [gate, section.id]
		zone.size = (Vector3(along, height, across) if absf(axis.x) > 0.5
				else Vector3(across, height, along))
		zone.position = Vector3(center.x, base, center.y)
		root.add_child(zone)
		var spot: Vector2 = greybox.room_point(section.button.x, section.button.y, gate)
		var button := ZoneButton.new()
		button.name = "Button%d%s" % [gate, section.id]
		button.zone = zone
		button.position = Vector3(spot.x, base, spot.y)
		root.add_child(button)
