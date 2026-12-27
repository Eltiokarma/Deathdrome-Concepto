shader_type spatial;
// Matas de ichu: se doblan con el viento desde la raíz. Todas van en una sola llamada.
render_mode ambient_light_disabled, cull_disabled, diffuse_lambert;

varying float high;
varying float tone;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	high = UV.y;
	tone = INSTANCE_CUSTOM.x;
	float gust = sin(TIME * 1.5 + root.x * 0.16 + root.z * 0.11) * 0.6
			+ sin(TIME * 3.7 + root.x * 0.7 + tone * 6.0) * 0.25;
	VERTEX.xz += vec2(0.75, 0.35) * (0.45 + gust) * high * high * 0.34;
}

void fragment() {
	vec3 straw = mix(vec3(0.42, 0.30, 0.13), vec3(0.86, 0.68, 0.34), high);
	ALBEDO = straw * mix(0.7, 1.15, tone);
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
	// Luz del patio: lila del cielo en la punta y algo del farol.
	EMISSION = ALBEDO * mix(vec3(0.55, 0.42, 0.44), vec3(1.5, 1.15, 1.10), high);
}
