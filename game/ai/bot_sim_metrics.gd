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
## «Empezar una pelea»: un bot fuera del hub ve a un rival después de este tiempo sin ver a
## ninguno (o por primera vez en su vida). Ahí se anota con cuántas secundarias llega.
const FIGHT_START_QUIET_S := 3.0
## Qué hace el bot, según su estado público, para repartir el tiempo sin secundarias.
const ACTIVITIES := {"SALIR_HUB": "leaving", "BUSCAR_ARMAS": "seeking", "COMBATIR": "combat",
		"CAZAR": "hunting"}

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
## Muertes según lo que dio el golpe final (arma, torre, Purga…).
var _finishers: Dictionary = {}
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
## Por bot: {life_s, quiet, had (ya llevó alguna secundaria en esta vida), armed, since}.
var _arms: Dictionary = {}
var _unarmed_why_s: Dictionary = {}
var _first_weapon_s: Array[float] = []
var _armed_spell_s: Array[float] = []
var _rearm_s: Array[float] = []
## Inicios de pelea: total, con alguna secundaria, sin haber llevado ninguna en esta vida,
## y suma de huecos cargados y de armas de ataque.
var _starts: Dictionary = {"n": 0.0, "armed": 0.0, "fresh": 0.0, "slots": 0.0, "offense": 0.0}
var _slots_s: Dictionary = {}
var _no_offense_s: float = 0.0
var _supply_avail: Dictionary = {}
var _supply_total: Dictionary = {}
var _fired: Dictionary = {}
var _hits: Dictionary = {}
## Placas de antigravedad pisadas por bots: "on_purpose" (iba a por ella) o "passing".
var _plates: Dictionary = {}


## Una muestra de `delta` segundos. Cada entrada describe a un bot vivo y en la arena:
## name, position, zone ("hub" | "corridor" | "room"), area (0 hub, 1–4 sala con su conexión),
## state, purposeful (va al portal o huye de la Purga), life_s (segundos de esta vida),
## sees (ve a un rival), tracks (tiene objetivo), firing (aprieta el láser) y, opcional,
## armed (lleva alguna secundaria; sin el dato cuenta como armado), slots (huecos cargados;
## sin el dato, 1 o 0 según `armed`) y offense (cuántos son armas de ataque; sin el dato, slots).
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
		if _slots(bot) == 0:
			_unarmed_s += delta
			_add(_unarmed_state_s, bot.state, delta)
		_note_arms(bot, delta, round_s)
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


## Puntos de arma de las zonas abiertas en una muestra de `delta` segundos, por área:
## cuántos hay (`total`) y cuántos están sin recoger (`available`).
func add_supply(delta: float, available: Dictionary, total: Dictionary) -> void:
	for area: Variant in total:
		_add(_supply_total, str(area), float(total[area]) * delta)
		_add(_supply_avail, str(area), float(available.get(area, 0)) * delta)


## Secundaria disparada por un bot e impacto (un Runner dañado) de una secundaria de un bot.
func add_secondary_fired(id: String) -> void:
	_add(_fired, id, 1.0)


func add_secondary_hit(id: String) -> void:
	_add(_hits, id, 1.0)


## Lo que dio el golpe final. El daño dice qué desgasta; esto, qué remata.
func add_finisher(id: String) -> void:
	_add(_finishers, id, 1.0)


## Placa de antigravedad que un bot enciende: a propósito (se desvió a pisarla) o de paso.
func add_plate(on_purpose: bool) -> void:
	_add(_plates, "on_purpose" if on_purpose else "passing", 1.0)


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
		"slots_frac": _fractions(_slots_s),
		"no_offense_frac": _frac(_no_offense_s),
		"unarmed_why_frac": _fractions(_unarmed_why_s),
		"first_weapon_s_per_life": snappedf(_mean(_first_weapon_s), 0.1),
		"armed_spell_s": snappedf(_mean(_armed_spell_s), 0.1),
		"rearm_s": snappedf(_mean(_rearm_s), 0.1),
		"fight_starts": int(_starts.n),
		"fight_start_armed_frac": _ratio(_starts.armed, _starts.n),
		"fight_start_fresh_frac": _ratio(_starts.fresh, _starts.n),
		"fight_start_slots": snappedf(_starts.slots / maxf(1.0, _starts.n), 0.01),
		"fight_start_offense": snappedf(_starts.offense / maxf(1.0, _starts.n), 0.01),
		"weapon_available_frac": _ratio(_sum(_supply_avail), _sum(_supply_total)),
		"weapon_available_by_area": _supply_by_area(),
		"secondary_hits_per_shot": _hits_per_shot(),
		"finishers": _finishers.duplicate(),
		"stalled_frac": _frac(_stalled_s),
		"pickups": _pickups.duplicate(),
		"weapon_pickups_per_bot": snappedf(_weapon_pickups() / bots, 0.01),
		"health_pickups_per_bot": snappedf(_pickups.get("health_orb", 0.0) / bots, 0.01),
		"fights": _fight_count,
		"fights_joined": _join_s.size(),
		"fight_join_s": snappedf(_mean(_join_s), 0.1),
		"plates_on_purpose": int(_plates.get("on_purpose", 0.0)),
		"plates_passing": int(_plates.get("passing", 0.0)),
	}


func _weapon_pickups() -> float:
	var total: float = 0.0
	for id: String in _pickups:
		total += 0.0 if id == "health_orb" else float(_pickups[id])
	return total


func _slots(bot: Dictionary) -> int:
	return int(bot.get("slots", 1 if bot.get("armed", true) else 0))


## Armas a lo largo de cada vida. Sin secundarias, el tiempo se reparte por «fresh» (aún no
## llevó ninguna en esta vida) o «spent» (ya gastó las que llevaba) y por actividad
## (ACTIVITIES; el resto, «other»). Anota además cuánto tarda en armarse tras aparecer,
## cuánto le duran las armas (`armed_spell_s`), cuánto tarda en rearmarse tras gastarlas
## (`rearm_s`) y con qué llega a cada pelea (FIGHT_START_QUIET_S).
func _note_arms(bot: Dictionary, delta: float, round_s: float) -> void:
	var slots: int = _slots(bot)
	var life_s: float = bot.life_s
	var track: Dictionary = _arms.get(bot.name, {})
	if track.is_empty() or life_s < float(track.life_s):
		track = {"quiet": INF, "had": false, "armed": false, "since": round_s}
		_arms[bot.name] = track
	track.life_s = life_s
	_add(_slots_s, str(slots), delta)
	_no_offense_s += delta if int(bot.get("offense", slots)) == 0 else 0.0
	var first: bool = slots > 0 and not track.had
	if first:
		track.had = true
		_first_weapon_s.append(life_s)
	if (slots > 0) != track.armed:
		if track.armed:
			_armed_spell_s.append(round_s - float(track.since))
		elif not first:
			_rearm_s.append(round_s - float(track.since))
		track.armed = slots > 0
		track.since = round_s
	if slots == 0:
		var activity: String = ACTIVITIES.get(bot.state, "other")
		_add(_unarmed_why_s, ("spent_" if track.had else "fresh_") + activity, delta)
	if not bot.sees or bot.zone == "hub":
		track.quiet = float(track.quiet) + delta
		return
	if float(track.quiet) >= FIGHT_START_QUIET_S:
		_starts.n += 1.0
		_starts.armed += 1.0 if slots > 0 else 0.0
		_starts.fresh += 0.0 if track.had else 1.0
		_starts.slots += slots
		_starts.offense += int(bot.get("offense", slots))
	track.quiet = 0.0


func _supply_by_area() -> Dictionary:
	var result: Dictionary = {}
	for area: String in _supply_total:
		result[area] = _ratio(_supply_avail.get(area, 0.0), _supply_total[area])
	return result


func _hits_per_shot() -> Dictionary:
	var result: Dictionary = {}
	for id: String in _fired:
		result[id] = snappedf(float(_hits.get(id, 0.0)) / float(_fired[id]), 0.01)
	return result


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


func _ratio(part: float, whole: float) -> float:
	return snappedf(part / maxf(whole, 0.001), 0.001)


func _sum(table: Dictionary) -> float:
	var total: float = 0.0
	for key: String in table:
		total += float(table[key])
	return total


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
