shader_type spatial;
render_mode cull_disabled;
// The straw of the broom in your hands (scripts/wake.gd): it drags behind the stroke, springs forward at the end of it and spreads as you press.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform float bend = 0.0;     // m at the tips, along the broom's z
uniform float press = 0.0;    // 0-1
uniform float top = 0.34;     // the stitching: stiff from here up

void vertex() {
	float k = clamp((top - VERTEX.y) / top, 0.0, 1.0);
	float own = 0.75 + 0.5 * fract(sin(floor(VERTEX.x * 90.0) * 12.99) * 437.5);
	VERTEX.z += bend * k * k * own;
	VERTEX.y += abs(bend) * k * k * 0.35;
	VERTEX.x *= 1.0 + press * 0.16 * k * k;
	VERTEX.z *= 1.0 + press * 0.25 * k;
}

void fragment() {
	ALBEDO = texture(albedo_tex, UV).rgb;
	NORMAL_MAP = texture(normal_tex, UV).xyz;
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
}
