class_name BotSimMetrics
extends RefCounted
## Métricas de una ronda de `--bots-sim`, medidas desde fuera: posición, zona, estado público
## del cerebro, choques de deslizamiento y disparos. No toca a los bots ni lee nada privado.
## BotSimulation le pasa una muestra por fotograma de física; `report()` devuelve el resumen.
## Son constantes de medición, no de balance: cambiarlas no cambia el juego.

const ZONES: Array[String] = ["hub", "corridor", "room"]
## Dos o más bots a menos de esta distancia cuentan como amontonados.
const CLUMP_M := 12.0
## Tiempo razonable para salir del hub tras aparecer; pasado ese plazo, estar en el hub sin
## ir al portal ni huir de la Purga cuenta como «sin motivo».
const HUB_EXIT_S := 8.0
## Fuera del hub, por debajo de esta velocidad media el bot cuenta como parado.
const STALLED_MPS := 1.0
## Una pelea (alguien dispara en un área con dos o más Runners) sigue viva este tiempo
## después del último disparo.
const FIGHT_HOLD_S := 5.0

var _alive_s: float = 0.0
var _zone_s: Dictionary = {}
var _clump_s: Dictionary = {}
var _area_s: Dictionary = {}
var _state_s: Dictionary = {}
var _hub_s: float = 0.0
var _hub_idle_s: float = 0.0
var _sees_s: float = 0.0
var _tracks_s: float = 0.0
var _room_s: float = 0.0
var _room_alone_s: float = 0.0
var _fire_s: float = 0.0
var _laser_hits: int = 0
var _crashes: Dictionary = {}
var _first_contact: Dictionary = {}
var _life_seen: Dictionary = {}
var _search_s: Array[float] = []
var _names: Dictionary = {}
var _unarmed_s: float = 0.0
var _unarmed_state_s: Dictionary = {}
var _stalled_s: float = 0.0
var _last_position: Dictionary = {}
var _pickups: Dictionary = {}
## Por área: {since, quiet, joined} de la pelea en curso.
var _fights: Dictionary = {}
var _fight_count: int = 0
var _join_s: Array[float] = []


## Una muestra de `delta` segundos. Cada entrada describe a un bot vivo y en la arena:
## name, position, zone ("hub" | "corridor" | "room"), area (0 hub, 1–4 sala con su conexión),
## state, purposeful (va al portal o huye de la Purga), life_s (segundos de esta vida),
## sees (ve a un rival), tracks (tiene objetivo), firing (aprieta el láser) y, opcional,
## armed (lleva alguna secundaria; sin el dato cuenta como armado).
## `round_s` son los segundos de ronda jugados; `others` son posiciones de Runners que no
## son bots (para saber si un bot está solo en su sala), con su área.
func add_sample(delta: float, round_s: float, bots: Array[Dictionary],
		others: Array[Dictionary] = []) -> void:
	for bot: Dictionary in bots:
		var bot_name: String = bot.name
		var zone: String = bot.zone
		_names[bot_name] = true
		_alive_s += delta
		_add(_zone_s, zone, delta)
		_add(_area_s, str(bot.area), delta)
		_add(_state_s, bot.state, delta)
		if zone == "hub" and not bot.purposeful:
			_hub_s += delta
			if bot.life_s > HUB_EXIT_S:
				_hub_idle_s += delta
		if _is_clumped(bot, bots):
			_add(_clump_s, zone, delta)
		if zone == "room":
			_room_s += delta
			if _is_alone(bot, bots, others):
				_room_alone_s += delta
		_sees_s += delta if bot.sees else 0.0
		_tracks_s += delta if bot.tracks else 0.0
		_fire_s += delta if bot.firing else 0.0
		if not bot.get("armed", true):
			_unarmed_s += delta
			_add(_unarmed_state_s, bot.state, delta)
		_note_speed(bot, delta)
		_note_contact(bot, round_s)
	_note_fights(delta, round_s, bots, others)


## Choque nuevo de un bot: "wall" (muro, pilar, rampa de lado) o "runner" (otro Runner).
func add_crash(bot_name: String, kind: String) -> void:
	_names[bot_name] = true
	_add(_crashes, kind, 1.0)


func add_laser_hit() -> void:
	_laser_hits += 1


## Pickup recogido por un bot: `id` es el arma o el ítem (p. ej. "missile", "health_orb").
func add_pickup(bot_name: String, id: String) -> void:
	_names[bot_name] = true
	_add(_pickups, id, 1.0)


## Resumen de la ronda. Las fracciones son sobre el tiempo de bot vivo en la arena.
func report() -> Dictionary:
	var bots: int = maxi(1, _names.size())
	var minutes: float = maxf(_alive_s, 0.001) / 60.0
	var clumped: Dictionary = {}
	var zones: Dictionary = {}
	var clump_total: float = 0.0
	for zone: String in ZONES:
		clumped[zone] = _frac(_clump_s.get(zone, 0.0))
		zones[zone] = _frac(_zone_s.get(zone, 0.0))
		clump_total += _clump_s.get(zone, 0.0)
	var contacts: Array[float] = []
	for value: float in _first_contact.values():
		contacts.append(snappedf(value, 0.1))
	contacts.sort()
	return {
		"alive_bot_s": snappedf(_alive_s, 0.1),
		"zone_frac": zones,
		"area_frac": _fractions(_area_s),
		"state_frac": _fractions(_state_s),
		"hub_frac": _frac(_hub_s),
		"hub_idle_frac": _frac(_hub_idle_s),
		"clumped_frac": _frac(clump_total),
		"clumped_by_zone": clumped,
		"alone_in_room_frac": snappedf(_room_alone_s / maxf(_room_s, 0.001), 0.001),
		"sees_rival_frac": _frac(_sees_s),
		"has_target_frac": _frac(_tracks_s),
		"first_contact_s": contacts,
		"bots_without_contact": bots - contacts.size(),
		"search_s_per_life": snappedf(_mean(_search_s), 0.1),
		"lives_with_contact": _search_s.size(),
		"crashes_per_bot_min": {
			"wall": snappedf(_crashes.get("wall", 0.0) / minutes, 0.01),
			"runner": snappedf(_crashes.get("runner", 0.0) / minutes, 0.01)},
		"laser_fire_s": snappedf(_fire_s, 0.1),
		"laser_hits": _laser_hits,
		"laser_hits_per_fire_s": snappedf(_laser_hits / maxf(_fire_s, 0.001), 0.01),
		"unarmed_frac": _frac(_unarmed_s),
		"unarmed_state_frac": _fractions(_unarmed_state_s),
		"stalled_frac": _frac(_stalled_s),
		"pickups": _pickups.duplicate(),
		"weapon_pickups_per_bot": snappedf(_weapon_pickups() / bots, 0.01),
		"health_pickups_per_bot": snappedf(_pickups.get("health_orb", 0.0) / bots, 0.01),
		"fights": _fight_count,
		"fights_joined": _join_s.size(),
		"fight_join_s": snappedf(_mean(_join_s), 0.1),
	}


func _weapon_pickups() -> float:
	var total: float = 0.0
	for id: String in _pickups:
		total += 0.0 if id == "health_orb" else float(_pickups[id])
	return total


## Parado: fuera del hub y casi sin moverse desde la muestra anterior (duelos lentos incluidos).
func _note_speed(bot: Dictionary, delta: float) -> void:
	var bot_name: String = bot.name
	var before: Vector3 = _last_position.get(bot_name, Vector3.INF)
	_last_position[bot_name] = bot.position
	if before == Vector3.INF or bot.zone == "hub" or delta <= 0.0:
		return
	if _flat_distance(before, bot.position) / delta < STALLED_MPS:
		_stalled_s += delta


## Peleas por área (salas 1–4): empieza cuando un bot dispara con otro Runner en su área y
## dura hasta FIGHT_HOLD_S sin disparos. Si empezó con dos Runners, anota cuánto tarda en
## llegar un tercero (`fight_join_s`); las que terminan sin tercero quedan sin sumar.
func _note_fights(delta: float, round_s: float, bots: Array[Dictionary],
		others: Array[Dictionary]) -> void:
	var present: Dictionary = {}
	var firing: Dictionary = {}
	for runner: Dictionary in bots + others:
		var area: int = runner.area
		present[area] = int(present.get(area, 0)) + 1
		if runner.get("firing", false):
			firing[area] = true
	for area: int in present:
		if area <= 0 or present[area] < 2 or not firing.has(area) or _fights.has(area):
			continue
		_fights[area] = {"since": round_s, "quiet": 0.0, "joined": present[area] > 2}
		_fight_count += 1
	for area: int in _fights.keys():
		var fight: Dictionary = _fights[area]
		fight.quiet = 0.0 if firing.has(area) else float(fight.quiet) + delta
		if not fight.joined and int(present.get(area, 0)) > 2:
			fight.joined = true
			_join_s.append(round_s - float(fight.since))
		if fight.quiet > FIGHT_HOLD_S or int(present.get(area, 0)) < 2:
			_fights.erase(area)


func _is_clumped(bot: Dictionary, bots: Array[Dictionary]) -> bool:
	for other: Dictionary in bots:
		if other.name != bot.name and _flat_distance(bot.position, other.position) < CLUMP_M:
			return true
	return false


## Solo en su sala: ningún otro Runner (bot o no) en la misma área, conexión incluida.
func _is_alone(bot: Dictionary, bots: Array[Dictionary], others: Array[Dictionary]) -> bool:
	for other: Dictionary in bots + others:
		if other.get("name", "") != bot.name and other.area == bot.area:
			return false
	return true


## Primer rival visto en la ronda (por bot) y en cada vida (segundos desde que apareció).
func _note_contact(bot: Dictionary, round_s: float) -> void:
	var bot_name: String = bot.name
	var life_s: float = bot.life_s
	if life_s < float(_life_seen.get(bot_name + ":t", 0.0)):
		_life_seen.erase(bot_name)
	_life_seen[bot_name + ":t"] = life_s
	if not bot.sees:
		return
	if not _first_contact.has(bot_name):
		_first_contact[bot_name] = round_s
	if not _life_seen.has(bot_name):
		_life_seen[bot_name] = true
		_search_s.append(life_s)


func _add(table: Dictionary, key: String, amount: float) -> void:
	table[key] = float(table.get(key, 0.0)) + amount


func _frac(seconds: float) -> float:
	return snappedf(seconds / maxf(_alive_s, 0.001), 0.001)


func _fractions(table: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for key: String in table:
		result[key] = _frac(table[key])
	return result


func _mean(values: Array[float]) -> float:
	var total: float = 0.0
	for value: float in values:
		total += value
	return total / maxf(1.0, values.size())


func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
