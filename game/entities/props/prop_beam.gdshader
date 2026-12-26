shader_type spatial;
// Luz del portal abierto: cortina que sube en hebras y se apaga. Las flechas (UV.y > 0) no.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec3 accent : source_color = vec3(1.0);
uniform float height = 4.4;

varying vec3 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	float rise = clamp(at.y / height, 0.0, 1.0);
	float turn = atan(at.z, at.x);
	float strand = 0.5 + 0.5 * sin(turn * 26.0 + sin(turn * 7.0 + TIME) * 2.0);
	float climb = 0.5 + 0.5 * sin(turn * 9.0 + at.y * 2.4 - TIME * 5.0);
	float veil = (0.24 + 0.34 * strand * climb) * (1.0 - rise) * (1.0 - rise) + 0.04;
	veil += smoothstep(0.10, 0.0, rise) * 0.45;
	float arrow = step(0.01, UV.y);
	ALBEDO = mix(mix(accent, vec3(1.0), strand * climb * 0.35), mix(vec3(1.0), accent, UV.x), arrow);
	ALPHA = mix(veil, 0.9 * (0.75 + 0.25 * sin(TIME * 5.0 - at.y * 3.0)), arrow);
}
