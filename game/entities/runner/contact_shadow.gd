class_name ContactShadow
extends MeshInstance3D
## Mancha oscura bajo el Runner mientras pisa: lo asienta en el piso, que ya trae su luz
## horneada y no recibe sombras. En el aire se va desvaneciendo.

const SIZE := Vector2(1.7, 2.9)
const HEIGHT_M := 0.025
const STRENGTH := 0.75
const FADE_PER_SECOND := 6.0
const SHADER := """shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled;
uniform float strength = 0.75;
void fragment() {
	vec2 far = abs(UV - 0.5) * 2.0;
	float edge = pow(pow(far.x, 3.0) + pow(far.y, 3.0), 1.0 / 3.0);
	ALBEDO = vec3(0.0);
	ALPHA = strength * smoothstep(1.0, 0.35, edge);
}
"""

static var _shader: Shader

var _strength: float = 1.0
var _body: CharacterBody3D


func _init() -> void:
	name = "ContactShadow"
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	var plane := PlaneMesh.new()
	plane.size = SIZE
	var material := ShaderMaterial.new()
	material.shader = _shader
	plane.material = material
	mesh = plane
	position.y = HEIGHT_M
	cast_shadow = SHADOW_CASTING_SETTING_OFF


func _ready() -> void:
	var node: Node = get_parent()
	while node != null and not node is CharacterBody3D:
		node = node.get_parent()
	_body = node as CharacterBody3D
	set_process(_body != null)


func _process(delta: float) -> void:
	var goal: float = 1.0 if _body.is_on_floor() else 0.0
	_strength = move_toward(_strength, goal, delta * FADE_PER_SECOND)
	visible = _strength > 0.0
	(mesh.surface_get_material(0) as ShaderMaterial).set_shader_parameter(
			&"strength", _strength * STRENGTH)
