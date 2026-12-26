shader_type spatial;
// Aviso de la onda: el borde marca hasta dónde llega; el segundo aro se cierra al estallar.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, depth_test_disabled, fog_disabled, shadows_disabled;

uniform vec3 tone : source_color = vec3(0.3, 0.8, 1.0);
uniform float left : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec2 at = UV * 2.0 - 1.0;
	float far = length(at);
	float dash = step(0.35, fract(atan(at.y, at.x) / TAU * 24.0));
	float edge = smoothstep(0.955, 0.965, far) * smoothstep(1.0, 0.99, far) * dash;
	float closing = smoothstep(0.035, 0.0, abs(far - max(left, 0.06)));
	float fill = step(far, 1.0) * 0.10 * (1.0 - left);
	ALBEDO = tone * (edge * 0.9 + closing * 1.3 + fill);
}
