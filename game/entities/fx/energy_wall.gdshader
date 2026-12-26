shader_type spatial;
// Barrera: muro de luz del color de su dueño. Casi opaco, porque choca: tiene que verse sólido.
render_mode unshaded, shadows_disabled;

uniform vec3 tone : source_color = vec3(1.0);
uniform float height = 1.5;

varying vec3 world;
varying float rise;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	rise = VERTEX.y / height + 0.5;
}

void fragment() {
	float along = world.x + world.z;
	float line = smoothstep(0.42, 0.5, abs(fract(rise * 3.0 - TIME * 0.6) - 0.5));
	float bar = smoothstep(0.44, 0.5, abs(fract(along * 0.8) - 0.5));
	float lip = smoothstep(0.88, 0.97, rise) + smoothstep(0.10, 0.02, rise);
	float light = 0.42 + 0.35 * line + 0.25 * bar + lip * 1.3;
	ALBEDO = mix(tone, vec3(1.0), clamp(lip * 0.55 + line * 0.15, 0.0, 0.7)) * light;
}
