extends GutHookScript
## Antes de la primera prueba (`pre_run_script` de `.gutconfig.json`): los ajustes y la partida
## guardada del usuario salen de archivos propios de las pruebas, vacíos. Así ninguna prueba
## depende de lo que se haya hecho en el juego en esa máquina (con la ayuda tras tres muertes
## apagada fallaba test_bot_mercy) ni puede escribir en los datos de verdad.

const TEST_SETTINGS := "user://test_user_settings.json"
const TEST_SAVE := "user://test_save.json"


func run() -> void:
	for path: String in [TEST_SETTINGS, TEST_SAVE]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	UserSettings.path = TEST_SETTINGS
	UserSettings.load_from_disk()
	UserSettings.apply()
	GameState.path = TEST_SAVE
	GameState.load_from_disk()
