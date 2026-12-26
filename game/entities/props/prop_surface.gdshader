shader_type spatial;
// Objetos de `art/props/`: color por vértice. UV.x = cuánto se tiñe con `accent`;
// UV.y = brillo propio, a la mitad. El metal se reconoce porque su color es frío; la piedra
// tira a cálido. No hay sondas de reflejo: el cielo y el piso que refleja se calculan aquí.
render_mode diffuse_lambert, specular_schlick_ggx;

uniform vec3 accent : source_color = vec3(1.0);
uniform float glow = 0.7;

varying vec3 at;
varying vec3 facing;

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
	at = VERTEX;
	facing = NORMAL;
}

void fragment() {
	float lit = UV.y * 2.0;
	float metal = step(COLOR.r, COLOR.b) * (1.0 - step(0.1, UV.x)) * (1.0 - step(0.65, lit));
	float stone = step(COLOR.b, COLOR.r) * (1.0 - step(0.1, UV.x)) * (1.0 - step(0.65, lit));
	float dirt = grain(at * 5.0) * 0.6 + grain(at * 19.0) * 0.4;
	float fine = grain(at * 46.0);
	float scratch = smoothstep(0.80, 0.88, grain(at * vec3(70.0, 9.0, 70.0)))
			* smoothstep(0.42, 0.7, dirt);
	float lamp = smoothstep(1.2, 1.4, lit);
	vec3 color = COLOR.rgb * mix(vec3(1.0), accent, UV.x);
	color *= mix(1.0, mix(0.72, 1.12, dirt), 1.0 - lamp);
	color *= mix(1.0, mix(0.70, 1.15, fine), stone);
	color = mix(color, vec3(0.55, 0.57, 0.60), scratch * 0.55 * (1.0 - stone) * (1.0 - lamp));
	float rough = mix(mix(0.30, 0.62, dirt), 0.92, stone);
	vec3 r = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz;
	vec3 around = mix(vec3(0.05, 0.055, 0.06), vec3(0.16, 0.22, 0.30), smoothstep(-0.2, 0.7, r.y));
	around += vec3(0.95, 0.92, 0.85) * smoothstep(0.62, 0.92, r.y) * 0.55;
	around += vec3(0.30, 0.34, 0.38) * smoothstep(0.14, 0.0, abs(r.y - 0.05)) * 0.5;
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	vec3 mirror = mix(vec3(0.05), color + 0.08, metal) + edge * 0.35;
	ALBEDO = color * (1.0 - metal * 0.35);
	METALLIC = metal * 0.4;
	ROUGHNESS = rough;
	SPECULAR = mix(0.5, 0.15, stone);
	float sky = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y * 0.5 + 0.5;
	EMISSION = color * lit * glow * mix(mix(0.35, 1.15, sky), 1.0, lamp) + around * mirror * (1.0 - rough) * 1.6 * (1.0 - stone);
	// Filo del color del objeto: lo separa del fondo a lo lejos.
	EMISSION += mix(vec3(0.35, 0.45, 0.55), accent, max(UV.x, 0.35)) * edge * 0.35 * (1.0 - stone);
}
