extends Node
## Un Runner visto con la cámara de persecución de verdad (`camera.near` de Balance), quieto en
## varios sitios del Dominio 1. Sirve para comparar dos versiones del mismo modelo.
##   xvfb-run -a godot --path game --audio-driver Dummy --resolution 1920x1080 \
##       res://tools/runner_chase_shots.tscn -- --out=/ruta --ids=puma,supay
## `--mask` lo saca en negro sobre blanco, a la distancia de cámara y a 12 y 30 m.
## `--yaw=grados` lo gira; `--dist=30` aleja la cámara;
## `--spots=hub,sala4` elige sitios; `--brake` enciende el freno.

const SPOTS: Array[Dictionary] = [
	{"name": "hub", "zone": 0, "at": [4, 26], "to": [0, 0]},
	{"name": "sala1", "zone": 1, "at": [-7, 32], "to": [-7, 100]},
	{"name": "sala4", "zone": 4, "at": [-52, 66], "to": [0, 108]},
	{"name": "horno", "zone": 7, "at": [36, 38], "to": [-8, 80]},
]
const FAR_M: Array[float] = [3.6, 12.0, 30.0]

var _options: Dictionary = {}


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		_options[arg.get_slice("=", 0)] = arg.get_slice("=", 1)
	_run.call_deferred()


func _run() -> void:
	var out: String = _options.get("--out", "user://")
	var ids: PackedStringArray = str(_options.get("--ids", "puma")).split(",")
	var far: float = float(_options.get("--dist", Balance.get_f("camera.near.distance_m")))
	var yaw: float = deg_to_rad(float(_options.get("--yaw", "0")))
	var camera := Camera3D.new()
	camera.fov = Balance.get_f("camera.fov_vertical_deg")
	camera.far = 600.0
	add_child(camera)
	if "--mask" in _options:
		await _masks(out, ids, camera, yaw)
		get_tree().quit()
		return
	var level: Node3D = load("res://levels/domain_01/penal_altiplano_sandbox.tscn").instantiate()
	add_child(level)
	for _frame: int in 6:
		await get_tree().physics_frame
	for layer: Node in level.find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).visible = false
	for runner: Node in level.find_children("*", "CharacterBody3D", true, false):
		(runner as Node3D).visible = false
	var greybox: PenalAltiplanoGreybox = level.get_node("Greybox")
	var wanted: PackedStringArray = str(_options.get("--spots", "hub,sala1,sala4,horno")).split(",")
	for id: String in ids:
		var model: Node3D = _model(id)
		for spot: Dictionary in SPOTS:
			if not wanted.has(spot.name):
				continue
			var at: Vector3 = _ground(level, _world(greybox, spot.zone, spot.at))
			var to: Vector3 = _world(greybox, spot.zone, spot.to)
			model.global_position = at
			model.look_at(Vector3(to.x, at.y, to.z))
			_chase(camera, model.global_transform, far)
			model.rotate_y(yaw)
			await _shoot("%s/%s_%s.png" % [out, id, spot.name])
		model.queue_free()
	get_tree().quit()


func _model(id: String) -> Node3D:
	var model: Node3D = RunnerModel.build(id)
	add_child(model)
	if "--brake" in _options:
		for material: ShaderMaterial in (model.get_node("Pose") as RunnerPose).materials:
			material.set_shader_parameter(&"brake", 1.0)
	return model


## Igual que `RunnerCamera` en modo cercano, con el brazo sin acortar.
func _chase(camera: Camera3D, seat: Transform3D, distance_m: float) -> void:
	camera.global_transform = seat
	camera.global_position += (
			Vector3.UP * Balance.get_f("camera.near.height_m") + seat.basis.z * distance_m)
	camera.rotate_object_local(Vector3.RIGHT, deg_to_rad(Balance.get_f("camera.near.pitch_deg")))
	camera.make_current()


func _shoot(path: String) -> void:
	for _frame: int in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print(path)


func _masks(out: String, ids: PackedStringArray, camera: Camera3D, yaw: float) -> void:
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color.WHITE
	add_child(world)
	var black := StandardMaterial3D.new()
	black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	black.albedo_color = Color.BLACK
	for id: String in ids:
		var model: Node3D = RunnerModel.build_with_color(id, Color.BLACK, true)
		(model.get_node(RunnerModel.MESH_NODE) as MeshInstance3D).material_override = black
		add_child(model)
		model.rotation.y = yaw
		for far: float in FAR_M:
			_chase(camera, Transform3D.IDENTITY, far)
			await _shoot("%s/%s_negro_%02d.png" % [out, id, roundi(far)])
		model.free()


func _ground(level: Node3D, at: Vector3) -> Vector3:
	var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 3.0, at + Vector3.DOWN * 5.0, 1)
	var hit: Dictionary = level.get_world_3d().direct_space_state.intersect_ray(query)
	return hit.get("position", at)


## [u, d] en la sala `zone`; en el hub (0), [x, z].
func _world(greybox: PenalAltiplanoGreybox, zone: int, at: Array) -> Vector3:
	var flat := Vector2(at[0], at[1])
	if zone > 0:
		flat = greybox.room_point(at[0], at[1], zone)
	return Vector3(flat.x, 0.0, flat.y)
