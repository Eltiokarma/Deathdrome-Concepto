class_name DrainProjectile
extends Node3D
## PUR-046: proyectil del drenador. Vuela recto a `weapons.drainer.speed_mps` hasta agotar
## `range_m`; no persigue ni explota. Al tocar a un rival le deja el drenaje encima
## (`RunnerStatus.drain`): daño por segundo, barrera vacía y regeneración bloqueada.

const RADIUS_M := 0.3
const TINT := Color(0.6, 1.0, 0.2)

var direction: Vector3 = Vector3.FORWARD
## Metros que le quedan por recorrer.
var remaining_m: float = 0.0
var _shooter: WeakRef
var _shooter_life: int = -1
var _spent: bool = false


func _ready() -> void:
	add_to_group("weapon_projectiles")
	var mesh := MeshInstance3D.new()
	var body := SphereMesh.new()
	body.radius = RADIUS_M
	body.height = RADIUS_M * 2.0
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = TINT
	body.material = material
	mesh.mesh = body
	add_child(mesh)


## Rumbo de salida: recto, o adelantado hacia el rival que haya dentro del cono de ayuda
## (`aim_half_angle_deg`), apuntando a donde estará cuando llegue el proyectil.
static func aim(shooter: Runner) -> Vector3:
	var forward: Vector3 = -shooter.global_basis.z
	var victim: Runner = IonWhip.pick(shooter, Balance.get_f("weapons.drainer.range_m"),
			Balance.get_f("weapons.drainer.aim_half_angle_deg"))
	if victim == null:
		return forward
	var origin: Vector3 = shooter.laser.global_position
	var point: Vector3 = victim.get_node("CollisionShape3D").global_position
	var flight_s: float = origin.distance_to(point) / maxf(
			Balance.get_f("weapons.drainer.speed_mps"), 0.001)
	var heading: Vector3 = point + victim.velocity * flight_s - origin
	return forward if heading.is_zero_approx() else heading.normalized()


## Agregar al árbol y colocar en la boca del arma antes de llamar setup.
func setup(shooter: Runner, heading: Vector3) -> void:
	if not is_instance_valid(shooter) or not heading.is_finite() or heading.is_zero_approx():
		_finish()
		return
	_shooter = weakref(shooter)
	_shooter_life = shooter.health.life_id
	direction = heading.normalized()
	remaining_m = Balance.get_f("weapons.drainer.range_m")


func _physics_process(delta: float) -> void:
	tick(delta)


func tick(delta: float) -> void:
	if _spent or get_tree().paused or not is_finite(delta) or delta <= 0.0:
		return
	var shooter: Runner = _shooter.get_ref() as Runner if _shooter != null else null
	# Igual que el misil: sobrevive a la muerte de quien lo lanzó, no a su reaparición.
	if not is_instance_valid(shooter) or shooter.is_queued_for_deletion() or (
			shooter.health.life_id != _shooter_life):
		_finish()
		return
	var step_m: float = minf(Balance.get_f("weapons.drainer.speed_mps") * delta, remaining_m)
	if step_m <= 0.0:
		_finish()
		return
	var endpoint: Vector3 = global_position + direction * step_m
	var query := PhysicsRayQueryParameters3D.create(
			global_position, endpoint, 35, [shooter.get_rid()])
	query.hit_from_inside = true
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	remaining_m -= step_m
	if not hit.is_empty():
		global_position = hit.position
		_finish()
		var victim: Runner = hit.collider as Runner
		if victim != null and victim.is_in_group("runners"):
			victim.status.drain(shooter)
		return
	global_position = endpoint
	if remaining_m <= 0.0:
		_finish()


func _finish() -> void:
	if _spent:
		return
	_spent = true
	set_physics_process(false)
	remove_from_group("weapon_projectiles")
	hide()
	queue_free()
