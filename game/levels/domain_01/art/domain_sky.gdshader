shader_type sky;
// Noche de altiplano: horizonte frío, estrellas en bloque y nevados en escalones.
uniform vec3 zenith : source_color = vec3(0.012, 0.024, 0.055);
uniform vec3 horizon : source_color = vec3(0.10, 0.19, 0.29);
uniform vec3 snow : source_color = vec3(0.24, 0.35, 0.47);
uniform vec3 rock : source_color = vec3(0.035, 0.06, 0.09);

float hash(vec2 cell) {
	return fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
}

float ridge(float turn, float steps, float seed) {
	float at = turn * steps;
	float a = hash(vec2(floor(at), seed));
	float b = hash(vec2(mod(floor(at) + 1.0, steps), seed));
	return mix(a, b, fract(at));
}

void sky() {
	float height = asin(clamp(EYEDIR.y, -1.0, 1.0));
	float turn = atan(EYEDIR.x, EYEDIR.z) / TAU + 0.5;
	vec3 color = mix(horizon, zenith, smoothstep(0.0, 0.7, height));
	vec2 cell = floor(vec2(turn * 1500.0, height * 240.0));
	float star = hash(cell);
	if (star > 0.9955 && height > 0.12) {
		color += vec3(0.55, 0.65, 0.8) * (star - 0.9955) * 220.0;
	}
	float peak = 0.10 + 0.16 * ridge(turn, 14.0, 3.0) + 0.05 * ridge(turn, 56.0, 9.0);
	peak = floor(peak * 90.0) / 90.0;
	if (height < peak) {
		float cap = peak - 0.035 - 0.03 * ridge(turn, 112.0, 5.0);
		color = height > cap ? snow : mix(rock, horizon, 0.35 * smoothstep(0.1, 0.0, height));
	}
	COLOR = color;
}
