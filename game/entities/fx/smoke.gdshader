shader_type spatial;
// Humo de partículas que mira a la cámara, con más luz arriba que abajo.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D puff : source_color, filter_linear_mipmap;

varying float top;

void vertex() {
	mat4 face = mat4(normalize(INV_VIEW_MATRIX[0]), normalize(INV_VIEW_MATRIX[1]),
			normalize(INV_VIEW_MATRIX[2]), MODEL_MATRIX[3]);
	float a = INSTANCE_CUSTOM.x;
	face = face * mat4(vec4(cos(a), -sin(a), 0.0, 0.0), vec4(sin(a), cos(a), 0.0, 0.0),
			vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_MATRIX = VIEW_MATRIX * face * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
			vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0),
			vec4(0.0, 0.0, 0.0, 1.0));
	// Una partícula que todavía no nace llega en negro puro y al centro: no se dibuja.
	if (COLOR.r + COLOR.g + COLOR.b < 0.0005) {
		VERTEX = vec3(0.0);
	}
	top = (mat3(face) * VERTEX).y;
}

void fragment() {
	vec4 cloud = texture(puff, UV);
	ALBEDO = COLOR.rgb * cloud.rgb * clamp(1.0 + top * 0.5, 0.6, 1.7);
	ALPHA = COLOR.a * cloud.a;
}
