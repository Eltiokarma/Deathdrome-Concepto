shader_type spatial;
// Luz del portal abierto: se apaga hacia arriba. Las flechas (UV.y > 0) no se apagan.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec3 accent : source_color = vec3(1.0);
uniform float height = 4.4;

varying float rise;

void vertex() {
	rise = clamp(VERTEX.y / height, 0.0, 1.0);
}

void fragment() {
	ALBEDO = mix(vec3(1.0), accent, UV.x);
	ALPHA = mix(0.5 * (1.0 - rise) * (1.0 - rise) + 0.06, 0.9, step(0.01, UV.y));
}
