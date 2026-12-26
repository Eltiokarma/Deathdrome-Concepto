shader_type spatial;
// Volantes del taller: giran en el shader, así los ocho van en una sola llamada de dibujo.
render_mode ambient_light_disabled, cull_back;

uniform vec3 tone : source_color = vec3(0.16, 0.30, 0.24);
varying vec3 shine;

void vertex() {
	float turn = TIME * INSTANCE_CUSTOM.x;
	mat2 spin = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn)));
	VERTEX.xy = spin * VERTEX.xy;
	NORMAL.xy = spin * NORMAL.xy;
	shine = mat3(MODEL_MATRIX) * NORMAL;
}

void fragment() {
	// Alumbrado del taller: sodio desde arriba y noche verdosa desde abajo.
	vec3 n = normalize(shine);
	float up = n.y * 0.5 + 0.5;
	vec3 light = mix(vec3(0.10, 0.16, 0.15), vec3(1.5, 0.95, 0.45), up * up);
	ALBEDO = tone;
	METALLIC = 0.6;
	ROUGHNESS = 0.42;
	EMISSION = tone * light + pow(up, 9.0) * vec3(0.32, 0.20, 0.09);
}
