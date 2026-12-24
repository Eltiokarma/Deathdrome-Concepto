class_name RunnerLetters
extends Node
## Modo daltónico (docs/05 §5): la inicial de cada rival flota sobre él, en su color y con
## contorno, para no distinguirlos solo por el color. Las ocho iniciales son distintas. No se
## ve a través de las paredes ni delata a un Runner camuflado.

const HEIGHT_M := 2.6
const FONT_SIZE: int = 96
## Con `fixed_size` la letra mide lo mismo en pantalla a cualquier distancia (unos 28 px).
const PIXEL_SIZE := 0.0007
const LABEL_NAME := "RunnerLetter"

var player: Runner


static func letter_of(runner: Runner) -> String:
	return runner.stats.display_name.left(1).to_upper()


func _process(_delta: float) -> void:
	refresh()


func refresh() -> void:
	var enabled: bool = UserSettings.flag(UserSettingsStore.RUNNER_LETTERS)
	for runner: Runner in get_tree().get_nodes_in_group("runners"):
		var label: Label3D = runner.get_node_or_null(LABEL_NAME)
		var wanted: bool = enabled and runner != player and runner.stats != null \
				and not runner.health.destroyed and not runner.health.cloaked
		if label == null and wanted:
			label = _make(runner)
		if label != null:
			label.visible = wanted


func _make(runner: Runner) -> Label3D:
	var label := Label3D.new()
	label.name = LABEL_NAME
	label.text = letter_of(runner)
	label.modulate = runner.stats.color
	label.outline_modulate = Color.BLACK
	label.outline_size = 24
	label.font_size = FONT_SIZE
	label.fixed_size = true
	label.pixel_size = PIXEL_SIZE
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position.y = HEIGHT_M
	runner.add_child(label)
	return label
