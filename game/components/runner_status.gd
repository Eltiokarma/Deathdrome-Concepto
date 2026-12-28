class_name RunnerStatus
extends Node
## Estados temporales que dejan las secundarias. Embestida (PUR-045): impulso asistido de
## `weapons.ram.dash_s`; al tocar a un rival le hace daño, lo empuja según las masas y se
## cobra `self_damage`; si el impulso acaba sin tocar a nadie, el Runner queda lento.
## Látigo iónico (PUR-047): aturdimiento sin dirección ni disparo que conserva el impulso,
## seguido de un rato de inmunidad a otro aturdimiento. Drenador (PUR-046): daño por
## segundo en dosis de `weapons.drainer.tick_s`, barrera vacía y sin regenerar un rato.

const WAKE_COLOR := Color(1.0, 0.3, 0.8, 0.45)
const STUN_COLOR := Color(0.3, 0.45, 1.0)
const DRAIN_COLOR := Color(0.6, 1.0, 0.2)

var dash_left: float = 0.0
var slow_left: float = 0.0
var stun_left: float = 0.0
## Mientras no llegue a cero, otro látigo hace daño pero no aturde.
var stun_immune_left: float = 0.0
var drain_left: float = 0.0
## Mientras no llegue a cero, la barrera no regenera energía.
var barrier_block_left: float = 0.0
var _drain_pending: float = 0.0
var _drain_source: WeakRef
var _dash_target: WeakRef
var _dash_target_life: int = -1
var _wake: MeshInstance3D
var _stun_mark: StatusMark
var _drain_mark: StatusMark
@onready var runner: Runner = get_parent() as Runner


func reset() -> void:
	dash_left = 0.0
	slow_left = 0.0
	stun_left = 0.0
	stun_immune_left = 0.0
	drain_left = 0.0
	barrier_block_left = 0.0
	_drain_pending = 0.0
	_drain_source = null
	_dash_target = null
	_drop_wake()
	_stun_mark = _update_mark(_stun_mark, StatusMark.Kind.STUN, false, 0.0)
	_drain_mark = _update_mark(_drain_mark, StatusMark.Kind.DRAIN, false, 0.0)


func is_stunned() -> bool:
	return stun_left > 0.0


## Aturde `seconds` y deja inmune hasta `immunity` segundos después de recuperarse. Corta
## una embestida en curso. Devuelve false si el Runner era inmune o ya estaba destruido.
func stun(seconds: float, immunity: float) -> bool:
	if runner.health.destroyed or stun_immune_left > 0.0 or seconds <= 0.0:
		return false
	stun_left = seconds
	stun_immune_left = seconds + maxf(immunity, 0.0)
	_end_dash()
	var pulse := BlastPulse.new()
	runner.get_parent().add_child(pulse)
	pulse.global_position = runner.global_position
	pulse.setup(2.0, 1.6, STUN_COLOR)
	EventBus.runner_stunned.emit(runner, seconds)
	return true


## Deja el drenaje encima: daño por segundo atribuido a `source`, barrera vacía y bloqueada.
## Otro impacto reinicia la duración, sin acumular. False si no hace efecto.
func drain(source: Runner) -> bool:
	if runner.health.destroyed or runner.health.in_safe_zone:
		return false
	if is_instance_valid(source) and (source == runner or source.health.in_safe_zone):
		return false
	drain_left = Balance.get_f("weapons.drainer.duration_s")
	_drain_source = weakref(source) if is_instance_valid(source) else null
	if Balance.get_b("weapons.drainer.drains_barrier"):
		runner.barrier.energy = 0.0
		barrier_block_left = Balance.get_f("weapons.drainer.barrier_block_s")
	var pulse := BlastPulse.new()
	runner.get_parent().add_child(pulse)
	pulse.global_position = runner.global_position
	pulse.setup(2.0, 1.6, DRAIN_COLOR)
	EventBus.runner_drained.emit(runner, source)
	return true


func is_dashing() -> bool:
	return dash_left > 0.0


func tick(delta: float) -> void:
	if not is_finite(delta) or delta < 0.0:
		return
	slow_left = maxf(0.0, slow_left - delta)
	stun_left = maxf(0.0, stun_left - delta)
	stun_immune_left = maxf(0.0, stun_immune_left - delta)
	barrier_block_left = maxf(0.0, barrier_block_left - delta)
	_tick_drain(delta)
	_tick_threat()
	_stun_mark = _update_mark(_stun_mark, StatusMark.Kind.STUN, is_stunned(), delta)
	_drain_mark = _update_mark(_drain_mark, StatusMark.Kind.DRAIN, drain_left > 0.0, delta)


## Marca visible del estado sobre el Runner; null si no lo tiene encima.
func mark(kind: StatusMark.Kind) -> StatusMark:
	var found: StatusMark = _stun_mark if kind == StatusMark.Kind.STUN else _drain_mark
	return found if is_instance_valid(found) else null


## Factor sobre la velocidad máxima: impulso de embestida o lentitud por haberla fallado.
func speed_scale() -> float:
	if is_dashing():
		return Balance.get_f("weapons.ram.dash_speed_mult")
	return Balance.get_f("weapons.ram.miss_slow_mult") if slow_left > 0.0 else 1.0


## Arranca el impulso. Con blanco fijado, la dirección lo busca sola mientras siga vivo.
func start_dash(target: Runner) -> void:
	dash_left = Balance.get_f("weapons.ram.dash_s")
	slow_left = 0.0
	_dash_target = weakref(target) if is_instance_valid(target) else null
	_dash_target_life = target.health.life_id if is_instance_valid(target) else -1
	_drop_wake()
	if dash_left <= 0.0:
		return
	_raise_wake()


## La cuña crece mientras se fija al rival: el golpe se ve venir antes de salir.
func _tick_threat() -> void:
	if is_dashing():
		return
	var lock: MissileLock = runner.missile_lock
	if lock == null or lock.weapon_id != &"ram" or not is_instance_valid(lock.target):
		_drop_wake()
		return
	if not is_instance_valid(_wake):
		_raise_wake()
	_wake.scale = Vector3.ONE * lerpf(0.3, 0.8, lock.progress)


func _raise_wake() -> void:
	_wake = MeshInstance3D.new()
	var prism := PrismMesh.new()
	prism.size = Vector3(1.6, 2.4, 0.5)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = WAKE_COLOR
	prism.material = material
	_wake.mesh = prism
	# Cuña tumbada con la punta hacia delante: se ve venir la embestida.
	_wake.rotation.x = -PI / 2.0
	_wake.position = Vector3(0, 0.5, -1.6)
	runner.model.add_child(_wake)


## Órdenes que el estado deja pasar: aturdido no gira, no salta ni dispara; en el impulso
## va a fondo y gira solo hacia su blanco.
func shape_input(frame: InputFrame, delta: float) -> InputFrame:
	if is_stunned():
		frame.steering = 0.0
		frame.jump = false
		frame.glide = false
		frame.laser = false
		frame.secondary = false
		frame.barrier = false
		frame.cycle_secondary = 0
		return frame
	if not is_dashing():
		return frame
	frame.throttle = 1.0
	frame.brake = 0.0
	var target: Runner = _dash_victim()
	if target == null or delta <= 0.0:
		return frame
	var offset: Vector3 = (target.global_position - runner.global_position).slide(Vector3.UP)
	var forward: Vector3 = (-runner.global_basis.z).slide(Vector3.UP)
	if offset.is_zero_approx() or forward.is_zero_approx():
		return frame
	var angle: float = forward.signed_angle_to(offset, Vector3.UP)
	var reach: float = deg_to_rad(runner.stats.turn_rate_deg_s) * delta
	frame.steering = clampf(-angle / maxf(reach, 0.000001), -1.0, 1.0)
	return frame


## Tras moverse: el impulso termina al chocar con un rival (golpe) o al agotarse (fallo).
func after_move(delta: float) -> void:
	if not is_dashing() or not is_finite(delta) or delta < 0.0:
		return
	for index: int in range(runner.get_slide_collision_count()):
		var victim := runner.get_slide_collision(index).get_collider() as Runner
		if victim != null and victim != runner and not victim.health.destroyed:
			_ram(victim)
			return
	dash_left = maxf(0.0, dash_left - delta)
	if dash_left <= 0.0:
		_end_dash()
		slow_left = Balance.get_f("weapons.ram.miss_slow_s")


func _ram(victim: Runner) -> void:
	var heading: Vector3 = (-runner.global_basis.z).slide(Vector3.UP).normalized()
	_end_dash()
	var top: float = runner.stats.max_speed_mps
	var planar := Vector2(runner.velocity.x, runner.velocity.z).limit_length(top)
	runner.velocity = Vector3(planar.x, runner.velocity.y, planar.y)
	if victim.health.in_safe_zone or runner.health.in_safe_zone:
		return
	var hit := DamageInfo.new()
	hit.type = Enums.DamageType.RAM
	hit.amount = Balance.get_f("weapons.ram.damage")
	hit.source = runner
	hit.weapon_id = &"ram"
	hit.direction = heading
	hit.position = victim.global_position
	victim.health.apply(hit)
	# El empuje crece con la masa de quien embiste y mengua con la del embestido.
	victim.velocity += heading * Balance.get_f("weapons.ram.push_mps") * (
			runner.stats.mass / maxf(victim.stats.mass, 0.001))
	var pulse := BlastPulse.new()
	runner.get_parent().add_child(pulse)
	pulse.global_position = victim.global_position
	pulse.setup(2.5, 1.2, Color(WAKE_COLOR, 1.0))
	var recoil := DamageInfo.new()
	recoil.type = Enums.DamageType.RAM
	recoil.amount = Balance.get_f("weapons.ram.self_damage")
	recoil.source = runner
	recoil.weapon_id = &"ram"
	recoil.direction = -heading
	recoil.position = runner.global_position
	runner.health.apply(recoil)


func _tick_drain(delta: float) -> void:
	if drain_left <= 0.0:
		return
	var step: float = minf(delta, drain_left)
	drain_left -= step
	_drain_pending += step
	if _drain_pending < Balance.get_f("weapons.drainer.tick_s") and drain_left > 0.0:
		return
	var source: Runner = _drain_source.get_ref() as Runner if _drain_source != null else null
	var dose := DamageInfo.new()
	dose.type = Enums.DamageType.DRAIN
	dose.amount = Balance.get_f("weapons.drainer.damage_per_s") * _drain_pending
	dose.source = source if is_instance_valid(source) else null
	dose.weapon_id = &"drainer"
	dose.position = runner.global_position
	_drain_pending = 0.0
	runner.health.apply(dose)


func _end_dash() -> void:
	dash_left = 0.0
	_dash_target = null
	_drop_wake()


func _dash_victim() -> Runner:
	var target: Runner = _dash_target.get_ref() as Runner if _dash_target != null else null
	if not is_instance_valid(target) or target.is_queued_for_deletion():
		return null
	if target.health.destroyed or target.health.life_id != _dash_target_life:
		return null
	return target


func _drop_wake() -> void:
	if is_instance_valid(_wake):
		_wake.queue_free()
	_wake = null


## Pone, anima o quita la marca de un estado según siga encima; devuelve la que queda.
func _update_mark(current: StatusMark, kind: StatusMark.Kind, active: bool,
		delta: float) -> StatusMark:
	if not active:
		if is_instance_valid(current):
			current.queue_free()
		return null
	if not is_instance_valid(current):
		current = StatusMark.new()
		runner.model.add_child(current)
		current.setup(kind, STUN_COLOR if kind == StatusMark.Kind.STUN else DRAIN_COLOR)
	current.advance(delta)
	return current
