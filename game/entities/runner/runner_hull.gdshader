shader_type spatial;
// Casco de los Runners: pintura metálica con barniz, metal oscuro, caucho y luces.
// La coordenada U dice la pieza (RunnerMeshKit.Part). El detalle se mide sobre el modelo.
uniform vec4 body_color : source_color = vec4(0.6, 0.3, 0.9, 1.0);
uniform vec4 dark_color : source_color = vec4(0.07, 0.08, 0.1, 1.0);
uniform float glow_energy = 1.5;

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
	float part = UV.x * 4.0;
	float dirt = grain(at * 7.0) * 0.6 + grain(at * 23.0) * 0.4;
	float low = smoothstep(0.42, 0.05, at.y);
	float grime = smoothstep(0.55, 0.85, dirt + low * 0.38);
	float scratch = smoothstep(0.80, 0.86, grain(at * vec3(60.0, 60.0, 9.0)))
			* smoothstep(0.45, 0.7, dirt);
	vec3 color = body_color.rgb;
	if (part < 1.0) {
		// Costuras de chapa, solo donde la superficie no mira hacia delante o atrás.
		float wide = max(fwidth(at.z), 0.0015);
		float seam = abs(fract(at.z / 0.46 + 0.31) - 0.5) * 0.46;
		float line = (1.0 - smoothstep(0.003, 0.003 + wide * 1.5, seam))
				* step(abs(facing.z), 0.8) * smoothstep(0.02, 0.006, wide);
		color *= mix(0.88, 1.0, dirt);
		color = mix(color, color * 0.18, line * 0.85);
		color = mix(color, vec3(0.45, 0.46, 0.48), scratch * 0.7);
		color = mix(color, vec3(0.07, 0.06, 0.055), grime * 0.35);
		METALLIC = 0.45;
		ROUGHNESS = mix(0.26, 0.8, max(grime, line)) + scratch * 0.15;
		CLEARCOAT = 0.8 * (1.0 - grime);
		CLEARCOAT_ROUGHNESS = 0.08;
	} else if (part < 2.0) {
		color = mix(vec3(0.30, 0.32, 0.35), body_color.rgb * 0.6, 0.35) * mix(0.7, 1.1, dirt);
		color = mix(color, vec3(0.5), scratch * 0.6);
		METALLIC = 0.45;
		ROUGHNESS = mix(0.38, 0.75, grime);
	} else if (part < 3.0) {
		color = mix(dark_color.rgb * 0.9, vec3(0.10, 0.09, 0.08), grime * 0.6);
		METALLIC = 0.1;
		ROUGHNESS = mix(0.45, 0.85, grime);
	} else {
		color = body_color.rgb * 0.3;
		EMISSION = mix(body_color.rgb, vec3(1.0), 0.35) * glow_energy;
		ROUGHNESS = 0.3;
	}
	ALBEDO = color;
	// Borde encendido por el cielo: separa la nave del piso oscuro.
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	EMISSION += mix(body_color.rgb, vec3(0.5, 0.7, 1.0), 0.5) * rim * 0.22;
}
