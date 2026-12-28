extends Node
## Capturas del Dominio 1 desde cámaras fijas (`art/domain_01/cameras.json`) y recuento de lo
## que se dibuja en cada una. Con `--greybox` salen las cajas de antes, para comparar.
##   godot --path game res://tools/domain_shots.tscn -- --out=/ruta [--zone=1]
## Opciones: `--greybox` y `--no-signs`.
## `--no-signs` quita los letreros: la zona se tiene que reconocer sola.

const CAMERAS := "res://../art/domain_01/cameras.json"


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var out: String = "user://"
	var zone: String = ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.get_slice("=", 1)
		elif arg.begins_with("--zone="):
			zone = arg.get_slice("=", 1)
	var shots: Array = JSON.parse_string(FileAccess.get_file_as_string(
			ProjectSettings.globalize_path(CAMERAS)))
	var level: Node3D = load("res://levels/domain_01/penal_altiplano_sandbox.tscn").instantiate()
	add_child(level)
	for _frame: int in 6:
		await get_tree().physics_frame
	for layer: Node in level.find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).visible = false
	if "--no-signs" in OS.get_cmdline_user_args():
		for label: Node in level.find_children("*", "Label3D", true, false):
			(label as Label3D).layers = 0
	var greybox: PenalAltiplanoGreybox = level.get_node("Greybox")
	for gate: int in greybox.GATES:
		greybox.set_gate_open(gate, true)
	var camera := Camera3D.new()
	camera.fov = 60.0
	camera.far = 600.0
	level.add_child(camera)
	for shot: Dictionary in shots:
		if zone != "" and str(int(shot.zone)) != zone:
			continue
		camera.global_position = _world(greybox, shot.zone, shot.at)
		camera.look_at(_world(greybox, shot.zone, shot.to))
		camera.make_current()
		_aerial(level, greybox, camera, shot.get("aerial", false))
		# Con `--greybox` no hay arte ni aire que mezclar.
		var art: Node = greybox.get_node_or_null("Art")
		if art != null:
			for life: Node in art.get_children(true):
				if life is DomainLife:
					(life as DomainLife).blend_air(1.0)
		for _frame: int in 3:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, shot.name])
		print("%-22s llamadas %4d  triángulos %6d" % [shot.name,
				Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
				Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
	get_tree().quit()


## Vista de todo el Dominio: sin techos ni niebla.
func _aerial(level: Node, greybox: PenalAltiplanoGreybox, camera: Camera3D, on: bool) -> void:
	greybox.set_ceilings_visible(not on)
	camera.far = 1600.0 if on else 600.0
	for world: Node in level.find_children("*", "WorldEnvironment", true, false):
		(world as WorldEnvironment).environment.fog_enabled = not on


## [u, d, altura] en la sala `zone`; en el hub (0), [x, z, altura].
func _world(greybox: PenalAltiplanoGreybox, zone: int, at: Array) -> Vector3:
	var flat := Vector2(at[0], at[1])
	if zone > 0:
		flat = greybox.room_point(at[0], at[1], zone)
	return Vector3(flat.x, at[2], flat.y)
