extends GutHookScript
## Antes de la primera prueba (`pre_run_script` de `.gutconfig.json`): los ajustes del usuario
## salen de un archivo propio de las pruebas, vacío. Así ninguna prueba depende de lo que se
## haya elegido en el juego en esa máquina (con la ayuda tras tres muertes apagada fallaba
## test_bot_mercy) ni puede escribir en los ajustes de verdad.

const TEST_PATH := "user://test_user_settings.json"


func run() -> void:
	if FileAccess.file_exists(TEST_PATH):
		DirAccess.remove_absolute(TEST_PATH)
	UserSettings.path = TEST_PATH
	UserSettings.load_from_disk()
	UserSettings.apply()
