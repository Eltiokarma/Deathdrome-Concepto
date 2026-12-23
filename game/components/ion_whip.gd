class_name IonWhip
extends RefCounted
## PUR-047: látigo iónico. Rayo instantáneo de `weapons.ion_whip.range_m` que alcanza al
## rival más centrado dentro de su cono: le hace daño y lo aturde (sin dirección ni disparo,
## conserva el impulso). Tras un aturdimiento, el blanco es inmune a otro durante un rato.

const TINT := Color(0.3, 0.45, 1.0)


## Rival vivo más centrado dentro de `reach` metros y `half_angle_deg` grados, a la vista.
static func pick(runner: Runner, reach: float, half_angle_deg: float) -> Runner:
	var origin: Vector3 = runner.laser.global_position
	var forward: Vector3 = -runner.global_basis.z
	var best: Runner
	var best_angle: float = deg_to_rad(half_angle_deg)
	for candidate: Runner in runner.get_tree().get_nodes_in_group("runners"):
		if candidate == runner or candidate.health.destroyed or candidate.health.in_safe_zone:
			continue
		var point: Vector3 = candidate.get_node("CollisionShape3D").global_position
		var offset: Vector3 = point - origin
		var angle: float = forward.angle_to(offset)
		if offset.length() > reach or angle > best_angle:
			continue
		var query := PhysicsRayQueryParameters3D.create(origin, point, 35, [runner.get_rid()])
		var hit: Dictionary = runner.get_world_3d().direct_space_state.intersect_ray(query)
		if hit.get("collider") == candidate:
			best = candidate
			best_angle = angle
	return best


## Descarga el látigo. Devuelve el Runner alcanzado, o null si el rayo se pierde.
static func fire(runner: Runner) -> Runner:
	var reach: float = Balance.get_f("weapons.ion_whip.range_m")
	var victim: Runner = pick(runner, reach, Balance.get_f("weapons.ion_whip.aim_half_angle_deg"))
	var origin: Vector3 = runner.laser.global_position
	var tip: Vector3 = origin - runner.global_basis.z * reach
	if victim != null:
		tip = victim.get_node("CollisionShape3D").global_position
	var arc := IonArc.new()
	runner.get_parent().add_child(arc)
	arc.setup(origin, tip, TINT)
	if victim == null:
		return null
	var hit := DamageInfo.new()
	hit.type = Enums.DamageType.ION
	hit.amount = Balance.get_f("weapons.ion_whip.damage")
	hit.source = runner
	hit.weapon_id = &"ion_whip"
	hit.direction = tip - origin
	hit.position = tip
	# Sin daño (zona franca, coraza, escudo de aparición) tampoco hay aturdimiento.
	if victim.health.apply(hit) > 0.0 and not victim.health.destroyed:
		victim.status.stun(Balance.get_f("weapons.ion_whip.stun_s"),
				Balance.get_f("weapons.ion_whip.stun_immunity_s"))
	return victim
