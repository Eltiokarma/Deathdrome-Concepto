shader_type spatial;
// Superficie del Dominio 1: loseta del atlas × luz horneada. El sol y el ambiente de la escena
// no la tocan (ya están en el horneado); las luces de explosiones y portales, sí.
render_mode ambient_light_disabled, specular_disabled, diffuse_lambert, cull_back;

uniform sampler2DArray atlas : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D light_map : filter_linear, repeat_disable, hint_default_white;
// Igual que LIGHT_RANGE en art/domain_01/kit.py.
uniform float light_range = 4.0;
uniform float glow = 1.0;
// Loseta de fuego (tiles_room2.py): lo único del escenario que titila.
const float FIRE_TILE = 45.0;

varying flat float tile;
varying flat vec3 tint;

void vertex() {
	tile = floor(COLOR.a * 255.0 + 0.5);
	tint = COLOR.rgb * 2.0;
}

void fragment() {
	vec4 texel = texture(atlas, vec3(UV, tile));
	vec3 light = texture(light_map, UV2).rgb;
	ALBEDO = texel.rgb * tint;
	ROUGHNESS = 1.0;
	float lit = glow;
	if (tile == FIRE_TILE) {
		float step = floor(TIME * 9.0) + floor(UV.x * 8.0) * 3.0;
		lit *= 0.72 + 0.36 * fract(sin(step * 12.9898) * 43758.5453);
	}
	EMISSION = ALBEDO * (light * light * light_range * (1.0 - texel.a) + texel.a * lit);
}
