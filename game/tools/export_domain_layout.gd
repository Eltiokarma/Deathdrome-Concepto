class_name DomainLayoutExport
extends Node
## Vuelca la planta del Dominio 1 a `art/domain_01/layout.json`, que lee Blender. Así el arte
## sale de las mismas cotas que las colisiones; `test_domain_art.gd` avisa si se desfasa.
##   godot --headless --path game res://tools/export_domain_layout.tscn

const OUT := "res://../art/domain_01/layout.json"


func _ready() -> void:
	var file: FileAccess = FileAccess.open(ProjectSettings.globalize_path(OUT), FileAccess.WRITE)
	file.store_string(to_json())
	file.close()
	get_tree().quit()


static func to_json() -> String:
	var kit := PenalAltiplanoGreybox
	var rooms: Dictionary = {}
	for gate: int in kit.GATES:
		var layout: Dictionary = kit.room_layout(gate).duplicate()
		layout["portals"] = kit.LINK_PORTALS[gate]
		rooms[str(gate)] = layout
	var patios: Dictionary = {}
	for patio: int in DomainPatios.LAYOUTS:
		patios[str(patio)] = kit.room_layout(patio)
	var data: Dictionary = {
		"patio": {"size": DomainPatios.SIZE, "door_height": DomainPatios.DOOR_HEIGHT},
		"patios": patios, "doors": DomainPatios.DOORS,
		"hub": {"radius": 60.0, "wall": kit.HUB_WALL, "ceiling": kit.HUB_CEILING,
			"oculus": kit.OCULUS_RADIUS, "podium_radius": kit.PODIUM_RADIUS,
			"podium_height": kit.PODIUM_HEIGHT, "ramp_width": kit.PODIUM_RAMP_WIDTH,
			"ramp_foot": kit.PODIUM_RAMP_FOOT},
		"corridor": {"length": 84.0, "width": kit.GATE_WIDTH, "height": kit.GATE_HEIGHT},
		"room": {"half": 108.0, "ceiling": kit.LARGE_ROOM_CEILING, "wall": kit.WALL,
			"ledge": kit.LARGE_LEDGE_HEIGHT, "deck": kit.LARGE_DECK_HEIGHT,
			"slab": kit.SLAB_THICKNESS, "ramp_run": kit.LARGE_RAMP_RUN,
			"kicker_run": kit.KICKER_RUN, "kicker_rise": kit.KICKER_RISE},
		"rooms": rooms,
	}
	return JSON.stringify(_plain(data), " ", true) + "\n"


static func _plain(value: Variant) -> Variant:
	if value is Vector2:
		return [value.x, value.y]
	if value is Vector3:
		return [value.x, value.y, value.z]
	if value is Array:
		return value.map(_plain)
	if value is Dictionary:
		var result: Dictionary = {}
		for key: Variant in value:
			result[str(key)] = _plain(value[key])
		return result
	return value
