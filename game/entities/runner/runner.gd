class_name Runner
extends CharacterBody3D
## Coordina stats, controlador y componentes. No consulta Input ni aplica daño.

const VISUAL_NODE := "Visual"

@export var runner_id: StringName = &"amaru"
var stats: RunnerStats
var current_integrity: float:
	get:
		return health.current if health != null else 0.0
var input_frame := InputFrame.new()
var last_input := InputFrame.new()
var controller: RunnerController

@onready var health: HealthComponent = $HealthComponent
@onready var barrier: BarrierWeapon = $BarrierWeapon
@onready var laser: LaserWeapon = $LaserWeapon
@onready var motor: RunnerMotor = $RunnerMotor
@onready var model: Node3D = $Model
@onready var inventory: InventoryComponent = $InventoryComponent
@onready var secondary: SecondaryWeapon = $SecondaryWeapon
@onready var missile_lock: MissileLock = $MissileLock
@onready var status: RunnerStatus = $RunnerStatus


func _ready() -> void:
	add_to_group("runners")
	controller = get_node_or_null("PlayerInput") as RunnerController
	setup(runner_id)
	floor_max_angle = deg_to_rad(Balance.get_f("movement.floor_max_angle_deg"))
	floor_snap_length = Balance.get_f("movement.floor_snap_m")
	floor_constant_speed = true


func setup(id: StringName) -> void:
	var next: RunnerStats = Balance.runner(id)
	if next == null:
		return
	runner_id = id
	stats = next
	if health != null:
		health.reset(stats.max_integrity)
	if barrier != null:
		barrier.reset()
	if model != null:
		_rebuild_visual()


## Cuelga de `Model` la silueta del Runner asignado; `Model` sigue siendo lo que se oculta.
func _rebuild_visual() -> void:
	var current: Node = model.get_node_or_null(VISUAL_NODE)
	if current != null:
		if current.get_meta(&"runner_id") == runner_id:
			return
		model.remove_child(current)
		current.queue_free()
	var visual: Node3D = RunnerModel.build(runner_id)
	visual.name = VISUAL_NODE
	model.add_child(visual)


func _physics_process(delta: float) -> void:
	health.tick(delta)
	if health.destroyed:
		velocity = Vector3.ZERO
		model.hide()
		set_collision_layer_value(2, false)
		barrier.tick(delta, false)
		laser.tick(delta, false)
		secondary.reset()
		status.reset()
		return
	status.tick(delta)
	var frame: InputFrame = controller.sample() if controller != null else input_frame
	last_input = status.shape_input(frame.sanitized(), delta)
	motor.step(self, last_input, delta)
	status.after_move(delta)
	for index: int in range(get_slide_collision_count()):
		var segment := get_slide_collision(index).get_collider() as BarrierSegment
		if segment != null:
			segment.hit(self)
	inventory.cycle(last_input.cycle_secondary)
	secondary.tick(delta, last_input.secondary)
	barrier.tick(delta, last_input.barrier)
	laser.tick(delta, last_input.laser)


func reset_at(point: Vector3, yaw: float = 0.0) -> void:
	global_position = point
	rotation = Vector3(0, yaw, 0)
	velocity = Vector3.ZERO
	input_frame = InputFrame.new()
	last_input = InputFrame.new()
	motor.reset()
	health.reset(stats.max_integrity)
	laser.reset()
	barrier.reset()
	inventory.clear()
	secondary.reset()
	status.reset()
	set_collision_layer_value(2, true)
	model.visible = ($RunnerCamera as RunnerCamera).mode != 2


## Salto por un portal de enlace: cambia de sitio como `reset_at`, pero sigue la misma vida
## (integridad, armas y energía intactas) y sale a `speed` m/s hacia donde queda mirando.
## Suelta su fijación de misil y la cámara corta en vez de barrer el mapa.
func teleport_to(point: Vector3, yaw: float, speed: float) -> void:
	global_position = point
	rotation = Vector3(0, yaw, 0)
	velocity = -global_basis.z * speed
	motor.impact_velocity = velocity
	missile_lock.reset()
	($RunnerCamera as RunnerCamera).snap()
	reset_physics_interpolation()
