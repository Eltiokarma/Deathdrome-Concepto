class_name DomainPassword
extends RefCounted
## Contraseñas de Dominio (PUR-064/065): seis signos que guardan a qué Dominio se vuelve y
## con cuántos créditos. Sin estado ni archivo: la misma partida da siempre la misma clave.
##
## Formato: dos signos de dato y cuatro de control, de 5 bits cada uno. El dato es
## (Dominio − 1) × 16 + créditos, tapado con bits del control para que claves vecinas no se
## parezcan. El control es un FNV-1a del dato: una clave mal copiada no cuadra y se rechaza.
## No es un cifrado: evita errores al copiar, no trampas.

## Sin I, O, 0 ni 1, que se confunden al copiar a mano. Son 32: 5 bits por signo.
const ALPHABET := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
const LENGTH := 6
const CREDIT_SLOTS := 16
const DATA_BITS := 10
const CHECK_BITS := 20
const SALT := "PURGA/1"
const FNV_OFFSET := 2166136261
const FNV_PRIME := 16777619


## Clave «ABC-DEF» para volver a `domain` con `credits`; "" si no caben en una clave.
static func encode(domain: int, credits: int) -> String:
	if not _valid(domain, credits):
		return ""
	var data: int = (domain - 1) * CREDIT_SLOTS + credits
	var check: int = _check(data)
	var bits: int = ((data ^ (check & _mask(DATA_BITS))) << CHECK_BITS) | check
	var text: String = ""
	for index: int in range(LENGTH):
		text += ALPHABET[(bits >> (5 * (LENGTH - 1 - index))) & 31]
	return text.insert(LENGTH / 2, "-")


## {"domain", "credits"} de una clave válida; vacío si no lo es. Admite minúsculas, espacios
## y la clave sin guion.
static func decode(text: String) -> Dictionary:
	var clean: String = text.to_upper().replace("-", "").replace(" ", "")
	if clean.length() != LENGTH:
		return {}
	var bits: int = 0
	for index: int in range(LENGTH):
		var value: int = ALPHABET.find(clean[index])
		if value < 0:
			return {}
		bits = (bits << 5) | value
	var check: int = bits & _mask(CHECK_BITS)
	var data: int = (bits >> CHECK_BITS) ^ (check & _mask(DATA_BITS))
	var domain: int = data / CREDIT_SLOTS + 1
	var credits: int = data % CREDIT_SLOTS
	if _check(data) != check or not _valid(domain, credits):
		return {}
	return {"domain": domain, "credits": credits}


static func _valid(domain: int, credits: int) -> bool:
	return domain >= 1 and domain <= RoundManager.DOMAINS and credits >= 0 and (
			credits <= mini(Balance.get_i("campaign.max_credits"), CREDIT_SLOTS - 1))


static func _mask(bits: int) -> int:
	return (1 << bits) - 1


## Escrito aquí y no con `hash()`: la clave tiene que valer en cualquier versión del motor.
static func _check(data: int) -> int:
	var digest: int = FNV_OFFSET
	for byte: int in ("%s/%d" % [SALT, data]).to_utf8_buffer():
		digest = ((digest ^ byte) * FNV_PRIME) & 0xFFFFFFFF
	return (digest ^ (digest >> CHECK_BITS)) & _mask(CHECK_BITS)
