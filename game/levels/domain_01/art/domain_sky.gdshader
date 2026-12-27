shader_type sky;
// Noche de altiplano: cielo limpio de altura, vía láctea, luna y cordillera nevada.
uniform vec3 zenith : source_color = vec3(0.022, 0.042, 0.088);
uniform vec3 horizon : source_color = vec3(0.15, 0.25, 0.36);
uniform vec3 snow : source_color = vec3(0.36, 0.47, 0.60);
uniform vec3 rock : source_color = vec3(0.045, 0.065, 0.095);
// Resplandor pegado al horizonte: lo pone cada zona (`DomainLife.GLOW`). Negro = noche cerrada.
uniform vec3 afterglow = vec3(0.0);
uniform vec3 moon_at = vec3(-0.62, 0.52, 0.58);

float hash(vec2 cell) {
	return fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
}

float smooth_noise(vec2 at) {
	vec2 cell = floor(at);
	vec2 f = fract(at);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), f.x),
			mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 at) {
	float sum = 0.0;
	float size = 0.5;
	for (int i = 0; i < 5; i++) {
		sum += smooth_noise(at) * size;
		at = at * 2.03 + 17.3;
		size *= 0.5;
	}
	return sum;
}

// Filo de cerros sobre un círculo, así da la vuelta sin costura. `rough` suma detalle fino.
float ridge(vec2 around, float scale, float seed, int octaves) {
	float sum = 0.0;
	float size = 0.55;
	vec2 at = around * scale + seed;
	for (int i = 0; i < octaves; i++) {
		sum += (1.0 - abs(smooth_noise(at) * 2.0 - 1.0)) * size;
		at = at * 2.13 + 9.7;
		size *= 0.47;
	}
	return sum;
}

void sky() {
	vec3 eye = normalize(EYEDIR);
	float height = asin(clamp(eye.y, -1.0, 1.0));
	vec2 around = normalize(eye.xz + vec2(1e-5));
	vec3 color = mix(horizon, zenith, pow(smoothstep(-0.02, 0.85, height), 0.6));
	float low = exp(-max(height, 0.0) * 4.2);
	// Cálido abajo y violeta encima, que es como se apaga el cielo.
	vec3 violet = afterglow.r * vec3(0.30, 0.07, 0.42);
	color += afterglow * low * low + violet * exp(-pow(height * 2.4 - 0.55, 2.0));
	vec3 band_axis = normalize(vec3(0.55, 0.42, -0.72));
	float band = exp(-pow(dot(eye, band_axis) * 2.6 + (fbm(eye.zy * 3.0) - 0.5) * 1.4, 2.0));
	float dust = fbm(eye.xz * 5.0 + eye.y * 3.0);
	color += vec3(0.055, 0.066, 0.09) * band * smoothstep(0.25, 0.8, dust);
	// Estrellas redondas de distinto brillo.
	vec3 cube = eye * 150.0;
	vec3 cell = floor(cube);
	float chance = hash(cell.xy + cell.z * 37.0);
	if (chance > 0.982 - band * 0.012) {
		vec3 spot = vec3(hash(cell.yz + 3.0), hash(cell.xz + 5.0), hash(cell.xy + 9.0));
		float far = length(fract(cube) - 0.25 - spot * 0.5);
		float power = pow(hash(cell.zx + 11.0), 6.0) * 1.5 + 0.22;
		color += mix(vec3(0.7, 0.82, 1.0), vec3(1.0, 0.86, 0.7), spot.x) * power
				* smoothstep(0.24, 0.0, far) * smoothstep(0.08, 0.3, height);
	}
	vec3 moon = normalize(moon_at);
	float close = dot(eye, moon);
	float disc = smoothstep(0.99962, 0.99975, close);
	color += vec3(0.95, 0.97, 1.0) * disc * (0.75 + 0.35 * fbm(eye.xy * 60.0));
	color += vec3(0.20, 0.29, 0.42) * (pow(max(close, 0.0), 320.0) * 0.5
			+ pow(max(close, 0.0), 24.0) * 0.16);
	float veil = fbm(vec2(around.x * 3.0 + around.y * 2.0, height * 9.0) + 4.0);
	color = mix(color, vec3(0.12, 0.18, 0.26), smoothstep(0.5, 0.85, veil)
			* smoothstep(0.6, 0.15, height) * 0.5);
	// Dos filas de cerros: la de atrás nevada y azul; la de adelante, oscura.
	float back = -0.01 + 0.26 * ridge(around, 2.2, 3.0, 7);
	float soft = 0.0015;
	if (height < back + soft) {
		vec2 side = vec2(-around.y, around.x);
		float rise = ridge(around + side * 0.03, 2.2, 3.0, 5) - ridge(around - side * 0.03, 2.2, 3.0, 5);
		float gully = fbm(vec2(atan(around.x, around.y) * 34.0, height * 26.0 + rise * 8.0));
		float light = clamp(0.5 + rise * 3.5 + (gully - 0.5) * 1.1, 0.0, 1.0);
		float cap = smoothstep(0.085, 0.125, height + (gully - 0.5) * 0.07);
		vec3 hill = mix(mix(rock * 0.8, rock * 1.8, light), snow * mix(0.30, 1.0, light), cap);
		hill = mix(hill, horizon, 0.28 + 0.5 * smoothstep(0.15, 0.0, height));
		hill += afterglow * 0.22;
		color = mix(hill, color, smoothstep(back - soft, back + soft, height));
	}
	float front = -0.005 + 0.115 * ridge(around, 3.7, 21.0, 6);
	color = mix(mix(rock * 0.6, horizon * 0.8, 0.4 * smoothstep(0.08, 0.0, height)), color,
			smoothstep(front - soft, front + soft, height));
	COLOR = color;
}
