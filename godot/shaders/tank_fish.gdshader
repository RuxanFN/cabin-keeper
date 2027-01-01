shader_type spatial;
// The pet shop's fish (scripts/pet_shop.gd): a white fish in its instance's colour, its back half swung from side to side.
uniform sampler2D skin : source_color, filter_linear_mipmap;
varying vec3 tint;

void vertex() {
	float back = smoothstep(0.03, -0.08, VERTEX.z);
	VERTEX.x += sin(TIME * 9.0 + INSTANCE_CUSTOM.x * 6.283 + VERTEX.z * 45.0) * 0.016 * back;
	tint = COLOR.rgb;
}

void fragment() {
	ALBEDO = texture(skin, UV).rgb * tint;
	ROUGHNESS = 0.45;
}
