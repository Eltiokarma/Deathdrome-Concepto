extends Node
## Hoja de contactos de siluetas (docs/03_RUNNERS.md §3, regla 1): los ocho Runners en gris,
## de perfil, en tres cuartos traseros y reducidos al tamaño que tienen a 40 m en 640×360.
##
## Necesita render (en headless no pinta nada):
##   xvfb-run -a godot --path game --audio-driver Dummy \
##       --scene res://tools/runner_contact_sheet.tscn -- --out=/ruta/hoja.png
## Con `--color` pinta los modelos como en partida (color, emisión y contorno).

const SHEET_SIZE := Vector2i(1600, 600)
const CELL_M := 2.9
const ROWS := 3
const GREY := Color(0.78, 0.78, 0.78)
const BACKGROUND := Color(0.09, 0.1, 0.12)
const PROFILE_YAW_DEG := 90.0
const QUARTER_YAW_DEG := 55.0
const QUARTER_TILT_DEG := 25.0
## Píxeles por metro a 40 m con 360 px de alto y 60° de campo vertical.
const FAR_PX_PER_M := 7.8
const WARMUP_FRAMES := 4
const DEFAULT_OUT := "user://runner_contact_sheet.png"

var _sheet: SubViewport


func _ready() -> void:
	# Viewport propio: el tamaño de la hoja no depende de la ventana ni del estirado del proyecto.
	_sheet = SubViewport.new()
	_sheet.size = SHEET_SIZE
	_sheet.own_world_3d = true
	_sheet.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_sheet)
	var stage := Node3D.new()
	_sheet.add_child(stage)
	_add_environment(stage)
	var ids: Array[StringName] = RunnerModel.ids()
	for index: int in ids.size():
		var x: float = (float(index) - float(ids.size() - 1) * 0.5) * CELL_M
		var profile := Basis(Vector3.UP, deg_to_rad(PROFILE_YAW_DEG))
		var quarter: Basis = (
			Basis(Vector3.RIGHT, deg_to_rad(QUARTER_TILT_DEG))
			* Basis(Vector3.UP, deg_to_rad(QUARTER_YAW_DEG))
		)
		_place(stage, ids[index], Vector3(x, CELL_M, 0), profile)
		_place(stage, ids[index], Vector3(x, 0, 0), quarter)
		_label(String(ids[index]), index)
	for frame: int in WARMUP_FRAMES:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var sheet: Image = _sheet.get_texture().get_image()
	_add_far_row(sheet, ids.size())
	var out: String = DEFAULT_OUT
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--out="):
			out = argument.trim_prefix("--out=")
	var error: Error = sheet.save_png(out)
	print("Hoja de contactos: %s (%s)" % [ProjectSettings.globalize_path(out), error_string(error)])
	get_tree().quit(0 if error == OK else 1)


func _add_environment(stage: Node3D) -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = BACKGROUND
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color.WHITE
	environment.ambient_light_energy = 0.35
	var world := WorldEnvironment.new()
	world.environment = environment
	stage.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 25, 0)
	stage.add_child(sun)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera.size = CELL_M * ROWS
	camera.position = Vector3(0, 0, 20)
	stage.add_child(camera)
	camera.current = true


func _place(stage: Node3D, id: StringName, origin: Vector3, facing: Basis) -> void:
	var in_color: bool = OS.get_cmdline_user_args().has("--color")
	var model: Node3D = (
		RunnerModel.build(id) if in_color else RunnerModel.build_with_color(id, GREY, true)
	)
	# Gira alrededor del centro de su caja para que cada vista quede centrada en su celda.
	var center: Vector3 = RunnerModel.bounds(model).get_center()
	model.transform = Transform3D(facing, origin - facing * center)
	stage.add_child(model)


func _label(text: String, column: int) -> void:
	var label := Label.new()
	label.text = text
	@warning_ignore("integer_division")
	label.position = Vector2(column * SHEET_SIZE.x / 8 + 8, 4)
	_sheet.add_child(label)


## Tercera fila: la vista en tres cuartos reducida a escala de 40 m y ampliada sin filtrar.
func _add_far_row(sheet: Image, columns: int) -> void:
	@warning_ignore("integer_division")
	var cell: int = SHEET_SIZE.x / columns
	var far_px: int = int(round(CELL_M * FAR_PX_PER_M))
	for column: int in columns:
		var tile: Image = sheet.get_region(Rect2i(column * cell, cell, cell, cell))
		tile.resize(far_px, far_px, Image.INTERPOLATE_LANCZOS)
		tile.resize(cell, cell, Image.INTERPOLATE_NEAREST)
		sheet.blit_rect(tile, Rect2i(0, 0, cell, cell), Vector2i(column * cell, cell * 2))
