class_name BotDebugOverlay
extends Node3D
## docs/06 §5: capa de depuración de bots (F4). Solo LEE estado: etiqueta con estado, objetivo
## y dificultad sobre cada bot, línea de su ruta y cono de visión. Con la capa o `--bots-log`
## activos escribe una fila CSV por transición de estado en `user://logs/ai_<fecha>.csv`.

const CSV_HEADER := "bot,runner_id,difficulty,t,from,to,target"
## El cono real llega a 150 m; recortado se lee sin tapar la sala.
const CONE_DRAW_M := 30.0
const LABEL_HEIGHT_M := 2.6
const ROUTE_LIFT_M := 0.3

var director: BotDirector
var shown: bool = false
var logging: bool = false
## Ruta del CSV; vacía = `user://logs/ai_<fecha>.csv` al escribir la primera fila.
var log_path: String = ""
var rows_written: int = 0
var _labels: Dictionary = {}
var _brains: Dictionary = {}
var _lines := MeshInstance3D.new()
var _mesh := ImmediateMesh.new()


func _ready() -> void:
	_lines.mesh = _mesh
	_lines.top_level = true
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.no_depth_test = true
	_lines.material_override = material
	add_child(_lines)
	_set_visible(false)


func toggle() -> void:
	set_shown(not shown)


func set_shown(value: bool) -> void:
	shown = value
	_set_visible(shown)
	refresh()


## Etiquetas por bot (sin duplicar al añadir bots) y conexión del log de transiciones.
func refresh() -> void:
	if director == null:
		return
	for bot: Runner in director.bots:
		if not is_instance_valid(bot):
			continue
		var id: int = bot.get_instance_id()
		var brain: BotBrain = bot.controller as BotBrain
		if brain != null and not _brains.has(id):
			_brains[id] = brain
			brain.state_changed.connect(_on_state_changed.bind(bot))
		if not _labels.has(id):
			var label := Label3D.new()
			label.name = "Debug%s" % bot.name
			label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			label.no_depth_test = true
			label.pixel_size = 0.01
			label.font_size = 40
			label.visible = shown
			add_child(label)
			_labels[id] = label
	_update()


func label_for(bot: Runner) -> Label3D:
	return _labels.get(bot.get_instance_id()) as Label3D


func _process(_delta: float) -> void:
	if shown:
		_update()


func _update() -> void:
	if director == null:
		return
	_mesh.clear_surfaces()
	var drawing: bool = false
	for bot: Runner in director.bots:
		if not is_instance_valid(bot):
			continue
		var brain: BotBrain = bot.controller as BotBrain
		var label: Label3D = _labels.get(bot.get_instance_id()) as Label3D
		if brain == null or label == null:
			continue
		label.text = "%s · %s\n→ %s · dif %d" % [bot.name, brain.state_name(),
				brain.target.name if is_instance_valid(brain.target) else "—", brain.difficulty]
		label.modulate = bot.stats.color
		label.global_position = bot.global_position + Vector3.UP * LABEL_HEIGHT_M
		label.visible = shown and not bot.health.destroyed and bot.is_in_group("runners")
		if not label.visible:
			continue
		if not drawing:
			_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
			drawing = true
		_draw_route(bot, brain.route())
		_draw_cone(bot)
	if drawing:
		_mesh.surface_end()


func _draw_route(bot: Runner, route: PackedVector3Array) -> void:
	var previous: Vector3 = bot.global_position
	for point: Vector3 in route:
		_segment(previous, point, bot.stats.color)
		previous = point


func _draw_cone(bot: Runner) -> void:
	var origin: Vector3 = bot.global_position
	var forward := Vector3(-bot.global_basis.z.x, 0.0, -bot.global_basis.z.z).normalized()
	var half: float = deg_to_rad(Balance.get_f("ai.vision_half_angle_deg"))
	var reach: float = minf(CONE_DRAW_M, Balance.get_f("ai.vision_range_m"))
	var color := Color(1.0, 0.9, 0.2)
	var steps: int = 8
	var last: Vector3 = origin + forward.rotated(Vector3.UP, half) * reach
	_segment(origin, last, color)
	for step: int in range(1, steps + 1):
		var angle: float = lerpf(half, -half, float(step) / steps)
		var point: Vector3 = origin + forward.rotated(Vector3.UP, angle) * reach
		_segment(last, point, color)
		last = point
	_segment(origin, last, color)


func _segment(a: Vector3, b: Vector3, color: Color) -> void:
	_mesh.surface_set_color(color)
	_mesh.surface_add_vertex(a + Vector3.UP * ROUTE_LIFT_M)
	_mesh.surface_set_color(color)
	_mesh.surface_add_vertex(b + Vector3.UP * ROUTE_LIFT_M)


func _set_visible(value: bool) -> void:
	_lines.visible = value
	for label: Label3D in _labels.values():
		label.visible = value


func _on_state_changed(from: String, to: String, bot: Runner) -> void:
	if not (shown or logging) or not is_instance_valid(bot):
		return
	var brain: BotBrain = bot.controller as BotBrain
	if brain == null:
		return
	var t: float = brain.transitions[-1].t if not brain.transitions.is_empty() else 0.0
	var target: String = brain.target.name if is_instance_valid(brain.target) else ""
	_write_row([bot.name, bot.runner_id, str(brain.difficulty), "%.2f" % t, from, to, target])


func _write_row(fields: Array) -> void:
	if log_path.is_empty():
		var stamp: String = Time.get_datetime_string_from_system().replace(":", "-")
		log_path = "user://logs/ai_%s.csv" % stamp
	var file: FileAccess
	if FileAccess.file_exists(log_path):
		file = FileAccess.open(log_path, FileAccess.READ_WRITE)
		if file != null:
			file.seek_end()
	else:
		DirAccess.make_dir_recursive_absolute(log_path.get_base_dir())
		file = FileAccess.open(log_path, FileAccess.WRITE)
		if file != null:
			file.store_line(CSV_HEADER)
	if file == null:
		push_warning("BotDebugOverlay: no se pudo abrir %s" % log_path)
		return
	var cells: PackedStringArray = []
	for field: Variant in fields:
		cells.append(str(field).replace(",", ";"))
	file.store_line(",".join(cells))
	rows_written += 1
