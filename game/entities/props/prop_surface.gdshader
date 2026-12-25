shader_type spatial;
// Objetos de `art/props/`: color por vértice. UV.x = cuánto se tiñe con `accent`;
// UV.y = brillo propio, a la mitad.
render_mode specular_disabled;

uniform vec3 accent : source_color = vec3(1.0);
uniform float glow = 0.7;

void fragment() {
	ALBEDO = COLOR.rgb * mix(vec3(1.0), accent, UV.x);
	EMISSION = ALBEDO * UV.y * 2.0 * glow;
	ROUGHNESS = 1.0;
}
