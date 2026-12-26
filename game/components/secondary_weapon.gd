class_name SecondaryWeapon
extends Node
## Consume una carga al disparar. La selección y las órdenes llegan por InputFrame.
## Las defensas (`DefenseKit`) ocupan slot igual que las armas y se usan con el mismo botón.
## La onda carga `weapons.shockwave.charge_s` antes de estallar: un misil que te alcance
## mientras carga la cancela (triángulo misil > onda > escudo > misil).

const FIREABLE: Array[StringName] = [
	&"missile", &"shockwave", &"ram", &"ion_whip", &"drainer",
]
## Armas que fijan blanco con `MissileLock` mientras están seleccionadas.
const LOCKING: Array[StringName] = [&"missile", &"ram"]

var cooldown_left: float = 0.0
## Tiempo que falta para que estalle la onda que se está cargando (0: ninguna).
var charge_left: float = 0.0
var _charge_life: int = -1
@onready var runner: Runner = get_parent() as Runner
@onready var lock: MissileLock = runner.get_node("MissileLock")


func _ready() -> void:
	EventBus.runner_damaged.connect(_on_damaged)


func reset() -> void:
	cooldown_left = 0.0
	charge_left = 0.0
	lock.reset()


func is_charging() -> bool:
	return charge_left > 0.0


func tick(delta: float, pressed: bool) -> void:
	if get_tree().paused or not is_finite(delta) or delta < 0.0:
		return
	cooldown_left = maxf(0.0, cooldown_left - delta)
	_tick_charge(delta)
	var permitted: bool = runner.is_physics_processing() and not runner.health.destroyed and (
			not runner.health.in_safe_zone and runner.is_in_group("runners"))
	var selected: StringName = runner.inventory.selected_weapon()
	lock.tick(delta, permitted and selected in LOCKING and not runner.status.is_dashing(),
			selected)
	if not pressed or not permitted or cooldown_left > 0.0 or is_charging() or (
			runner.status.is_dashing()):
		return
	if selected not in FIREABLE and not DefenseKit.is_defense(selected):
		return
	# Validar antes de consumir: una carga futura/desconocida nunca desaparece por pulsar K.
	runner.inventory.take_selected()
	cooldown_left = Balance.get_f("inventory.secondary_cooldown_s")
	if DefenseKit.is_defense(selected):
		DefenseKit.use(runner, selected)
		return
	if Balance.get_b("respawn.spawn_shield_breaks_on_fire"):
		runner.health.spawn_shield_s = 0.0
	runner.health.cloaked = false
	if selected == &"missile":
		var projectile := MissileProjectile.new()
		runner.get_parent().add_child(projectile)
		projectile.global_position = runner.laser.global_position
		projectile.setup(runner, -runner.global_basis.z, lock.locked_target())
	elif selected == &"ram":
		runner.status.start_dash(lock.locked_target())
	elif selected == &"ion_whip":
		IonWhip.fire(runner)
	elif selected == &"drainer":
		var drain := DrainProjectile.new()
		runner.get_parent().add_child(drain)
		drain.global_position = runner.laser.global_position
		drain.setup(runner, DrainProjectile.aim(runner))
	else:
		charge_left = Balance.get_f("weapons.shockwave.charge_s")
		_charge_life = runner.health.life_id
		if charge_left <= 0.0:
			BlastDamage.apply(runner, runner, &"shockwave")
		else:
			_warn()
	lock.reset()
	EventBus.secondary_fired.emit(runner, selected)


## El aviso se ve además de oírse; dura lo mismo que la carga.
func _warn() -> void:
	var ring := ChargeRing.new()
	runner.get_parent().add_child(ring)
	ring.setup(self, Balance.get_f("weapons.shockwave.radius_m"))


func _tick_charge(delta: float) -> void:
	if not is_charging():
		return
	if runner.health.destroyed or runner.health.life_id != _charge_life:
		charge_left = 0.0
		return
	charge_left = maxf(0.0, charge_left - delta)
	if charge_left <= 0.0:
		BlastDamage.apply(runner, runner, &"shockwave")


func _on_damaged(victim: Runner, info: DamageInfo, _remaining: float) -> void:
	if victim != runner or not is_charging() or info.type != Enums.DamageType.MISSILE:
		return
	charge_left = 0.0
	EventBus.shockwave_canceled.emit(runner)
