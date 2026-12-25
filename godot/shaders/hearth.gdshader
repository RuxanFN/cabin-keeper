shader_type spatial;
// The logs in the hearth (build_kitchen.py `billet`): painted at the corners, and their alpha is how hot the cracks glow.
uniform float glow = 1.0;

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.92;
	EMISSION = vec3(1.0, 0.16, 0.025) * COLOR.a * glow;
}
