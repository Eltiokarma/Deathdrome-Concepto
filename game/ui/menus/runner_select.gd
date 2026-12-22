class_name RunnerSelect
extends Control
## Selección de Runner: vista 3D girando, nombre, significado y stats en barras.
## Izquierda/derecha cambia, aceptar confirma, cancelar vuelve. No toca ninguna partida.

signal confirmed(runner_id: StringName)
signal cancelled

const RUNNER_SCENE := preload("res://entities/runner/runner.tscn")
const STAT_LABELS := {
	"speed": "VELOCIDAD", "armor": "BLINDAJE", "handling": "MANEJO", "weapons": "ARMAS",
}
const SPIN_DEG_S := 45.0
const PIP_SIZE := Vector2(58, 20)
const PIP_OFF := Color(0.16, 0.19, 0.25)

var ids: Array[StringName] = []
var index: int = 0
var model: Node3D
var pivot: Node3D
var name_label: Label
var meaning_label: Label
var detail_label: Label
var counter_label: Label
var go_button: Button
var _pips: Dictionary = {}
var _body_material := StandardMaterial3D.new()


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	ids = Balance.runner_ids()
	_build_view()
	_build_card()
	_build_actions()
	_refresh()


func _process(delta: float) -> void:
	if is_visible_in_tree():
		pivot.rotate_y(deg_to_rad(SPIN_DEG_S) * delta)


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event.is_action_pressed("ui_left", true):
		step(-1)
	elif event.is_action_pressed("ui_right", true):
		step(1)
	elif event.is_action_pressed("ui_cancel"):
		cancelled.emit()
	else:
		return
	get_viewport().set_input_as_handled()


## Abre la selección en el Runner pedido (o en el primero si no existe).
func open(runner_id: StringName = &"") -> void:
	index = maxi(ids.find(runner_id), 0)
	_refresh()
	show()
	go_button.grab_focus()


func step(direction: int) -> void:
	index = posmod(index + direction, ids.size())
	_refresh()


func current_id() -> StringName:
	return ids[index]


## Puntos encendidos en la barra de un stat (lo que ve el jugador).
func shown_points(stat: String) -> int:
	var lit: int = 0
	for pip: ColorRect in _pips[stat]:
		if pip.color != PIP_OFF:
			lit += 1
	return lit


func confirm() -> void:
	confirmed.emit(current_id())


func _refresh() -> void:
	var stats: RunnerStats = Balance.runner(current_id())
	var card: Dictionary = Balance.runner_card(current_id())
	name_label.text = stats.display_name.to_upper()
	name_label.add_theme_color_override("font_color", stats.color)
	meaning_label.text = "«%s»" % card.meaning if card.meaning != "" else ""
	for stat: String in _pips:
		for point: int in range(_pips[stat].size()):
			_pips[stat][point].color = stats.color if point < int(card[stat]) else PIP_OFF
	detail_label.text = (
		"Vel. máx. %.1f m/s   ·   Aceleración %.1f s\n"
		+ "Integridad %.0f PI   ·   Giro %.0f°/s\n"
		+ "Láser ×%.2f   ·   Barrera %.0f"
	) % [stats.max_speed_mps, stats.accel_time_s, stats.max_integrity, stats.turn_rate_deg_s,
		stats.laser_mult, stats.barrier_energy]
	counter_label.text = "%d / %d" % [index + 1, ids.size()]
	_body_material.albedo_color = stats.color


## Copia solo las mallas de `Model` leyendo la escena del Runner, sin instanciarla: así no
## corre su lógica ni se crean sus componentes.
func _model_from_scene() -> Node3D:
	var result := Node3D.new()
	result.name = "Model"
	var state: SceneState = RUNNER_SCENE.get_state()
	for node: int in range(state.get_node_count()):
		if str(state.get_node_path(node, true)) != "./Model":
			continue
		var part: Node = ClassDB.instantiate(state.get_node_type(node))
		part.name = state.get_node_name(node)
		for property: int in range(state.get_node_property_count(node)):
			part.set(state.get_node_property_name(node, property),
					state.get_node_property_value(node, property))
		result.add_child(part)
	return result


func _build_view() -> void:
	var container := SubViewportContainer.new()
	container.name = "View"
	container.stretch = true
	container.position = Vector2(70, 130)
	container.size = Vector2(560, 440)
	add_child(container)
	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_4X
	container.add_child(viewport)
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = MenuStyle.PANEL
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.75, 0.8, 0.9)
	environment.ambient_light_energy = 0.7
	var world := WorldEnvironment.new()
	world.environment = environment
	viewport.add_child(world)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-45, 35, 0)
	viewport.add_child(light)
	var camera := Camera3D.new()
	camera.fov = 40.0
	viewport.add_child(camera)
	camera.look_at_from_position(Vector3(0, 1.5, 3.9), Vector3(0, 0.42, 0))
	var floor_mesh := CylinderMesh.new()
	floor_mesh.top_radius = 1.5
	floor_mesh.bottom_radius = 1.5
	floor_mesh.height = 0.06
	var floor_material := StandardMaterial3D.new()
	floor_material.albedo_color = Color(0.17, 0.2, 0.26)
	floor_mesh.material = floor_material
	var floor_disc := MeshInstance3D.new()
	floor_disc.mesh = floor_mesh
	floor_disc.position.y = -0.03
	viewport.add_child(floor_disc)
	pivot = Node3D.new()
	pivot.rotation.y = deg_to_rad(140.0)
	viewport.add_child(pivot)
	model = _model_from_scene()
	_body_material.roughness = 0.7
	(model.get_node("Body") as MeshInstance3D).material_override = _body_material
	pivot.add_child(model)


func _build_card() -> void:
	var title: Label = MenuStyle.label("ELIGE TU RUNNER", MenuStyle.HEADING_SIZE,
			MenuStyle.ACCENT)
	title.position = Vector2(70, 44)
	add_child(title)
	var card := VBoxContainer.new()
	card.name = "Card"
	card.position = Vector2(700, 130)
	card.custom_minimum_size = Vector2(510, 0)
	card.add_theme_constant_override("separation", 10)
	add_child(card)
	name_label = MenuStyle.label("", 64)
	card.add_child(name_label)
	meaning_label = MenuStyle.label("", MenuStyle.BUTTON_SIZE, MenuStyle.DIM)
	card.add_child(meaning_label)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 12)
	card.add_child(gap)
	for stat: String in STAT_LABELS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var caption: Label = MenuStyle.label(STAT_LABELS[stat], 20)
		caption.custom_minimum_size = Vector2(160, 0)
		row.add_child(caption)
		var pips: Array[ColorRect] = []
		for _point: int in range(BalanceCatalog.MAX_STAT_POINTS):
			var pip := ColorRect.new()
			pip.custom_minimum_size = PIP_SIZE
			pip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			pip.color = PIP_OFF
			row.add_child(pip)
			pips.append(pip)
		_pips[stat] = pips
		card.add_child(row)
	var gap_below := Control.new()
	gap_below.custom_minimum_size = Vector2(0, 12)
	card.add_child(gap_below)
	detail_label = MenuStyle.label("", 18, MenuStyle.DIM)
	card.add_child(detail_label)


func _build_actions() -> void:
	var row := HBoxContainer.new()
	row.name = "Actions"
	row.position = Vector2(70, 596)
	row.add_theme_constant_override("separation", 14)
	add_child(row)
	var previous: Button = _side_button("<  Anterior", step.bind(-1))
	row.add_child(previous)
	counter_label = MenuStyle.label("", MenuStyle.BUTTON_SIZE, MenuStyle.DIM)
	counter_label.custom_minimum_size = Vector2(70, 0)
	counter_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(counter_label)
	row.add_child(_side_button("Siguiente  >", step.bind(1)))
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(150, 0)
	row.add_child(gap)
	go_button = MenuStyle.button("¡VAMOS!")
	go_button.pressed.connect(confirm)
	row.add_child(go_button)
	row.add_child(_side_button("Volver", func() -> void: cancelled.emit()))
	var hint: Label = MenuStyle.label(
			"← → / cruceta: cambiar Runner   ·   Enter / A: empezar   ·   Esc / B: volver",
			MenuStyle.HINT_SIZE, MenuStyle.DIM)
	hint.position = Vector2(70, 664)
	add_child(hint)


## Botones solo de ratón: el foco se queda en «¡VAMOS!» para que aceptar siempre empiece.
func _side_button(text: String, action: Callable) -> Button:
	var button: Button = MenuStyle.button(text)
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(action)
	return button
