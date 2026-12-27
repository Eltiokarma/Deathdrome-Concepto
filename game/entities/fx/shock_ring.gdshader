shader_type spatial;
// Anillo en el suelo: un filo claro que corre hacia fuera y deja una mancha tibia.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;

uniform vec3 tone : source_color = vec3(1.0, 0.55, 0.1);
uniform float age : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 at = UV * 2.0 - 1.0;
	float far = length(at);
	float ray = 0.75 + 0.25 * sin(atan(at.y, at.x) * 17.0 + sin(atan(at.y, at.x) * 5.0) * 3.0);
	float edge = smoothstep(0.80, 0.97, far) * smoothstep(1.0, 0.97, far);
	float wake = smoothstep(0.1, 0.95, far) * smoothstep(1.0, 0.95, far) * 0.35 * ray;
	float left = 1.0 - age;
	ALBEDO = (mix(tone, vec3(1.0), 0.5) * edge * 1.8 + tone * wake) * left * left;
}
