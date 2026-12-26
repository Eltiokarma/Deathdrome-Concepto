shader_type spatial;
// Red de luz que tiembla: la que hace el agua en el fondo del estanque y en lo que tiene encima.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;

uniform vec3 tone : source_color = vec3(0.45, 0.9, 1.0);
uniform float strength = 0.5;
uniform float scale = 5.0;

varying vec2 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

float net(vec2 p, float t) {
	float sum = 0.0;
	vec2 q = p;
	for (int i = 1; i < 4; i++) {
		float k = float(i);
		q += vec2(sin(q.y * 1.3 + t * 0.7 * k), cos(q.x * 1.3 - t * 0.6 * k)) * 0.75;
		sum += 1.0 / (0.12 + abs(sin(q.x + q.y * 0.6)) * 2.2 * k);
	}
	return sum / 3.0;
}

void fragment() {
	float light = net(at * 6.283 / scale, TIME);
	float edge = smoothstep(0.0, 0.12, UV.x) * smoothstep(1.0, 0.88, UV.x)
			* smoothstep(0.0, 0.12, UV.y) * smoothstep(1.0, 0.88, UV.y);
	ALBEDO = tone * strength * pow(light * 0.42, 2.2) * edge;
}
