class_name RunnerMotor
extends Node
## Golpe contra el suelo o un muro, con la velocidad (m/s) que se perdió en él.
signal bumped(speed: float)
## CharacterBody3D conserva la colisión; cuatro sondas suavizan la pose visual.

var jump_cooldown: float = 0.0
## Planeo: con el salto mantenido en caída, cae lento y gira mejor durante `glide.max_s`.
var gliding: bool = false
var glide_left: float = 0.0
## Velocidad justo antes de mover (el choque la recorta): la barrera mide el golpe con ella.
var impact_velocity := Vector3.ZERO
var _wall_contact: bool = false


func reset() -> void:
	jump_cooldown = 0.0
	gliding = false
	glide_left = 0.0
	impact_velocity = Vector3.ZERO
	_wall_contact = false


func step(body: Runner, frame: InputFrame, delta: float) -> void:
	jump_cooldown = maxf(0.0, jump_cooldown - delta)
	var grounded: bool = body.is_on_floor()
	if grounded:
		glide_left = Balance.get_f("movement.glide.max_s")
	gliding = not grounded and frame.glide and body.velocity.y < 0.0 and glide_left > 0.0
	if gliding:
		glide_left = maxf(0.0, glide_left - delta)
	var control: float = 1.0 if grounded else Balance.get_f("movement.air_control")
	if gliding:
		control = Balance.get_f("movement.glide.air_control")
	var turn: float = deg_to_rad(body.stats.turn_rate_deg_s) * frame.steering * control
	body.rotate_y(-turn * delta)
	var normal: Vector3 = ground_normal(grounded, body.get_floor_normal())
	var forward: Vector3 = (-body.global_basis.z).slide(normal).normalized()
	var right: Vector3 = forward.cross(normal).normalized()
	var speed: float = body.velocity.dot(forward)
	var lateral: float = body.velocity.dot(right)
	var acceleration: float = body.stats.max_speed_mps / body.stats.accel_time_s
	# Embestida: el impulso sube el tope de velocidad y fallarla lo baja un rato.
	var top_speed: float = body.stats.max_speed_mps * body.status.speed_scale()
	var target: float = frame.throttle * top_speed
	var rate: float = acceleration * control
	if frame.brake > 0.0:
		target = 0.0
		rate *= Balance.get_f("movement.brake_mult") * frame.brake
	elif frame.throttle <= 0.0:
		rate *= Balance.get_f("movement.coast_mult")
	# Aturdido (látigo iónico) conserva el impulso: ni acelera ni frena.
	if not body.status.is_stunned():
		speed = move_toward(speed, target, rate * delta)
	if body.status.is_dashing():
		speed = top_speed
	elif body.status.slow_left > 0.0:
		speed = minf(speed, top_speed)
	lateral *= exp(-body.stats.lateral_grip * Balance.get_f("movement.grip_damping") * control * delta)
	var planar: Vector3 = forward * speed + right * lateral
	body.velocity.x = planar.x
	body.velocity.z = planar.z
	var base_gravity: float = Balance.get_f("movement.gravity_mps2")
	# Sección antigravedad activa: cae más lento; el impulso del salto no cambia (supersalto).
	var antigrav: float = AntigravZone.gravity_scale_at(body.global_position)
	var gravity: float = base_gravity * antigrav
	if grounded:
		body.velocity.y = planar.y
	if grounded and frame.jump and jump_cooldown <= 0.0:
		# Corrección de medio paso para que el integrador discreto llegue al apogeo.
		body.velocity.y = sqrt(2.0 * base_gravity * Balance.get_f("movement.jump_apex_m"))
		body.velocity.y += gravity * delta * 0.5
		jump_cooldown = Balance.get_f("movement.jump_cooldown_s")
	if gliding:
		var fall_limit: float = -Balance.get_f("movement.glide.max_fall_mps")
		if antigrav < 1.0:
			fall_limit *= Balance.get_f("antigrav.glide_fall_mult")
		if body.velocity.y < fall_limit:
			# Abre el planeo: frena una caída rápida sin tirón.
			body.velocity.y = move_toward(body.velocity.y, fall_limit, gravity * delta)
		else:
			var glide_gravity: float = gravity * Balance.get_f("movement.glide.gravity_mult")
			body.velocity.y = maxf(body.velocity.y - glide_gravity * delta, fall_limit)
	else:
		# Se cae más rápido de lo que se sube: el salto llega igual de alto y no flota. En una
		# sección antigravedad, no: ahí flotar es lo que se compra.
		if not grounded and body.velocity.y < 0.0 and antigrav >= 1.0:
			gravity *= Balance.get_f("movement.fall_gravity_mult")
		body.velocity.y -= gravity * delta
	impact_velocity = body.velocity
	body.move_and_slide()
	var touching_wall: bool = body.is_on_wall()
	if not grounded and body.is_on_floor():
		bumped.emit(-impact_velocity.y)
	if touching_wall and not _wall_contact:
		bumped.emit(absf(impact_velocity.dot(body.get_wall_normal())))
		var retained: float = 1.0 - Balance.get_f("movement.wall_hit_speed_loss")
		body.velocity.x *= retained
		body.velocity.z *= retained
	_wall_contact = touching_wall
	_update_ground_pose(body, delta)


## Normal del suelo para orientar la marcha; en el aire, la vertical. Godot puede dar
## `is_on_floor()` con la normal a cero durante un fotograma (visto en el borde de una
## rampa a 24 m/s): entonces vale también la vertical. Con la normal a cero `slide()` da
## error y devuelve cero (comprobado en el binario de editor), y el Runner se quedaba
## sin velocidad horizontal ese fotograma.
static func ground_normal(grounded: bool, floor_normal: Vector3) -> Vector3:
	if not grounded or floor_normal.is_zero_approx():
		return Vector3.UP
	return floor_normal


func _update_ground_pose(body: Runner, delta: float) -> void:
	var normal := Vector3.ZERO
	var hits: int = 0
	for ray: RayCast3D in body.get_node("GroundRays").get_children():
		ray.force_raycast_update()
		if ray.is_colliding():
			normal += ray.get_collision_normal()
			hits += 1
	var target := Basis.IDENTITY
	if hits > 0:
		normal = body.global_basis.inverse() * normal.normalized()
		var forward: Vector3 = Vector3.FORWARD.slide(normal).normalized()
		target = Basis(forward.cross(normal), normal, -forward).orthonormalized()
	var weight: float = 1.0 - exp(-Balance.get_f("movement.pose_response") * delta)
	body.model.basis = body.model.basis.slerp(target, weight).orthonormalized()
