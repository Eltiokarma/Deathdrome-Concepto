// Pose del Runner en el vértice: el casco se hunde y se inclina; cada rueda gira, dobla y sube.
// Así todo el vehículo sigue siendo una sola malla. La pone RunnerPose; en cero, está quieto.
const int MAX_WHEELS = 8;
uniform vec3 wheel_at[MAX_WHEELS];
uniform vec3 wheel_pose[MAX_WHEELS];  // giro, dirección (radianes) y subida (m)
uniform vec3 body_pose = vec3(0.0);   // altura (m), cabeceo y balanceo (radianes)

mat3 spin_x(float a) {
	return mat3(vec3(1.0, 0.0, 0.0), vec3(0.0, cos(a), sin(a)), vec3(0.0, -sin(a), cos(a)));
}

mat3 spin_y(float a) {
	return mat3(vec3(cos(a), 0.0, -sin(a)), vec3(0.0, 1.0, 0.0), vec3(sin(a), 0.0, cos(a)));
}

mat3 spin_z(float a) {
	return mat3(vec3(cos(a), sin(a), 0.0), vec3(-sin(a), cos(a), 0.0), vec3(0.0, 0.0, 1.0));
}

// `wheel`: 0 es el casco; del 1 en adelante, el número de rueda.
mat3 pose_turn(int wheel) {
	if (wheel == 0) {
		return spin_x(body_pose.y) * spin_z(body_pose.z);
	}
	vec3 pose = wheel_pose[wheel - 1];
	return spin_y(pose.y) * spin_x(pose.x);
}

vec3 pose_point(vec3 point, int wheel) {
	if (wheel == 0) {
		return pose_turn(0) * point + vec3(0.0, body_pose.x, 0.0);
	}
	vec3 hub = wheel_at[wheel - 1];
	return pose_turn(wheel) * (point - hub) + hub + vec3(0.0, wheel_pose[wheel - 1].z, 0.0);
}
