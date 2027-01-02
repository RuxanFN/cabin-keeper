// The ice in the carburettor (car_fix.gd): flat, glassy faces, clear in the middle and white at the edges.
shader_type spatial;
render_mode cull_back, depth_prepass_alpha;

void fragment() {
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	NORMAL = dot(n, VIEW) < 0.0 ? -n : n;
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.5);
	ALBEDO = mix(vec3(0.30, 0.55, 0.72), vec3(0.92, 0.97, 1.0), edge);
	ALPHA = mix(0.55, 0.95, edge);
	ROUGHNESS = 0.05;
	SPECULAR = 0.9;
}
