shader_type spatial;
// Panel de la sala 1: cuatro cifras de la capa 12 de los materiales. Cuenta presos sin parar.
render_mode unshaded, cull_back;

uniform sampler2DArray surface_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float layer = 12.0;
uniform int first = 417;
uniform float every_s = 2.6;
uniform float glow = 1.7;

void fragment() {
	int count = (first + int(TIME / every_s)) % 10000;
	int place = int(clamp(UV.x * 4.0, 0.0, 3.0));
	int unit = place == 0 ? 1000 : place == 1 ? 100 : place == 2 ? 10 : 1;
	int digit = (count / unit) % 10;
	vec2 inside = vec2(fract(UV.x * 4.0) * 0.92 + 0.04, UV.y * 0.98 + 0.01);
	vec2 cell = (vec2(float(digit % 4), float(digit / 4)) + inside) * 0.25;
	vec4 base = textureGrad(surface_color, vec3(cell, layer), dFdx(UV) * vec2(1.0, 0.25),
			dFdy(UV) * vec2(1.0, 0.25));
	ALBEDO = base.rgb * mix(0.4, glow, base.a);
}
