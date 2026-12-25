class_name ZoneButton
extends Node3D
## Placa de suelo que enciende una sección antigravedad cuando un Runner pasa por encima.
## Tres estados que se leen de lejos: LISTA (pulso suave), ACTIVA (color intenso y cuenta
## atrás) y ENFRIAMIENTO (apagada). Mide la pisada con geometría, como SafeZone: sin
## retraso de `body_entered` y sin depender de capas de colisión. Solo Runners vivos.

enum State { READY, ACTIVE, COOLDOWN }

const READY_COLOR := AntigravZone.COLOR
const ACTIVE_COLOR := Color(0.85, 0.8, 1.0)
const COOLDOWN_COLOR := Color(0.3, 0.26, 0.36)
const PULSE_HZ := 0.8
const PLATE_HEIGHT_M := 0.06
const BEACON_HEIGHT_M := 4.0
const BEACON_RADIUS_M := 0.18
const LABEL_Y_M := 4.6
## Más lejos el rótulo mide menos de 4 px; la baliza se ve igual.
const LABEL_RANGE_M := 90.0
## Alto de la pisada: quien pasa volando por encima no pulsa.
const PRESS_HEIGHT_M := 1.2
const READY_TEXT := "ANTIGRAV"
const ACTIVE_TEXT := "ANTIGRAV · %d"
const COOLDOWN_TEXT := "· %d ·"

var zone: AntigravZone
var state: State = State.READY
var cooldown_left: float = 0.0
var _age: float = 0.0
var _material := StandardMaterial3D.new()
var _beacon_material := StandardMaterial3D.new()
var _label := Label3D.new()


func _ready() -> void:
	add_to_group("zone_buttons")
	var radius: float = Balance.get_f("antigrav.button_radius_m")
	var plate := CylinderMesh.new()
	plate.top_radius = radius
	plate.bottom_radius = radius
	plate.height = PLATE_HEIGHT_M
	plate.radial_segments = 32
	plate.material = _material
	_material.emission_enabled = true
	var plate_mesh := MeshInstance3D.new()
	plate_mesh.mesh = plate
	plate_mesh.position.y = PLATE_HEIGHT_M * 0.5
	add_child(plate_mesh)
	var beacon := CylinderMesh.new()
	beacon.top_radius = BEACON_RADIUS_M
	beacon.bottom_radius = BEACON_RADIUS_M
	beacon.height = BEACON_HEIGHT_M
	beacon.radial_segments = 8
	beacon.material = _beacon_material
	_beacon_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_beacon_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var beacon_mesh := MeshInstance3D.new()
	beacon_mesh.mesh = beacon
	beacon_mesh.position.y = BEACON_HEIGHT_M * 0.5
	add_child(beacon_mesh)
	_label.position.y = LABEL_Y_M
	_label.font_size = 64
	_label.pixel_size = 0.015
	_label.outline_size = 12
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.visibility_range_end = LABEL_RANGE_M
	add_child(_label)
	EventBus.round_intro_started.connect(_on_round_intro)
	_update_visual()


func _physics_process(delta: float) -> void:
	tick(delta)


## Avanza estados y mira si algún Runner pisa la placa. Público para las pruebas.
func tick(delta: float) -> void:
	if get_tree().paused or not is_finite(delta) or delta <= 0.0:
		return
	_age += delta
	if state == State.ACTIVE and (not is_instance_valid(zone) or not zone.active):
		state = State.COOLDOWN
		cooldown_left = Balance.get_f("antigrav.cooldown_s")
	elif state == State.COOLDOWN:
		cooldown_left = maxf(0.0, cooldown_left - delta)
		if cooldown_left == 0.0:
			state = State.READY
	if state == State.READY:
		var presser: Runner = _runner_on_plate()
		if presser != null:
			press(presser)
	_update_visual()


## Pulsa la placa si está lista. Devuelve si encendió la sección.
func press(presser: Runner = null) -> bool:
	if state != State.READY or not is_instance_valid(zone):
		return false
	state = State.ACTIVE
	zone.activate(Balance.get_f("antigrav.active_s"), presser)
	_update_visual()
	return true


func is_pressed_by(runner: Runner) -> bool:
	if not is_instance_valid(runner) or runner.health == null or runner.health.destroyed:
		return false
	var offset: Vector3 = to_local(runner.global_position)
	var radius: float = Balance.get_f("antigrav.button_radius_m")
	return (Vector2(offset.x, offset.z).length_squared() <= radius * radius
			and absf(offset.y) <= PRESS_HEIGHT_M)


func _runner_on_plate() -> Runner:
	for node: Node in get_tree().get_nodes_in_group("runners"):
		var runner := node as Runner
		if is_pressed_by(runner):
			return runner
	return null


func _on_round_intro(_domain: int, _round: int, _quota: int) -> void:
	state = State.READY
	cooldown_left = 0.0
	_update_visual()


func _update_visual() -> void:
	var color: Color = READY_COLOR
	var glow: float = 0.5 + 0.35 * sin(_age * TAU * PULSE_HZ)
	var text: String = READY_TEXT
	if state == State.ACTIVE:
		color = ACTIVE_COLOR
		glow = 1.6
		text = ACTIVE_TEXT % ceili(zone.time_left if is_instance_valid(zone) else 0.0)
	elif state == State.COOLDOWN:
		color = COOLDOWN_COLOR
		glow = 0.0
		text = COOLDOWN_TEXT % ceili(cooldown_left)
	_material.albedo_color = color
	_material.emission = color
	_material.emission_energy_multiplier = glow
	_beacon_material.albedo_color = Color(color, clampf(0.25 + 0.4 * glow, 0.15, 0.9))
	_label.text = text
	_label.modulate = color if state != State.COOLDOWN else Color(0.6, 0.55, 0.7)
