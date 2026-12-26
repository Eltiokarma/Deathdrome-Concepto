shader_type spatial;
// Velo del portal de enlace: un remolino que jala hacia el centro. Deja ver que se puede cruzar.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec3 tone : source_color = vec3(1.0);

void fragment() {
	vec2 at = UV * 2.0 - 1.0;
	float far = length(at);
	float turn = atan(at.y, at.x);
	float swirl = sin(turn * 3.0 + 7.0 * log(far + 0.08) + TIME * 2.2) * 0.5 + 0.5;
	float fine = sin(turn * 8.0 - 11.0 * log(far + 0.08) + TIME * 3.1) * 0.5 + 0.5;
	float light = 0.22 + 0.55 * pow(swirl, 3.0) + 0.25 * pow(fine, 4.0);
	light += smoothstep(0.80, 1.0, far) * 0.8;
	ALBEDO = mix(tone, vec3(1.0), clamp(light - 0.55, 0.0, 0.7)) * (0.6 + light);
	ALPHA = clamp(light * smoothstep(0.02, 0.35, far) + 0.10, 0.0, 0.85) * step(far, 1.0);
}
