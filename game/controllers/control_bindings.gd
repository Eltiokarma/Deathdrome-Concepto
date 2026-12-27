class_name ControlBindings
extends RefCounted
## Remapeo de controles (docs/05 §5): traduce entre el InputMap y lo que se guarda en los
## ajustes. Se guarda solo lo cambiado, como acción → dispositivo → lista de códigos cortos
## («key:87», «mouse:1», «button:0», «axis:5:1»). Los valores de fábrica son los del proyecto.

enum Device { KEYBOARD, PAD }

const DEVICES: Array[String] = ["keyboard", "pad"]
## Acciones que se pueden cambiar, en el orden de docs/05 §6, con su nombre en pantalla.
const ACTIONS := {
	&"accelerate": "Acelerar", &"brake": "Frenar", &"steer_left": "Girar a la izquierda",
	&"steer_right": "Girar a la derecha", &"jump": "Saltar / planear", &"laser": "Láser",
	&"secondary": "Secundaria", &"previous_secondary": "Secundaria anterior",
	&"next_secondary": "Secundaria siguiente", &"barrier": "Barrera",
	&"cycle_camera": "Cambiar cámara", &"look_back": "Mirar atrás", &"radar": "Radar ampliado",
	&"pause": "Pausa", &"reset_runner": "Desatascarse",
}
const AXIS_PRESS := 0.6
const KEY_NAMES := {
	KEY_SPACE: "Espacio", KEY_ENTER: "Enter", KEY_ESCAPE: "Esc", KEY_TAB: "Tab",
	KEY_CTRL: "Ctrl", KEY_SHIFT: "Mayús", KEY_ALT: "Alt", KEY_BACKSPACE: "Retroceso",
	KEY_LEFT: "←", KEY_RIGHT: "→", KEY_UP: "↑", KEY_DOWN: "↓",
}
const MOUSE_NAMES := {
	MOUSE_BUTTON_LEFT: "Clic izq.", MOUSE_BUTTON_RIGHT: "Clic der.",
	MOUSE_BUTTON_MIDDLE: "Clic central", MOUSE_BUTTON_WHEEL_UP: "Rueda ↑",
	MOUSE_BUTTON_WHEEL_DOWN: "Rueda ↓",
}
const BUTTON_NAMES := {
	JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
	JOY_BUTTON_BACK: "Back", JOY_BUTTON_START: "Start", JOY_BUTTON_LEFT_STICK: "Stick izq.",
	JOY_BUTTON_RIGHT_STICK: "Stick der.", JOY_BUTTON_LEFT_SHOULDER: "LB",
	JOY_BUTTON_RIGHT_SHOULDER: "RB", JOY_BUTTON_DPAD_UP: "Cruceta ↑",
	JOY_BUTTON_DPAD_DOWN: "Cruceta ↓", JOY_BUTTON_DPAD_LEFT: "Cruceta ←",
	JOY_BUTTON_DPAD_RIGHT: "Cruceta →",
}
const AXIS_NAMES := {
	"0:-1": "Stick izq. ←", "0:1": "Stick izq. →", "1:-1": "Stick izq. ↑", "1:1": "Stick izq. ↓",
	"2:-1": "Stick der. ←", "2:1": "Stick der. →", "3:-1": "Stick der. ↑", "3:1": "Stick der. ↓",
	"4:1": "LT", "5:1": "RT",
}


## Código corto de un evento, o "" si no se puede asignar. Esc queda para salir de los menús
## y las teclas de función, para las herramientas de desarrollo.
static func code_of(event: InputEvent) -> String:
	if event is InputEventKey:
		var key: int = event.physical_keycode if event.physical_keycode != 0 else event.keycode
		var reserved: bool = key == KEY_NONE or (key >= KEY_F1 and key <= KEY_F35)
		return "" if reserved else "key:%d" % key
	if event is InputEventMouseButton:
		return "mouse:%d" % event.button_index
	if event is InputEventJoypadButton:
		return "button:%d" % event.button_index
	if event is InputEventJoypadMotion and absf(event.axis_value) >= AXIS_PRESS:
		return "axis:%d:%d" % [event.axis, signi(roundi(event.axis_value))]
	return ""


## Evento de un código corto, o null si el código no vale.
static func event_of(code: String) -> InputEvent:
	var parts: PackedStringArray = code.split(":")
	if parts.size() < 2 or not parts[1].is_valid_int():
		return null
	var number: int = parts[1].to_int()
	match parts[0]:
		"key":
			var key := InputEventKey.new()
			key.physical_keycode = number as Key
			return key if number > 0 else null
		"mouse":
			var click := InputEventMouseButton.new()
			click.button_index = number as MouseButton
			return click if number > 0 and number <= MOUSE_BUTTON_XBUTTON2 else null
		"button":
			var button := InputEventJoypadButton.new()
			button.device = -1
			button.button_index = number as JoyButton
			return button if number >= 0 and number < JOY_BUTTON_MAX else null
		"axis":
			if parts.size() != 3 or parts[2] not in ["1", "-1"] or number < 0 \
					or number >= JOY_AXIS_MAX:
				return null
			var axis := InputEventJoypadMotion.new()
			axis.device = -1
			axis.axis = number as JoyAxis
			axis.axis_value = parts[2].to_float()
			return axis
	return null


static func device_of(code: String) -> Device:
	return Device.PAD if code.begins_with("button") or code.begins_with("axis") \
			else Device.KEYBOARD


static func default_codes(action: StringName, device: Device) -> Array[String]:
	var setting: Dictionary = ProjectSettings.get_setting("input/%s" % action)
	return browser_safe(_codes(setting.events, device), OS.has_feature("web"))


## En el navegador Ctrl + W cierra la pestaña, y son Barrera y Acelerar: allí Ctrl es Mayús.
static func browser_safe(list: Array[String], web: bool) -> Array[String]:
	var ctrl: int = list.find("key:%d" % KEY_CTRL)
	if web and ctrl >= 0:
		list[ctrl] = "key:%d" % KEY_SHIFT
	return list


## Códigos vigentes de una acción.
static func codes(action: StringName, device: Device) -> Array[String]:
	return _codes(InputMap.action_get_events(action), device)


## Cambios válidos dentro de `value`; lo que no se entienda se descarta. null si no es un
## diccionario. Una acción nunca queda sin control: una lista vacía no vale.
static func sanitize(value: Variant) -> Variant:
	if not value is Dictionary:
		return null
	var clean: Dictionary = {}
	for action: StringName in ACTIONS:
		var saved: Variant = value.get(String(action))
		if not saved is Dictionary:
			continue
		for device: Device in [Device.KEYBOARD, Device.PAD]:
			var list: Variant = saved.get(DEVICES[device])
			var good: Array[String] = []
			if list is Array:
				for code: Variant in list:
					if code is String and event_of(code) != null and device_of(code) == device:
						good.append(code)
			if not good.is_empty():
				clean.get_or_add(String(action), {})[DEVICES[device]] = good
	return clean


## Lleva los cambios al InputMap; lo que no cambia queda como en el proyecto.
static func apply(changes: Dictionary) -> void:
	for action: StringName in ACTIONS:
		InputMap.action_erase_events(action)
		for device: Device in [Device.KEYBOARD, Device.PAD]:
			var changed: Dictionary = changes.get(String(action), {})
			for code: String in changed.get(DEVICES[device], default_codes(action, device)):
				InputMap.action_add_event(action, event_of(code))


## Cambios que resultan de poner `code` como único control de `action` en su dispositivo. Si
## otra acción lo usaba, lo suelta; y si se quedaría sin ninguno, recibe el que se dejó.
static func rebound(changes: Dictionary, action: StringName, code: String) -> Dictionary:
	var result: Dictionary = changes.duplicate(true)
	var device: Device = device_of(code)
	var before: Array[String] = codes(action, device)
	for other: StringName in ACTIONS:
		var held: Array[String] = codes(other, device)
		if other == action or not held.has(code):
			continue
		held.erase(code)
		_put(result, other, device, held if not held.is_empty() else before)
	_put(result, action, device, [code] as Array[String])
	return result


## Acción que hoy usa `code`, o &"" si ninguna.
static func owner_of(code: String) -> StringName:
	for action: StringName in ACTIONS:
		if codes(action, device_of(code)).has(code):
			return action
	return &""


## Nombre en pantalla de los controles de una acción: «J / Clic izq.».
static func label(action: StringName, device: Device = Device.KEYBOARD) -> String:
	var names: Array[String] = []
	for code: String in codes(action, device):
		names.append(code_name(code))
	return " / ".join(names)


static func code_name(code: String) -> String:
	var event: InputEvent = event_of(code)
	if event is InputEventKey:
		if KEY_NAMES.has(event.physical_keycode):
			return _translated(KEY_NAMES[event.physical_keycode])
		# La tecla física en la distribución del jugador: en un AZERTY, la W se llama Z.
		var shown: int = 0
		if DisplayServer.get_name() != "headless":
			shown = DisplayServer.keyboard_get_keycode_from_physical(event.physical_keycode)
		return OS.get_keycode_string(shown if shown != 0 else event.physical_keycode)
	if event is InputEventMouseButton:
		return _translated(MOUSE_NAMES.get(event.button_index, "Ratón %d")).replace(
				"%d", str(event.button_index))
	if event is InputEventJoypadButton:
		return _translated(BUTTON_NAMES.get(event.button_index, "Botón %d")).replace(
				"%d", str(event.button_index))
	return _translated(AXIS_NAMES.get(code.trim_prefix("axis:"), code))


static func _translated(text: String) -> String:
	return TranslationServer.translate(text)


static func _put(changes: Dictionary, action: StringName, device: Device,
		list: Array[String]) -> void:
	changes.get_or_add(String(action), {})[DEVICES[device]] = list.duplicate()


static func _codes(events: Array, device: Device) -> Array[String]:
	var result: Array[String] = []
	for event: InputEvent in events:
		var code: String = code_of(event)
		if code != "" and device_of(code) == device:
			result.append(code)
	return result
