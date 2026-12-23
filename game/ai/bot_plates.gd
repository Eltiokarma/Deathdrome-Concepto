class_name BotPlates
extends RefCounted
## Placas de antigravedad para los bots: responde «¿me conviene pisar alguna ahora?».
##
## Criterio. La antigravedad no toca a quien rueda: solo cambia los saltos de quien está
## DENTRO de la sección (apogeo de 7,5 m en vez de 2,5 y el doble de tiempo en el aire). Con
## el láser apuntando en 3D, eso favorece al que salta dentro: ve y dispara por encima de
## pilares, barreras y rivales, a cambio de una trayectoria lenta y previsible. Los bots
## aprovechan eso con la táctica "air_attack" (su salto de combate, con la misma tirada de
## agresividad que fuera: obligarlos a saltar dentro se probó y no mejoró nada); no saben
## usar el supersalto para subir a los miradores (la malla de navegación no tiene enlaces de
## salto). Por eso un bot enciende una sección solo cuando va a pelear dentro de ella:
##  - la pelea a la que va (su objetivo o el foco de ruido) cae en la caja de la sección, con
##    un margen de `ai.antigrav.fight_margin_m`;
##  - la placa está LISTA (ni activa ni enfriándose) y nadie más va ya a por ella;
##  - le queda de camino: ruta hasta la placa ≤ `route_m` (`combat_route_m` con un rival a la
##    vista) y pasar por ella alarga el viaje a la pelea como mucho `extra_m`.
## Si en `give_up_s` no la pisa, la deja `retry_s`. No conduce ni decide estados.

## Una reserva que el bot no renueva en este tiempo (dejó de ir a la placa) ya no cuenta.
const CLAIM_FRESH_S := 0.5

var _director: BotDirector
## instance_id del bot -> {button: instance_id, since, seen} de la placa a la que va.
var _claims: Dictionary = {}
## instance_id del bot -> {instance_id de la placa: segundo hasta el que no la reintenta}.
var _banned: Dictionary = {}
var _clock: float = 0.0


func _init(director: BotDirector) -> void:
	_director = director


func tick(delta: float) -> void:
	if is_finite(delta) and delta > 0.0:
		_clock += delta


func clear() -> void:
	_claims.clear()
	_banned.clear()


## Elige y reserva la placa que a `bot` le conviene pisar camino de `toward` (la pelea a la
## que va), con la ruta hasta ella por debajo de `limit` metros. Devuelve null y suelta la
## reserva si ninguna cumple el criterio de la cabecera.
func pick(bot: Runner, toward: Vector3, limit: float) -> ZoneButton:
	var previous: Dictionary = _claims.get(bot.get_instance_id(), {})
	release(bot)
	if toward == Vector3.INF or _director.navigation == null:
		return null
	var origin: Vector3 = bot.global_position
	var extra: float = Balance.get_f("ai.antigrav.extra_m")
	var direct: float = INF
	var best: ZoneButton
	var best_reach: float = limit
	for button: ZoneButton in _candidates(bot, toward):
		var spot: Vector3 = button.global_position
		# La ruta nunca es más corta que la recta.
		if origin.distance_to(spot) >= best_reach:
			continue
		var reach: float = _director.navigation.route_length(origin, spot)
		if reach >= best_reach:
			continue
		if direct == INF:
			direct = _director.navigation.route_length(origin, toward)
			if not is_finite(direct):
				break
		if reach + _director.navigation.route_length(spot, toward) - direct > extra:
			continue
		best = button
		best_reach = reach
	if best == null:
		return null
	var id: int = best.get_instance_id()
	var since: float = previous.since if previous.get("button", 0) == id else _clock
	_claims[bot.get_instance_id()] = {"button": id, "since": since, "seen": _clock}
	return best


## Placa que `bot` tiene reservada y sigue valiendo la pena (LISTA y dentro del plazo), o
## null. Renueva la reserva: hay que llamarla en cada pensamiento mientras va hacia ella.
func held(bot: Runner) -> ZoneButton:
	var claim: Dictionary = _claims.get(bot.get_instance_id(), {})
	if claim.is_empty():
		return null
	var button := instance_from_id(claim.button) as ZoneButton
	if button == null or button.state != ZoneButton.State.READY:
		release(bot)
		return null
	if _clock - float(claim.since) > Balance.get_f("ai.antigrav.give_up_s"):
		var banned: Dictionary = _banned.get(bot.get_instance_id(), {})
		banned[claim.button] = _clock + Balance.get_f("ai.antigrav.retry_s")
		_banned[bot.get_instance_id()] = banned
		release(bot)
		return null
	claim.seen = _clock
	return button


## ¿Iba `bot` a propósito a por la placa de `zone`? (Para contar en la simulación.)
func is_seeking(bot: Runner, zone: Node3D) -> bool:
	if not is_instance_valid(bot):
		return false
	var claim: Dictionary = _claims.get(bot.get_instance_id(), {})
	if claim.is_empty() or _clock - float(claim.seen) > CLAIM_FRESH_S:
		return false
	var button := instance_from_id(claim.button) as ZoneButton
	return button != null and button.zone == zone


func release(bot: Runner) -> void:
	_claims.erase(bot.get_instance_id())


## ¿Cae `point` en la caja de `zone` (en planta) o a menos de `margin` metros de ella?
static func is_fight_in_zone(zone: AntigravZone, point: Vector3, margin: float) -> bool:
	var local: Vector3 = zone.to_local(point)
	var outside := Vector2(maxf(0.0, absf(local.x) - zone.size.x * 0.5),
			maxf(0.0, absf(local.z) - zone.size.z * 0.5))
	return outside.length() <= margin


## Placas listas, alcanzables, con la pelea en su sección y que ningún otro bot persigue.
func _candidates(bot: Runner, toward: Vector3) -> Array[ZoneButton]:
	var result: Array[ZoneButton] = []
	var banned: Dictionary = _banned.get(bot.get_instance_id(), {})
	var margin: float = Balance.get_f("ai.antigrav.fight_margin_m")
	for button: ZoneButton in _director.get_tree().get_nodes_in_group("zone_buttons"):
		if button.state != ZoneButton.State.READY or not is_instance_valid(button.zone):
			continue
		if not _director.get_parent().is_ancestor_of(button):
			continue
		if float(banned.get(button.get_instance_id(), 0.0)) > _clock:
			continue
		if not is_fight_in_zone(button.zone, toward, margin) or _taken(bot, button):
			continue
		if _director.is_reachable(button.global_position):
			result.append(button)
	return result


func _taken(bot: Runner, button: ZoneButton) -> bool:
	for id: int in _claims:
		var claim: Dictionary = _claims[id]
		if id == bot.get_instance_id() or claim.button != button.get_instance_id():
			continue
		var holder := instance_from_id(id) as Runner
		if holder != null and not holder.health.destroyed and (
				_clock - float(claim.seen) <= CLAIM_FRESH_S):
			return true
	return false
