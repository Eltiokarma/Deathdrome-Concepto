shader_type spatial;
render_mode ambient_light_disabled;
// Casco de los Runners: pintura, relieve y desgaste horneados por art/runners/build.py.
// `color_map` ya trae el color del Runner; su alfa dice qué cambia si se usa otro que `baked_color`.
// Las normales van en los ejes del modelo.
#include "res://entities/runner/runner_pose.gdshaderinc"
uniform vec4 body_color : source_color = vec4(0.6, 0.3, 0.9, 1.0);
uniform vec4 baked_color : source_color = vec4(0.6, 0.3, 0.9, 1.0);
uniform sampler2D color_map : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D surface_map : filter_linear_mipmap_anisotropic;
uniform sampler2D normal_map : filter_linear_mipmap_anisotropic;
uniform float lamp_energy = 1.7;
uniform float brake = 0.0;            // 0 a 1: enciende las luces de atrás
uniform float reflection = 1.0;
// Luz de la zona: `key` tiñe el sol y el barniz; `fill` es lo que rebota. El alfa es la fuerza.
uniform vec4 key : source_color = vec4(1.0);
uniform vec4 fill : source_color = vec4(0.65, 0.75, 0.9, 0.7);

varying flat int wheel;
varying flat float side;
varying float along;

void vertex() {
	wheel = int(round(UV2.x * 8.0));
	side = UV2.y > 0.5 ? -1.0 : 1.0;
	along = VERTEX.z;
	NORMAL = pose_turn(wheel) * NORMAL;
	VERTEX = pose_point(VERTEX, wheel);
}

// Lo que un galpón le pone a una chapa: piso oscuro, horizonte, cielo y dos filas de tubos.
vec3 surroundings(vec3 way, float rough) {
	float blur = mix(0.03, 0.5, rough);
	vec3 light = mix(vec3(0.035, 0.034, 0.036), vec3(0.17, 0.20, 0.25),
			smoothstep(-0.12 - blur, 0.35 + blur, way.y));
	light += vec3(0.20, 0.18, 0.15) * smoothstep(0.22 + blur, 0.0, abs(way.y - 0.04));
	vec2 roof = way.xz / max(way.y, 0.08);
	float tube = smoothstep(0.10 + blur, 0.02, abs(abs(roof.x) - 0.75))
			* smoothstep(0.06, 0.35, way.y) * smoothstep(0.62, 0.40, abs(fract(roof.y * 0.35) - 0.5));
	return light + vec3(0.95, 1.0, 1.05) * tube * (1.0 - rough);
}

// La pintura del Runner toma poco color de la zona, para que se lo reconozca: casi todo le llega
// con el tono neutro de siempre. Metal, goma y vidrio toman la luz entera.
const vec3 LUMA = vec3(0.2126, 0.7152, 0.0722);
const vec3 NEUTRAL_KEY = vec3(1.0);
const vec3 NEUTRAL_FILL = vec3(0.745, 1.024, 1.543);      // el celeste del ambiente, con claridad 1

vec3 zone_light(vec4 light, vec3 neutral, float painted) {
	vec3 tone = light.rgb * light.a;
	return mix(tone, neutral * dot(tone, LUMA), painted * 0.8);
}

void fragment() {
	vec4 paint = texture(color_map, UV);
	vec4 surface = texture(surface_map, UV);
	vec4 shape = texture(normal_map, UV) * 2.0 - 1.0;
	vec3 bump = shape.xyz;
	bump.x *= side;
	vec3 world_normal = normalize(mat3(MODEL_MATRIX) * (pose_turn(wheel) * bump));
	NORMAL = normalize(mat3(VIEW_MATRIX) * world_normal);
	ALBEDO = paint.rgb * mix(vec3(1.0), body_color.rgb / max(baked_color.rgb, vec3(0.02)), paint.a);
	ROUGHNESS = surface.g;
	METALLIC = surface.b * 0.6;
	SPECULAR = 0.5;
	// Los dos lados comparten imagen: el alfa del relieve dice qué golpe y qué mugre lleva cada uno.
	float scar = clamp(shape.w * side, 0.0, 1.0);
	float grime = smoothstep(0.03, 0.4, scar) * 0.55;
	float bare = smoothstep(0.55, 0.75, scar);
	float torn = smoothstep(0.42, 0.5, scar) * (1.0 - bare);      // imprimante, antes de llegar al fierro
	ALBEDO *= mix(vec3(1.0), vec3(0.42, 0.34, 0.27), grime);
	ALBEDO = mix(mix(ALBEDO, vec3(0.42, 0.40, 0.37), torn), vec3(0.24, 0.17, 0.12), bare);
	ROUGHNESS = mix(surface.g + grime * 0.3, 0.5, bare);
	METALLIC = mix(METALLIC, 0.3, bare);
	AO = surface.r;
	AO_LIGHT_AFFECT = 0.35;
	// Reflejo de barniz: poco de frente, casi espejo de canto.
	vec3 eye = normalize(mat3(INV_VIEW_MATRIX) * VIEW);
	float facing = clamp(dot(world_normal, eye), 0.0, 1.0);
	float shine = 1.0 - surface.g;
	vec3 base = mix(vec3(0.05), ALBEDO, surface.b * 0.8);
	vec3 fresnel = base + (vec3(1.0) - base) * pow(1.0 - facing, 5.0);
	vec3 mirror = surroundings(reflect(-eye, world_normal), surface.g);
	mirror *= zone_light(key, NEUTRAL_KEY, 0.0);
	EMISSION = mirror * fresnel * shine * shine * surface.r * reflection * 1.6;
	// Los faros se alumbran solos: con toda la luz de la zona encima se ponen blancos.
	float lit = 1.0 - 0.7 * smoothstep(0.02, 0.2, surface.a);
	EMISSION += ALBEDO * (1.0 - METALLIC) * zone_light(fill, NEUTRAL_FILL, paint.a) * surface.r * lit;
	// Faros adelante; atrás, rojo tenue que se enciende al frenar.
	float tail = step(0.0, along);
	// Al frenar también se llena lo que iba apagado adentro del marco (`glow` bajo en la imagen).
	float lamp = mix(surface.a, max(surface.a, 0.8 * step(0.02, surface.a)), brake * tail);
	EMISSION += ALBEDO * lamp * lamp_energy * mix(1.0, 0.45 + 1.5 * brake, tail * step(paint.a, 0.5));
	// Al final, para que solo tiña lo que alumbran las luces de la escena.
	ALBEDO *= zone_light(key, NEUTRAL_KEY, paint.a) * lit;
}
