shader_type spatial;
// Bola encendida: corazón claro, borde del color de quien la tira, vetas que corren.
render_mode unshaded, fog_disabled, shadows_disabled;

uniform vec3 tone : source_color = vec3(1.0);

varying vec3 at;

void vertex() {
	at = normalize(VERTEX);
	VERTEX *= 1.0 + 0.10 * sin(at.x * 7.0 + TIME * 21.0) * sin(at.y * 9.0 - TIME * 17.0);
}

void fragment() {
	float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float vein = sin(at.x * 9.0 + TIME * 13.0) * sin(at.y * 11.0 - TIME * 9.0) * sin(at.z * 8.0);
	ALBEDO = mix(tone * 0.9, mix(tone, vec3(1.0), 0.8) * 2.0, smoothstep(0.35, 0.95, face + vein * 0.3));
}
