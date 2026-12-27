shader_type spatial;
// Bola de fuego: el ruido la rompe, del blanco al naranja y al hollín, y se va por jirones.
render_mode unshaded, cull_back, depth_draw_never, fog_disabled, shadows_disabled;

uniform float age : hint_range(0.0, 1.0) = 0.0;
uniform vec3 tone : source_color = vec3(1.0, 0.42, 0.08);

varying vec3 at;

float hash(vec3 cell) {
	return fract(sin(dot(cell, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

float grain(vec3 p) {
	vec3 cell = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(cell), hash(cell + vec3(1, 0, 0)), f.x),
			mix(hash(cell + vec3(0, 1, 0)), hash(cell + vec3(1, 1, 0)), f.x), f.y),
			mix(mix(hash(cell + vec3(0, 0, 1)), hash(cell + vec3(1, 0, 1)), f.x),
			mix(hash(cell + vec3(0, 1, 1)), hash(cell + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	at = normalize(VERTEX);
	VERTEX *= 1.0 + (grain(at * 2.6 + age * 2.0) - 0.5) * 0.55;
}

void fragment() {
	float n = grain(at * 3.2 - vec3(0.0, age * 3.0, 0.0)) * 0.62 + grain(at * 8.0 + age * 4.0) * 0.38;
	float heat = clamp(1.25 - age * 1.5 + (n - 0.5) * 1.3, 0.0, 1.4);
	vec3 color = mix(vec3(0.035, 0.028, 0.026), tone * 0.9, smoothstep(0.12, 0.5, heat));
	color = mix(color, vec3(1.0, 0.80, 0.36) * 1.6, smoothstep(0.5, 0.85, heat));
	color = mix(color, vec3(2.4, 2.2, 1.8), smoothstep(0.9, 1.25, heat));
	float rim = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = color;
	ALPHA = smoothstep(age * 1.05 - 0.12, age * 1.05 + 0.1, n + 0.12) * smoothstep(0.05, 0.5, rim);
}
