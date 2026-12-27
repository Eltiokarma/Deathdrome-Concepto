shader_type spatial;
// Rayo de luz en el aire: se suma a lo que hay detrás y se apaga en los bordes y a lo lejos.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;

uniform vec3 tone : source_color = vec3(0.75, 0.88, 1.0);
uniform float strength = 0.2;
// Cuánto llega al otro extremo: 1.0 no se apaga por el camino.
uniform float reach = 0.35;
uniform sampler2D clouds : filter_linear_mipmap, repeat_enable;

varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float rim = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float along = mix(1.0, reach, UV.y);
	float dust = texture(clouds, vec2(at.x + at.z, at.y) / 23.0 + vec2(TIME * 0.006, TIME * 0.011)).g;
	// Con la cámara adentro no debe tapar la vista.
	float close = smoothstep(1.0, 9.0, -VERTEX.z);
	ALBEDO = tone * strength * rim * rim * along * mix(0.55, 1.25, dust) * close;
}
