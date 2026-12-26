class_name ChargeRing
extends Node3D
## Aviso en el piso mientras se carga la onda de choque. Antes solo se oía: quien juega sin
## sonido, o con mucho ruido, no tenía cómo saltarla. Sigue al Runner y no toca el daño.

const LIFT_M := 0.08

var _weapon: SecondaryWeapon
var _total: float = 1.0
var _material: ShaderMaterial = FxKit.shaded(FxKit.CHARGE)


func setup(weapon: SecondaryWeapon, radius: float) -> void:
	_weapon = weapon
	_total = maxf(weapon.charge_left, 0.001)
	add_to_group("weapon_effects")
	top_level = true
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * radius * 2.0
	add_child(FxKit.drawn(plane, _material, Vector3(0, LIFT_M, 0)))
	_follow()


func _process(_delta: float) -> void:
	if not is_instance_valid(_weapon) or not _weapon.is_charging():
		queue_free()
		return
	_follow()


func _follow() -> void:
	global_position = _weapon.runner.global_position
	_material.set_shader_parameter(&"left", clampf(_weapon.charge_left / _total, 0.0, 1.0))
