shader_type spatial;
// Rayo: hilo blanco con halo de color. UV.y cruza el ancho.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;

uniform vec3 tone : source_color = vec3(0.3, 0.45, 1.0);
uniform float power = 1.0;

void fragment() {
	float off = abs(UV.y * 2.0 - 1.0);
	float flick = 0.75 + 0.25 * sin(TIME * 90.0 + UV.x * 5.0);
	ALBEDO = (vec3(2.0) * smoothstep(0.22, 0.05, off) + tone * 1.6 * pow(1.0 - off, 2.5))
			* power * flick;
}
