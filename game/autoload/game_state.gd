class_name GameStateStore
extends Node
## PUR-065: avance de la campaña (autoload `GameState`): créditos, Dominios abiertos y mejor
## puntaje por Dominio. Vive en `user://save.json` con esquema versionado. No sabe de rondas:
## MatchFlow le dice cuándo se falla una o se termina un Dominio.
## Un archivo ausente, corrupto o de otra versión empieza de cero; el ilegible se aparta
## como `.bak` antes de escribir encima, para no perder un avance por un corte de luz.

signal changed()

const SCHEMA_VERSION: int = 1
const DEFAULT_PATH := "user://save.json"
const BACKUP_SUFFIX := ".bak"
const TEMP_SUFFIX := ".tmp"

var path: String = DEFAULT_PATH
var credits: int = 0
## Dominio más alto al que se ha llegado: están abiertos del 1 a este.
var highest_domain: int = 1
## Dominio → mejor puntaje total del jugador al completarlo.
var best_scores: Dictionary = {}


func _ready() -> void:
	load_from_disk()


## Partida nueva, sin tocar el disco.
func reset() -> void:
	credits = Balance.get_i("campaign.start_credits")
	highest_domain = 1
	best_scores = {}


func is_unlocked(domain: int) -> bool:
	return domain >= 1 and domain <= highest_domain


func best_score(domain: int) -> int:
	return best_scores.get(domain, 0)


## Empezar un Dominio. Quien cerró el juego en el Game Over vuelve con los créditos de salida.
func begin_domain() -> void:
	if credits <= 0:
		refill()


## Tras un Game Over se vuelve al inicio del Dominio con los créditos de salida (GDD §3.2).
func refill() -> void:
	credits = Balance.get_i("campaign.start_credits")
	_commit()


## Cobra una ronda fallida. Devuelve los créditos que quedan; 0 es Game Over.
func spend_failed_round() -> int:
	credits = maxi(0, credits - Balance.get_i("campaign.credit_cost_round_failed"))
	_commit()
	return credits


## Dominio terminado: abre el siguiente y guarda el puntaje si mejora.
func complete_domain(domain: int, score: int) -> void:
	highest_domain = clampi(maxi(highest_domain, domain + 1), 1, RoundManager.DOMAINS)
	if score > best_score(domain):
		best_scores[domain] = score
	_commit()


## Vuelve al Dominio y a los créditos de una contraseña. No cierra lo que ya estaba abierto.
## Devuelve {"domain", "credits"}, o vacío sin cambiar nada si la clave no es válida.
func restore(password: String) -> Dictionary:
	var data: Dictionary = DomainPassword.decode(password)
	if data.is_empty():
		return {}
	highest_domain = maxi(highest_domain, data.domain)
	credits = data.credits
	_commit()
	return data


## Lee la partida guardada. Devuelve si se pudo usar.
func load_from_disk() -> bool:
	reset()
	if not FileAccess.file_exists(path):
		return false
	var json := JSON.new()
	var text: String = FileAccess.get_file_as_string(path)
	if json.parse(text) != OK or not json.data is Dictionary or not _read(json.data):
		reset()
		push_warning("Partida guardada ilegible en %s: se empieza de cero y se aparta." % path)
		DirAccess.copy_absolute(path, path + BACKUP_SUFFIX)
		return false
	return true


## Escribe en un archivo aparte y lo pone en su sitio al final: un corte a mitad no deja
## la partida a medias.
func save() -> bool:
	var file: FileAccess = FileAccess.open(path + TEMP_SUFFIX, FileAccess.WRITE)
	if file == null:
		push_warning("No se pudo guardar la partida en %s." % path)
		return false
	var scores: Dictionary = {}
	for domain: int in best_scores:
		scores[str(domain)] = best_scores[domain]
	file.store_string(JSON.stringify({"schema": SCHEMA_VERSION, "credits": credits,
			"highest_domain": highest_domain, "best_scores": scores}, "\t"))
	file.close()
	return DirAccess.rename_absolute(path + TEMP_SUFFIX, path) == OK


func _commit() -> void:
	save()
	changed.emit()


func _read(data: Dictionary) -> bool:
	if _whole(data.get("schema"), 0, SCHEMA_VERSION) != SCHEMA_VERSION:
		return false
	credits = _whole(data.get("credits"), 0, Balance.get_i("campaign.max_credits"))
	highest_domain = _whole(data.get("highest_domain"), 1, RoundManager.DOMAINS)
	if credits < 0 or highest_domain < 0:
		return false
	var scores: Variant = data.get("best_scores", {})
	if scores is Dictionary:
		for key: Variant in scores:
			var points: int = _whole(scores[key], 0, 1 << 31)
			var domain: int = str(key).to_int()
			if points > 0 and domain >= 1 and domain <= RoundManager.DOMAINS:
				best_scores[domain] = points
	return true


## Entero dentro del rango (JSON lo trae como float), o −1 si no lo es.
func _whole(value: Variant, low: int, high: int) -> int:
	if not (value is float or value is int):
		return -1
	var number: float = value
	if is_nan(number) or number != floorf(number) or number < low or number > high:
		return -1
	return int(number)
