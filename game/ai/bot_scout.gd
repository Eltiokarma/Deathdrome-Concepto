class_name BotScout
extends RefCounted
## Explorador del BotDirector: responde a cada bot «¿a qué pickup voy?» y «¿dónde hay pelea?»
## midiendo siempre por longitud de ruta (DomainNavigation.route_length), no en línea recta:
## una sala vecina puede estar a 30 m por el aire y a 300 m por el suelo, o a 60 m si su
## portal de enlace está encendido. Reparte los pickups: cada uno queda para el bot que llega
## antes. No conduce ni decide estados.

var _director: BotDirector
## instance_id del pickup -> {bot: instance_id, reach: metros de ruta del titular}.
var _claims: Dictionary = {}
## instance_id del bot -> {instance_id del pickup: segundo hasta el que lo deja por imposible}.
var _given_up: Dictionary = {}
## instance_id del bot -> {pickup, reach} de la última reserva que soltó (ver restore).
var _released: Dictionary = {}
## instance_id del bot -> peleas que ya revisó: [{position, heat, at}] (ver fight_point).
var _checked: Dictionary = {}
var _clock: float = 0.0


func _init(director: BotDirector) -> void:
	_director = director


func tick(delta: float) -> void:
	if is_finite(delta) and delta > 0.0:
		_clock += delta


func clear() -> void:
	_claims.clear()
	_given_up.clear()
	_released.clear()
	_checked.clear()


## Metros de ruta entre dos puntos; INF si no hay camino. Un portal de enlace encendido
## cuenta lo que cuesta cruzarlo (`link_portals.nav_cost_m`), así que el fondo de la sala
## vecina queda «cerca» cuando su portal está abierto.
func route_length(from: Vector3, to: Vector3) -> float:
	if _director.navigation == null:
		return INF
	return _director.navigation.route_length(from, to)


## Pickups del tipo pedido que el bot podría recoger: disponibles, en zona abierta y sin
## haberlos dejado por imposibles. Incluye los que persigue otro bot.
func candidates(bot: Runner, kind: StringName) -> Array[Pickup]:
	var result: Array[Pickup] = []
	var banned: Dictionary = _given_up.get(bot.get_instance_id(), {})
	for pickup: Pickup in _director.get_tree().get_nodes_in_group("pickups"):
		if not _director.get_parent().is_ancestor_of(pickup) or not pickup.available:
			continue
		if pickup.kind != kind or not _director.is_reachable(pickup.global_position):
			continue
		if float(banned.get(pickup.get_instance_id(), 0.0)) > _clock:
			continue
		result.append(pickup)
	return result


## Elige y reserva el pickup más conveniente para `bot`: el de menor ruta dentro de `limit`
## metros, saltando los que otro bot alcanzará antes. Con `toward` (adónde iba el bot), solo
## vale si desviarse cuesta como mucho `extra` metros más que ir directo. Devuelve null y
## suelta la reserva si no hay ninguno.
func pick(bot: Runner, kind: StringName, limit: float, toward: Vector3 = Vector3.INF,
		extra: float = 0.0) -> Pickup:
	var origin: Vector3 = bot.global_position
	var options: Array[Pickup] = candidates(bot, kind)
	options.sort_custom(func(a: Pickup, b: Pickup) -> bool:
		return origin.distance_squared_to(a.global_position) < origin.distance_squared_to(
				b.global_position))
	var direct: float = route_length(origin, toward) if toward != Vector3.INF else INF
	var best: Pickup
	var best_reach: float = limit
	for pickup: Pickup in options:
		# La ruta nunca es más corta que la recta: el resto de la lista ya no mejora.
		if origin.distance_to(pickup.global_position) >= best_reach:
			break
		var reach: float = route_length(origin, pickup.global_position)
		if reach >= best_reach or _rival_arrives_first(bot, pickup, reach):
			continue
		if is_finite(direct) and (
				reach + route_length(pickup.global_position, toward) - direct > extra):
			continue
		best = pickup
		best_reach = reach
	release(bot)
	if best != null:
		_claims[best.get_instance_id()] = {"bot": bot.get_instance_id(), "reach": best_reach}
	return best


## ¿Sigue siendo de `bot` la reserva de `pickup`? Otro bot más cercano puede quitársela.
func holds(bot: Runner, pickup: Pickup) -> bool:
	if not is_instance_valid(pickup):
		return false
	var claim: Dictionary = _claims.get(pickup.get_instance_id(), {})
	return not claim.is_empty() and claim.bot == bot.get_instance_id()


func release(bot: Runner) -> void:
	for key: int in _claims.keys():
		if _claims[key].bot == bot.get_instance_id():
			_released[bot.get_instance_id()] = {"pickup": key, "reach": _claims[key].reach}
			_claims.erase(key)


## Devuelve a `bot` la reserva de `pickup` que su última elección soltó, si nadie la tomó
## entre tanto. Para cuando buscó otra cosa (un orbe de salud) y no la había: no pierde el
## arma que perseguía.
func restore(bot: Runner, pickup: Pickup) -> bool:
	var last: Dictionary = _released.get(bot.get_instance_id(), {})
	if not is_instance_valid(pickup) or not pickup.available or last.is_empty():
		return false
	if last.pickup != pickup.get_instance_id() or _claims.has(last.pickup):
		return false
	_claims[last.pickup] = {"bot": bot.get_instance_id(), "reach": last.reach}
	return true


## El bot lleva demasiado persiguiendo este pickup (no lo alcanza): lo deja y no vuelve a
## elegirlo durante `ai.pickups.give_up_ban_s`.
func give_up(bot: Runner, pickup: Pickup) -> void:
	release(bot)
	if not is_instance_valid(pickup):
		return
	var banned: Dictionary = _given_up.get(bot.get_instance_id(), {})
	banned[pickup.get_instance_id()] = _clock + Balance.get_f("ai.pickups.give_up_ban_s")
	_given_up[bot.get_instance_id()] = banned


## Punto de la pelea que más le conviene a `bot` (calor / ruta); Vector3.INF si no se oye
## ninguna a la que pueda llegar o todas están en salas con el cupo de bots lleno. No
## cuenta la que ya tiene encima (a menos de `ai.heat.arrive_m`): si está allí y no ve a
## nadie, no hay nada que hacer en ese sitio. Tampoco cambia de sala por una que ya
## revisó así y que desde entonces solo se ha enfriado (_is_stale): con un portal de
## enlace al lado cruzaba, la volvía a ver «lejos» y regresaba, hasta cuatro veces
## seguidas. Dentro de su sala sí vuelve a ella: los rivales suelen seguir cerca.
## La pelea a la que ya iba (`current`) pesa `ai.heat.sticky_mult` veces más, para no
## cambiar de rumbo con cada disparo.
func fight_point(bot: Runner, current: Vector3 = Vector3.INF) -> Vector3:
	var arrive: float = Balance.get_f("ai.heat.arrive_m")
	var same: float = Balance.get_f("ai.heat.merge_radius_m")
	var id: int = bot.get_instance_id()
	var room: int = _director.area_at(bot.global_position)
	var options: Array[Dictionary] = []
	var routes: Array[float] = []
	for focus: Dictionary in _director.heat.foci():
		var point: Vector3 = focus.position
		if not _director.is_reachable(point) or _is_full(bot, _director.area_at(point)):
			continue
		var offset: Vector3 = point - bot.global_position
		if Vector2(offset.x, offset.z).length() < arrive:
			_note_checked(id, point, float(focus.heat))
			continue
		if _director.area_at(point) != room and _is_stale(id, point, float(focus.heat)):
			continue
		var target: Vector3 = _director.navigation.closest_point(point)
		focus.position = target
		if current != Vector3.INF and current.distance_to(target) < same:
			focus.heat = float(focus.heat) * Balance.get_f("ai.heat.sticky_mult")
		options.append(focus)
		routes.append(route_length(bot.global_position, target))
	var index: int = CombatHeat.choose(options, routes)
	return options[index].position if index >= 0 else Vector3.INF


## Apunta que el bot `id` estuvo en la pelea de `point`, con el calor que tenía, y no vio
## a nadie. Sustituye lo que tuviera apuntado de esa misma pelea.
func _note_checked(id: int, point: Vector3, heat: float) -> void:
	var list: Array = _checked.get_or_add(id, [])
	var same: float = Balance.get_f("ai.heat.merge_radius_m")
	for index: int in range(list.size() - 1, -1, -1):
		if _flat_distance(list[index].position, point) < same:
			list.remove_at(index)
	list.append({"position": point, "heat": heat, "at": _clock})


## ¿Es `point` una pelea que el bot `id` ya revisó y que desde entonces solo se ha
## enfriado? Vuelve a contar cuando suma al menos `ai.heat.min_heat` sobre lo que le
## quedaría de entonces (un disparo basta). Olvida las que ya se habrían apagado: otra en
## el mismo sitio es una pelea nueva.
func _is_stale(id: int, point: Vector3, heat: float) -> bool:
	var list: Array = _checked.get(id, [])
	var same: float = Balance.get_f("ai.heat.merge_radius_m")
	var audible: float = Balance.get_f("ai.heat.min_heat")
	var half_life: float = maxf(0.01, Balance.get_f("ai.heat.half_life_s"))
	var stale: bool = false
	for index: int in range(list.size() - 1, -1, -1):
		var age: float = _clock - float(list[index].at)
		var left: float = float(list[index].heat) * pow(0.5, age / half_life)
		if left < audible * 0.5:
			list.remove_at(index)
		elif _flat_distance(list[index].position, point) < same and heat - left < audible:
			stale = true
	return stale


func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Sala abierta con más rivales vivos de `bot` (a igualdad, la de ruta más corta) entre las
## que no tienen el cupo de bots lleno; −1 si no hay. Nunca devuelve una sala sin nadie.
func busiest_room(bot: Runner) -> int:
	var count: Dictionary = {}
	for rival: Runner in _director.rivals_of(bot):
		if rival.health.destroyed:
			continue
		var area: int = _director.area_at(rival.global_position)
		if not _is_full(bot, area) and _director.greybox.is_gate_open(area):
			count[area] = int(count.get(area, 0)) + 1
	var best: int = -1
	var best_count: int = 0
	var best_route: float = INF
	for area: int in count:
		if count[area] < best_count:
			continue
		var route: float = route_length(bot.global_position, _director.room_center(area))
		if count[area] > best_count or route < best_route:
			best = area
			best_count = count[area]
			best_route = route
	return best


## Adónde ir dentro de `room`: hacia el rival más cercano que marcaría el radar
## (`hud.radar_range_m`, el mismo dato que tiene el jugador); sin nadie en el radar, el punto
## de entrada de la sala.
func meeting_point(bot: Runner, room: int) -> Vector3:
	var best := Vector3.INF
	var best_distance: float = Balance.get_f("hud.radar_range_m")
	for rival: Runner in _director.rivals_of(bot):
		var distance: float = bot.global_position.distance_to(rival.global_position)
		if distance < best_distance and not rival.health.destroyed and not rival.health.cloaked and (
				_director.area_at(rival.global_position) == room):
			best = rival.global_position
			best_distance = distance
	if best == Vector3.INF:
		return _director.room_goal(room)
	return _director.navigation.closest_point(best)


## Sala a la que `bot` no debe sumarse: no es una sala (hub) o ya tiene asignados
## `ai.states.max_bots_per_room` bots sin contarlo a él. La suya nunca está llena para él.
func _is_full(bot: Runner, room: int) -> bool:
	if room <= 0:
		return true
	return _director.room_of(bot) != room and _director.room_load(room, bot) >= Balance.get_i(
			"ai.states.max_bots_per_room")


func _rival_arrives_first(bot: Runner, pickup: Pickup, reach: float) -> bool:
	var claim: Dictionary = _claims.get(pickup.get_instance_id(), {})
	if claim.is_empty() or claim.bot == bot.get_instance_id():
		return false
	var holder := instance_from_id(claim.bot) as Runner
	if holder == null or holder.health.destroyed:
		return false
	return float(claim.reach) <= reach
