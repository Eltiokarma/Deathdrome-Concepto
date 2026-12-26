shader_type spatial;
// Superficie de alta calidad del Dominio 1: material con relieve × luz horneada en tres ejes.
// La luz y su dirección salen de Blender (art/domain_01/kit.py); aquí se le suman el brillo,
// los charcos y el reflejo del piso mojado (`FloorMirror`). Las luces del juego también cuentan.
render_mode ambient_light_disabled, diffuse_lambert, specular_schlick_ggx, cull_back;

uniform sampler2DArray surface_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray surface_detail : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D light_map : filter_linear, repeat_disable, hint_default_white;
uniform sampler2D light_direction : filter_linear, repeat_disable, hint_default_white;
uniform sampler2D clouds : filter_linear_mipmap, repeat_enable;
uniform sampler2D mirror : source_color, filter_linear, repeat_disable, hint_default_black;
uniform float mirror_on = 0.0;
// Igual que LIGHT_RANGE en art/domain_01/kit.py.
uniform float light_range = 4.0;
uniform float glow = 1.5;
uniform float fire_layer = 13.0;
uniform float wetness : hint_range(0.0, 1.0) = 1.0;
uniform vec3 sky_reflection : source_color = vec3(0.07, 0.12, 0.19);

const vec3 AXIS_A = vec3(0.816497, 0.0, 0.577350);
const vec3 AXIS_B = vec3(-0.408248, 0.707107, 0.577350);
const vec3 AXIS_C = vec3(-0.408248, -0.707107, 0.577350);

varying flat float layer;
varying flat vec3 tint;
varying vec3 world;
varying vec3 facing;

void vertex() {
	layer = floor(COLOR.a * 255.0 + 0.5);
	tint = COLOR.rgb * 2.0;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = mat3(MODEL_MATRIX) * NORMAL;
}

float ggx(float n_h, float rough) {
	float a = rough * rough;
	float d = n_h * n_h * (a * a - 1.0) + 1.0;
	return a * a / (PI * d * d);
}

void fragment() {
	vec3 n = normalize(facing);
	// Base de la cara sacada de la UV: la misma que `Zone._basis` en el horneado.
	vec3 px = dFdx(world);
	vec3 py = dFdy(world);
	vec2 ux = dFdx(UV);
	vec2 uy = dFdy(UV);
	vec3 t = (px * uy.y - py * ux.y) * sign(ux.x * uy.y - uy.x * ux.y);
	t = normalize(t - n * dot(t, n));
	vec3 b = cross(n, t);
	vec3 down = (py * ux.x - px * uy.x) * sign(ux.x * uy.y - uy.x * ux.y);
	float flip = dot(down, b) < 0.0 ? 1.0 : -1.0;

	vec4 base = texture(surface_color, vec3(UV, layer));
	vec4 detail = texture(surface_detail, vec3(UV, layer));
	vec3 bump = vec3(detail.xy * 2.0 - 1.0, 0.0);
	float rough = detail.z;
	float metal = detail.w;

	// Manchas grandes del mundo: rompen la repetición de la loseta.
	vec2 at = abs(n.y) > 0.7 ? world.xz : vec2(world.x + world.z, world.y * 1.7);
	vec4 wide = texture(clouds, at / 46.0);
	vec4 middle = texture(clouds, at / 13.0 + 0.37);
	vec3 albedo = base.rgb * tint * mix(0.72, 1.24, wide.r) * mix(0.88, 1.12, middle.g);
	rough = clamp(rough + (middle.r - 0.5) * 0.18, 0.05, 1.0);

	// Agua en el piso: humedad general y charcos lisos en las zonas bajas.
	// La tierra y el pasto (los más ásperos) se tragan el agua: no hacen charco.
	float ground = step(0.7, n.y) * step(world.y, 0.12) * wetness
			* (1.0 - smoothstep(0.88, 0.92, detail.z));
	float pool = ground * smoothstep(0.53, 0.63, wide.g * 0.62 + middle.r * 0.38
			- (1.0 - base.g) * 0.03);
	float damp = max(pool, ground * 0.55);
	albedo *= mix(1.0, 0.55, damp);
	bump.xy *= mix(1.0, 0.06, pool);
	rough = mix(rough, mix(0.34, 0.05, pool), damp);

	bump.y *= flip;
	bump.z = sqrt(max(1.0 - dot(bump.xy, bump.xy), 0.05));
	vec3 m = normalize(t * bump.x + b * bump.y + n * bump.z);

	vec3 light = texture(light_map, UV2).rgb;
	light = light * light * light_range;
	vec3 share = texture(light_direction, UV2).rgb;
	vec3 tilt = max(vec3(dot(bump, AXIS_A), dot(bump, AXIS_B), dot(bump, AXIS_C)), 0.0);
	float relief = dot(tilt * tilt, share) * 3.0;
	vec3 diffuse = light * relief;

	// Brillo de la luz horneada: viene de donde los tres ejes dicen.
	vec3 lead = AXIS_A * share.x + AXIS_B * share.y + AXIS_C * share.z;
	float focus = clamp(length(lead.xy) * 1.6, 0.0, 1.0);
	lead = normalize(vec3(lead.xy * 1.9, lead.z));
	vec3 from = normalize(t * lead.x + b * lead.y + n * lead.z);
	vec3 eye = normalize(CAMERA_POSITION_WORLD - world);
	vec3 h = normalize(from + eye);
	float n_v = max(dot(m, eye), 0.02);
	float fresnel = pow(1.0 - n_v, 5.0);
	vec3 f0 = mix(vec3(0.04), albedo * 1.4, metal);
	float shine = min(ggx(max(dot(m, h), 0.0), max(rough, 0.22)), 6.0) * max(dot(m, from), 0.0);
	vec3 spec = light * shine * (0.35 + 0.65 * focus) * (f0 + (1.0 - f0) * fresnel) * 0.8;

	// Lo que se refleja: el espejo del piso o, si no hay, el color del cielo.
	vec3 mirrored = sky_reflection * (0.35 + 0.9 * dot(light, vec3(0.33)));
	if (ground > 0.0 && mirror_on > 0.5) {
		vec2 uv = vec2(SCREEN_UV.x, 1.0 - SCREEN_UV.y) + vec2(bump.x, bump.y) * 0.05;
		float spread = rough * 0.075;
		vec3 sum = texture(mirror, uv).rgb * 2.0;
		sum += texture(mirror, uv + vec2(0.004, spread)).rgb;
		sum += texture(mirror, uv - vec2(0.004, spread)).rgb;
		sum += texture(mirror, uv + vec2(-0.006, spread * 2.1)).rgb;
		sum += texture(mirror, uv - vec2(-0.006, spread * 2.1)).rgb;
		mirrored = sum / 6.0;
	}
	float gloss = 1.0 - smoothstep(0.1, 0.75, rough);
	vec3 bounce = mirrored * (f0 + (max(vec3(gloss), f0) - f0) * fresnel) * mix(0.15, 1.0, gloss);
	bounce += mirrored * pool * 0.16;

	float lit = base.a * glow;
	if (abs(layer - fire_layer) < 0.5) {
		float breath = texture(clouds, UV * 0.13 + vec2(TIME * 0.05, TIME * 0.11)).r;
		lit *= 0.45 + 1.5 * breath;
		if (abs(n.y) < 0.5) {
			// Fondo del horno: lenguas de fuego que suben. `tint` trae cuánto arde.
			float side = world.x + world.z;
			float sway = texture(clouds, vec2(side / 9.0, world.y / 14.0 - TIME * 0.12)).g - 0.5;
			vec2 flame = vec2(side / 5.0 + sway * 0.35, world.y / 13.0 - TIME * 0.22);
			float tongue = texture(clouds, flame).r * 0.65 + texture(clouds, flame * 2.3).g * 0.45;
			float heat = smoothstep(0.30, 0.95, tongue + 0.42 - world.y * 0.075);
			base.rgb = mix(vec3(0.10, 0.012, 0.002), vec3(1.0, 0.20, 0.02), smoothstep(0.0, 0.45, heat));
			base.rgb = mix(base.rgb, vec3(1.0, 0.72, 0.28), smoothstep(0.45, 1.0, heat));
			lit = glow * 0.8;
		}
	}
	ALBEDO = albedo * (1.0 - metal * 0.7);
	METALLIC = metal;
	ROUGHNESS = rough;
	NORMAL = normalize((VIEW_MATRIX * vec4(m, 0.0)).xyz);
	EMISSION = albedo * (1.0 - metal * 0.75) * diffuse * (1.0 - base.a) + spec + bounce
			+ base.rgb * lit;
}
