class_name CombatHeat
extends RefCounted
## Ruido de combate del Dominio: dónde se está peleando ahora. El BotDirector lo alimenta con
## los hechos de EventBus (daño, secundarias, bajas, torres) y los bots sin blanco van hacia el
## foco que más les conviene. Cada hecho suma calor en su posición; los que caen cerca de un
## foco se funden con él (el foco se desplaza hacia lo más reciente) y el calor se enfría con
## vida media `ai.heat.half_life_s`. No guarda quién peleó: solo dónde y cuánto.

## Cada foco: {position: Vector3, heat: float}.
var _foci: Array[Dictionary] = []


## Suma `amount` de calor en `position`. Cantidades no positivas o no finitas se ignoran.
func add(position: Vector3, amount: float) -> void:
	if not is_finite(amount) or amount <= 0.0 or not position.is_finite():
		return
	var radius: float = Balance.get_f("ai.heat.merge_radius_m")
	var nearest: Dictionary = {}
	var nearest_distance: float = radius
	for focus: Dictionary in _foci:
		var distance: float = _flat_distance(focus.position, position)
		if distance <= nearest_distance:
			nearest = focus
			nearest_distance = distance
	if nearest.is_empty():
		_foci.append({"position": position, "heat": amount})
		return
	var total: float = float(nearest.heat) + amount
	nearest.position = (nearest.position as Vector3).lerp(position, amount / total)
	nearest.heat = total


## Enfría todos los focos y olvida los que ya no se oyen.
func tick(delta: float) -> void:
	if not is_finite(delta) or delta <= 0.0:
		return
	var keep: float = pow(0.5, delta / maxf(0.01, Balance.get_f("ai.heat.half_life_s")))
	var forget: float = Balance.get_f("ai.heat.min_heat") * 0.5
	for index: int in range(_foci.size() - 1, -1, -1):
		_foci[index].heat = float(_foci[index].heat) * keep
		if _foci[index].heat < forget:
			_foci.remove_at(index)


## Focos audibles (calor ≥ `ai.heat.min_heat`), copias: {position, heat}.
func foci() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var limit: float = Balance.get_f("ai.heat.min_heat")
	for focus: Dictionary in _foci:
		if focus.heat >= limit:
			result.append(focus.duplicate())
	return result


func clear() -> void:
	_foci.clear()


## Índice del foco más conveniente: el de mayor calor / (ruta + `ai.heat.distance_bias_m`).
## `routes[i]` es la longitud de ruta hasta `candidates[i]` (INF = inalcanzable). −1 si ninguno.
static func choose(candidates: Array[Dictionary], routes: Array[float]) -> int:
	var bias: float = maxf(1.0, Balance.get_f("ai.heat.distance_bias_m"))
	var best: int = -1
	var best_score: float = 0.0
	for index: int in range(mini(candidates.size(), routes.size())):
		if not is_finite(routes[index]):
			continue
		var score: float = float(candidates[index].heat) / (routes[index] + bias)
		if score > best_score:
			best = index
			best_score = score
	return best


func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
