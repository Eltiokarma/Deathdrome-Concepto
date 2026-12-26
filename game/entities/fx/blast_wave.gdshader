shader_type spatial;
// Pared de la onda: viva abajo y en el frente, deshecha hacia arriba. UV.y va de arriba a abajo.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;

uniform vec3 tone : source_color = vec3(1.0, 0.55, 0.1);
uniform float age : hint_range(0.0, 1.0) = 0.0;
uniform sampler2D puff : filter_linear_mipmap, repeat_enable;

void fragment() {
	float rise = 1.0 - UV.y;
	float grain = texture(puff, vec2(UV.x * 6.0, rise * 0.45 - age * 0.5)).r;
	float tongue = smoothstep(rise - 0.25, rise + 0.15, 1.0 - age * 0.35 - (1.0 - grain) * 0.9);
	float base = exp(-rise * 5.0);
	float lip = smoothstep(0.93, 1.0, rise) * 0.35; // marca hasta dónde llega lo que daña
	float power = (base * 1.5 + tongue * 0.45 + lip) * (1.0 - age) * (1.0 - age * 0.5);
	ALBEDO = mix(tone, vec3(1.0), clamp(base * 0.55 * (1.0 - age), 0.0, 1.0)) * power * 1.7;
}
