class_name HealthComponent
extends Node
## Salud y atribución; no modifica cuota, puntaje ni HUD.

var life_id: int = 0
var current: float = 0.0
var maximum: float = 0.0
var destroyed: bool = false
var in_safe_zone: bool:
	get:
		if _manual_safe_zone:
			return true
		if not is_instance_valid(runner) or not runner.is_inside_tree():
			return false
		for zone: SafeZone in get_tree().get_nodes_in_group("safe_zones"):
			if zone.protects(runner):
				return true
		return false
	set(value):
		_manual_safe_zone = value
var spawn_shield_s: float = 0.0
## Tras un golpe de barrera, otro no cuenta hasta que esto llega a cero.
var barrier_cooldown_s: float = 0.0
var armored: bool = false
## Reparación por defecto (`damage.repair`); las demos la apagan en sus blancos de práctica.
var repairs: bool = true
## Defensas activas (`defenses.*`): escudo contra láser y misil, coraza contra todo
## (salvo lo letal) y kit de reparación que cura por tramos.
var shield_s: float = 0.0
var armor_s: float = 0.0
var heal_left: float = 0.0
## Contrato de fijación; el pickup de camuflaje se implementará en PUR-048.
var cloaked: bool = false
var _heal_rate: float = 0.0
var _manual_safe_zone: bool = false
var _clock: float = 0.0
var _last_damage_at: float = -INF
## Último daño recibido de cualquier fuente: la reparación por defecto espera desde aquí.
var _last_hurt_at: float = -INF
var _last_attacker: WeakRef
@onready var runner: Runner = get_parent() as Runner


func reset(value: float) -> void:
	life_id += 1
	maximum = value
	current = value
	destroyed = false
	spawn_shield_s = 0.0
	barrier_cooldown_s = 0.0
	armored = false
	cloaked = false
	shield_s = 0.0
	armor_s = 0.0
	heal_left = 0.0
	_heal_rate = 0.0
	_last_attacker = null
	_last_damage_at = -INF
	_last_hurt_at = _clock


## Kit de reparación: cura `amount` repartido en `seconds`, sin pasar del máximo.
func heal_over_time(amount: float, seconds: float) -> void:
	if destroyed or not is_finite(amount) or amount <= 0.0:
		return
	heal_left += amount
	_heal_rate = heal_left / maxf(seconds, 0.001)


## Cura sin pasar del máximo (orbe de salud). Devuelve lo curado.
func heal(amount: float) -> float:
	if destroyed or not is_finite(amount) or amount <= 0.0:
		return 0.0
	var healed: float = minf(amount, maximum - current)
	current += healed
	return healed


func tick(delta: float) -> void:
	if not is_finite(delta) or delta < 0.0:
		return
	_clock += delta
	spawn_shield_s = maxf(0.0, spawn_shield_s - delta)
	barrier_cooldown_s = maxf(0.0, barrier_cooldown_s - delta)
	shield_s = maxf(0.0, shield_s - delta)
	armor_s = maxf(0.0, armor_s - delta)
	if heal_left > 0.0:
		var dose: float = minf(heal_left, _heal_rate * delta)
		heal_left -= dose
		heal(dose)
	# Reparación por defecto: solo cuenta el tiempo pasado tras la espera sin recibir daño.
	var repair_s: float = minf(delta, _clock - _last_hurt_at - Balance.get_f("damage.repair.delay_s"))
	if repairs and not destroyed and repair_s > 0.0:
		current = minf(maximum, current + Balance.get_f("damage.repair.per_s") * repair_s)


func apply(info: DamageInfo) -> float:
	if destroyed or not _valid_damage(info):
		return 0.0
	var source: Runner = info.source if is_instance_valid(info.source) else null
	var purge: bool = info.type == Enums.DamageType.PURGE
	var lethal: bool = purge or (info.type == Enums.DamageType.BARRIER and Balance.get_b(
			"weapons.barrier.lethal"))
	if source == runner and info.type not in [Enums.DamageType.RAM, Enums.DamageType.TOWER]:
		return 0.0
	if not purge and (in_safe_zone or (source != null and source.health.in_safe_zone)):
		return 0.0
	if not lethal and _protected(info.type):
		return 0.0
	var amount: float = current if lethal else info.amount
	if info.type == Enums.DamageType.LASER:
		amount *= directional_multiplier(info.direction)
		if source != null:
			amount *= source.stats.laser_mult
	if not is_finite(amount) or amount <= 0.0:
		return 0.0
	if source != null and source != runner:
		_last_attacker = weakref(source)
		_last_damage_at = _clock
	var applied: float = minf(amount, current)
	_last_hurt_at = _clock
	current -= applied
	var died: bool = current <= 0.0
	destroyed = died
	var killer: Runner = credited_attacker() if died else null
	# Publicar estado final antes de invocar listeners que podrían volver a aplicar daño.
	EventBus.runner_damaged.emit(runner, info, current)
	if died:
		EventBus.runner_destroyed.emit(runner, killer, info.weapon_id)
	return applied


## Escudo de aparición, coraza y escudo. Triángulo misil > onda > escudo > misil: el escudo
## absorbe láser y misil, y la onda lo rompe (y pega igual).
func _protected(type: Enums.DamageType) -> bool:
	if spawn_shield_s > 0.0 or armored or armor_s > 0.0:
		return true
	if shield_s <= 0.0:
		return false
	if type == Enums.DamageType.SHOCKWAVE and Balance.get_b("defenses.shield.broken_by_shockwave"):
		shield_s = 0.0
		EventBus.shield_broken.emit(runner)
		return false
	return (type == Enums.DamageType.LASER and Balance.get_b("defenses.shield.blocks_laser")) or (
			type == Enums.DamageType.MISSILE and Balance.get_b("defenses.shield.blocks_missile"))


func directional_multiplier(direction: Vector3) -> float:
	# DamageInfo.direction va del atacante al blanco; invertir para localizar atacante.
	var incoming: Vector3 = -direction.slide(Vector3.UP).normalized()
	if incoming.is_zero_approx():
		return Balance.get_f("damage.directional.side_mult")
	var angle: float = rad_to_deg((-runner.global_basis.z).angle_to(incoming))
	if angle <= Balance.get_f("damage.directional.front_half_angle_deg"):
		return Balance.get_f("damage.directional.front_mult")
	if angle >= 180.0 - Balance.get_f("damage.directional.rear_half_angle_deg"):
		return Balance.get_f("damage.directional.rear_mult")
	return Balance.get_f("damage.directional.side_mult")


func credited_attacker() -> Runner:
	if _clock - _last_damage_at > Balance.get_f("attribution.last_damage_window_s"):
		return null
	return _last_attacker.get_ref() as Runner if _last_attacker != null else null


func _valid_damage(info: DamageInfo) -> bool:
	return info != null and is_finite(info.amount) and info.amount >= 0.0 and (
		info.type != Enums.DamageType.LASER or info.direction.is_finite()
	)

