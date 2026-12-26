class_name DecoyFlare
extends Node3D
## Señuelo: bengala que atrae a los misiles desviados y se apaga a los
## `defenses.decoy.lifetime_s`.

const TINT := Color(1.0, 0.3, 0.2)

var remaining: float = 0.0


func _ready() -> void:
	add_to_group(&"decoys")
	remaining = Balance.get_f("defenses.decoy.lifetime_s")
	var mesh := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.35
	ball.height = 0.7
	ball.radial_segments = 20
	ball.rings = 10
	ball.material = FxKit.shaded(FxKit.PLASMA, {&"tone": TINT})
	mesh.mesh = ball
	add_child(mesh)
	add_child(FxKit.embers(20, Color(1.0, 0.45, 0.2), 0.9, 3.5))


func _physics_process(delta: float) -> void:
	tick(delta)


func tick(delta: float) -> void:
	if get_tree().paused or not is_finite(delta) or delta <= 0.0:
		return
	remaining -= delta
	if remaining <= 0.0:
		remove_from_group(&"decoys")
		queue_free()
