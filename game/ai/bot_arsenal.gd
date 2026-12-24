class_name BotArsenal
extends RefCounted
## Secundarias de ataque de un bot: cuál le conviene contra su rival a esta distancia y
## cuándo dispararla. No conduce ni decide estados: BotBrain le pasa el rival y la distancia
## de cada pensamiento, y aquí solo se pulsa «ciclar» o «disparar» en el InputFrame.

## Con el rival a menos de esto la onda pega seguro.
const SHOCKWAVE_USE_M := 8.0
## Misil sin fijación: a corta distancia y de frente sale recto y acierta igual.
const MISSILE_DUMBFIRE_M := 25.0
const MISSILE_DUMBFIRE_RAD := 0.1
## Margen del bot sobre el alcance del látigo y sobre el cono de ayuda de látigo y drenador.
const WHIP_RANGE_FRAC := 0.9
const AIM_FRAC := 0.8
## El drenador vuela a 40 m/s: más lejos de la mitad de su alcance tarda tanto que el rival
## ya no está donde se le apuntó.
const DRAINER_RANGE_FRAC := 0.5
## Orden de preferencia (ver `wanted`).
const ORDER: Array[StringName] = [&"shockwave", &"ion_whip", &"missile", &"ram", &"drainer"]

var _runner: Runner
var _perception: BotPerception
## Ángulo con signo desde el frente del bot hasta un punto: el de BotBrain, que es quien
## conduce con él.
var _angle_to: Callable


func _init(runner: Runner, perception: BotPerception, angle_to: Callable) -> void:
	_runner = runner
	_perception = perception
	_angle_to = angle_to


## Lo que toca este pensamiento contra `target`: ciclar hasta el arma que conviene o, si ya
## está seleccionada y se cumple su condición de disparo, dispararla.
func use(frame: InputFrame, target: Runner, distance: float) -> void:
	var inventory: InventoryComponent = _runner.inventory
	if inventory.slots.is_empty() or _runner.secondary.cooldown_left > 0.0:
		return
	var selected: StringName = inventory.selected_weapon()
	if selected != wanted(target, distance):
		frame.cycle_secondary = 1
	elif _can_fire(selected, target, distance):
		frame.secondary = true


## Arma del inventario que conviene a esta distancia: la onda con el rival encima, el
## látigo a su alcance si el rival se puede aturdir (y el aturdido se come lo que venga
## detrás), el misil, que es lo que más daño hace por disparo, la embestida dentro de su
## alcance de fijación y el drenador de cerca contra quien no esté drenado. Sin nada mejor,
## la primera arma de ataque que lleve; &"" si solo lleva defensas.
func wanted(target: Runner, distance: float) -> StringName:
	var slots: Array[StringName] = _runner.inventory.slots
	for id: StringName in ORDER:
		if id in slots and _fits(id, target, distance):
			return id
	for id: StringName in slots:
		if id in SecondaryWeapon.FIREABLE:
			return id
	return &""


func has_offense() -> bool:
	for id: StringName in _runner.inventory.slots:
		if id in SecondaryWeapon.FIREABLE:
			return true
	return false


## Si el arma `id` conviene a esta distancia y contra este rival (el misil vale siempre).
func _fits(id: StringName, target: Runner, distance: float) -> bool:
	match id:
		&"shockwave":
			return distance < SHOCKWAVE_USE_M
		&"ion_whip":
			return _whip_worth(target, distance)
		&"ram":
			return distance < Balance.get_f("weapons.ram.lock_range_m")
		&"drainer":
			return _drainer_worth(target, distance)
	return id == &"missile"


## Condición de disparo propia de cada arma, ya seleccionada.
func _can_fire(selected: StringName, target: Runner, distance: float) -> bool:
	match selected:
		&"shockwave":
			return distance < SHOCKWAVE_USE_M
		&"missile":
			var locked: Runner = _runner.missile_lock.locked_target()
			return locked == target or _dumbfire_ready(target, distance)
		&"ram":
			# Solo embiste con el blanco fijado: fallar deja lento y vendido.
			return target != null and _runner.missile_lock.locked_target() == target
		&"ion_whip":
			# El rayo es corto y recto: con el rival a la vista y dentro del cono.
			return _whip_worth(target, distance) and _in_cone(target, deg_to_rad(
					Balance.get_f("weapons.ion_whip.aim_half_angle_deg") * AIM_FRAC))
		&"drainer":
			# Proyectil recto y lento: con el rival a la vista y dentro del cono de ayuda.
			return _drainer_worth(target, distance) and _in_cone(target, deg_to_rad(
					Balance.get_f("weapons.drainer.aim_half_angle_deg") * AIM_FRAC))
	return false


## El drenador se guarda para un rival a tiro que aún no esté drenado.
func _drainer_worth(target: Runner, distance: float) -> bool:
	return target != null and target.status.drain_left <= 0.0 and (
			distance < Balance.get_f("weapons.drainer.range_m") * DRAINER_RANGE_FRAC)


## El látigo solo compensa a su alcance y contra un rival al que pueda aturdir.
func _whip_worth(target: Runner, distance: float) -> bool:
	return target != null and target.status.stun_immune_left <= 0.0 and (
			distance < Balance.get_f("weapons.ion_whip.range_m") * WHIP_RANGE_FRAC)


func _dumbfire_ready(target: Runner, distance: float) -> bool:
	return distance < MISSILE_DUMBFIRE_M and _in_cone(target, MISSILE_DUMBFIRE_RAD)


## Rival a la vista y a menos de `half_angle` radianes del frente del bot.
func _in_cone(target: Runner, half_angle: float) -> bool:
	if not _perception.can_see(target):
		return false
	var angle: float = _angle_to.call(target.global_position)
	return absf(angle) < half_angle
