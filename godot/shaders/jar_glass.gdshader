shader_type spatial;
// The tip jar's glass (scripts/tip_jar.gd): nearly nothing seen straight on, a pale rim where it turns away from you, as thick glass has.
render_mode blend_mix, depth_draw_never, cull_back, specular_schlick_ggx;
uniform vec4 tint : source_color = vec4(0.80, 0.93, 0.95, 1.0);
uniform float body : hint_range(0.0, 1.0) = 0.10;
uniform float rim : hint_range(0.0, 1.0) = 0.62;

void fragment() {
	float turn = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
	ALBEDO = tint.rgb;
	ROUGHNESS = 0.12;
	SPECULAR = 0.5;
	ALPHA = mix(body, rim, turn);
}
