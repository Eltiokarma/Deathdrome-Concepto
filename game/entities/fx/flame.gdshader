shader_type spatial;
// Llama que sube y se afina. Gira solo sobre su eje para mirar a la cámara.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;

uniform float fade : hint_range(0.0, 1.0) = 1.0;
uniform float seed = 0.0;
uniform sampler2D puff : filter_linear_mipmap, repeat_enable;

void vertex() {
	vec3 side = normalize(vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z));
	mat4 turned = mat4(vec4(side, 0.0), vec4(0.0, 1.0, 0.0, 0.0),
			vec4(cross(side, vec3(0.0, 1.0, 0.0)), 0.0), MODEL_MATRIX[3]);
	float wide = length(MODEL_MATRIX[0].xyz);
	float tall = length(MODEL_MATRIX[1].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * turned * mat4(vec4(wide, 0.0, 0.0, 0.0),
			vec4(0.0, tall, 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
}

void fragment() {
	float rise = 1.0 - UV.y;
	float x = (UV.x - 0.5) * 2.0;
	float slow = texture(puff, vec2(UV.x * 0.55 + seed, rise * 0.4 - TIME * 0.75 + seed)).r;
	float quick = texture(puff, vec2(UV.x * 1.1 - seed, rise * 0.8 - TIME * 1.5)).r;
	x += (slow - 0.5) * 1.5 * rise;
	float body = 1.0 - abs(x) / mix(0.72, 0.10, pow(rise, 0.8));
	float heat = body + (slow - 0.5) * 1.1 + (quick - 0.5) * 0.7 - rise * 0.55 - (1.0 - fade) * 0.9;
	heat *= smoothstep(0.0, 0.08, rise) * smoothstep(1.0, 0.8, abs(UV.x - 0.5) * 2.0);
	vec3 color = vec3(1.0, 0.16, 0.02) * smoothstep(0.0, 0.35, heat);
	color += vec3(0.9, 0.45, 0.06) * smoothstep(0.25, 0.65, heat);
	color += vec3(0.6, 0.6, 0.4) * smoothstep(0.6, 1.0, heat);
	ALBEDO = color * smoothstep(1.0, 0.75, rise);
}
