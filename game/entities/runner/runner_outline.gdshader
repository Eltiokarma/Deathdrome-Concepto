shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;
// Contorno del color del Runner: de cerca casi no está; de lejos crece y marca al rival.
// A media distancia `shade` lo aclara o lo oscurece según el piso, para despegarlo del fondo.
// Lejos lo que hay detrás es el muro y no el piso: ahí vuelve a su color.
#include "res://entities/runner/runner_pose.gdshaderinc"
uniform vec4 outline_color : source_color = vec4(1.0);
uniform float width = 0.007;
uniform float keep_distance = 5.0;
uniform float shade = 1.0;

varying float ink;

void vertex() {
	int wheel = int(round(UV2.x * 8.0));
	vec3 smooth_normal = pose_turn(wheel) * (COLOR.rgb * 2.0 - 1.0);
	VERTEX = pose_point(VERTEX, wheel);
	float distance_m = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	float grow = distance_m / keep_distance * smoothstep(2.0, 11.0, distance_m);
	ink = mix(shade, 1.0, smoothstep(14.0, 24.0, distance_m));
	VERTEX += smooth_normal * COLOR.a * width * grow;
}

void fragment() {
	if (COLOR.a < 0.5) {
		discard;
	}
	ALBEDO = outline_color.rgb * ink;
}
