shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled;
// One lick of a wood fire (fx.gd `flames`): a teardrop that sways, is torn by noise racing up it and breaks into loose wisps as
// it ages. Storybook bands of colour, pale gold at the heart to deep orange at the rim. Premultiplied, not additive, so many
// licks together stay fire-coloured instead of burning out to white.
uniform float bright = 1.0;
uniform float soft = 0.08;   // m over which it melts into logs and stones
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;

varying flat float v_age;
varying flat float v_seed;

void vertex() {
	v_age = INSTANCE_CUSTOM.y;
	v_seed = INSTANCE_CUSTOM.z;
	vec3 up = normalize(mix(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[1].xyz, 0.45));   // stands up, but still tall seen from above
	vec3 right = normalize(INV_VIEW_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(right * length(MODEL_MATRIX[0].xyz), 0.0), vec4(up * length(MODEL_MATRIX[1].xyz), 0.0),
			vec4(cross(right, up), 0.0), MODEL_MATRIX[3]);
}

void fragment() {
	float h = 1.0 - UV.y;
	float x = UV.x * 2.0 - 1.0;
	float t = TIME * (0.75 + v_seed * 0.35) + v_seed * 17.0;
	x += (sin(h * 4.5 - t * 6.5 + v_seed * 40.0) * 0.42 + sin(h * 8.0 - t * 10.0 + v_seed * 90.0) * 0.16) * h;
	float w = 0.72 * pow(sin(min(1.0, h * 2.0 + 0.12) * 1.5708), 0.8) * pow(1.0 - h, 0.75);
	float tear = texture(noise, vec2(x * 0.22 + v_seed * 3.0, h * 0.32 - t * 0.9)).r - 0.5;
	float v = (w - abs(x)) * 2.4 + tear * (0.35 + h * 1.5) - v_age * v_age * 1.3;
	float a = smoothstep(0.0, 0.16, v) * smoothstep(0.0, 0.12, v_age) * smoothstep(1.0, 0.85, abs(UV.x * 2.0 - 1.0)) * smoothstep(0.0, 0.05, h);
	float heat = v * 0.95 + 0.12 - h * 0.35 - v_age * 0.45;
	vec3 c = mix(vec3(0.85, 0.11, 0.015), vec3(1.5, 0.36, 0.04), smoothstep(0.0, 0.25, heat));
	c = mix(c, vec3(1.9, 0.85, 0.16), smoothstep(0.28, 0.55, heat));
	c = mix(c, vec3(2.1, 1.45, 0.55), smoothstep(0.65, 1.0, heat));
	float z = texture(depth_tex, SCREEN_UV).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
	a *= smoothstep(0.0, soft, VERTEX.z - behind.z / behind.w);
	ALBEDO = c * bright;
	PREMUL_ALPHA_FACTOR = a;
	ALPHA = a * 0.8;
}
