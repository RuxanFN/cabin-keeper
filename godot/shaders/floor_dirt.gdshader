shader_type spatial;
render_mode depth_draw_never, cull_back;
// The first night's dust on the inn's floor (scripts/wake.gd): `map` says how much lies where, 0 where the broom has been.
uniform sampler2D map : filter_linear, repeat_disable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform float fade = 1.0;
varying vec3 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	float d = texture(map, UV).r;
	float big = texture(noise, at.xz * 0.45).r;
	float fine = texture(noise, at.xz * 2.7 + 0.37).r;
	float a = smoothstep(0.12, 0.75, d * (0.55 + 0.9 * big)) * (0.62 + 0.38 * fine);
	ALBEDO = mix(vec3(0.33, 0.27, 0.215), vec3(0.62, 0.55, 0.46), smoothstep(0.3, 0.75, fine * 0.6 + big * 0.4));
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
	ALPHA = a * 0.86 * fade;
}
