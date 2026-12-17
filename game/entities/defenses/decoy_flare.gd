class_name DecoyFlare
extends Node3D
## Señuelo: bengala que atrae a los misiles desviados y se apaga a los
## `defenses.decoy.lifetime_s`.

var remaining: float = 0.0


func _ready() -> void:
	add_to_group(&"decoys")
	remaining = Balance.get_f("defenses.decoy.lifetime_s")
	var mesh := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.35
	ball.height = 0.7
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(1.0, 0.3, 0.2)
	ball.material = material
	mesh.mesh = ball
	add_child(mesh)


func _physics_process(delta: float) -> void:
	tick(delta)


func tick(delta: float) -> void:
	if get_tree().paused or not is_finite(delta) or delta <= 0.0:
		return
	remaining -= delta
	if remaining <= 0.0:
		remove_from_group(&"decoys")
		queue_free()
