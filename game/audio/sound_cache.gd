class_name SoundCache
extends RefCounted
## Caché única del audio sintetizado. La llenan el hilo de SoundBank y, si algo se pide antes
## de tiempo, el hilo principal: por eso lleva cerrojo. Cada clave se guarda una sola vez.

static var _items: Dictionary = {}
static var _lock := Mutex.new()


## Lo guardado en `key`; si no está, `render` lo fabrica (fuera del cerrojo) y se guarda.
static func fetch(key: StringName, render: Callable) -> Variant:
	var found: Variant = peek(key)
	if found != null:
		return found
	var made: Variant = render.call()
	if made == null:
		return null
	_lock.lock()
	if not _items.has(key):
		_items[key] = made
	made = _items[key]
	_lock.unlock()
	return made


## Lo guardado en `key` o null, sin fabricar nada.
static func peek(key: StringName) -> Variant:
	_lock.lock()
	var found: Variant = _items.get(key)
	_lock.unlock()
	return found
