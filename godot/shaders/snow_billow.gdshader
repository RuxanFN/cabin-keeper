shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
#include "res://shaders/mist.gdshaderinc"
// One billow of thrown-up powder snow (bough_snow.gd `cloud`). Its edge is eaten away by rolling noise as it thins, it is lit
// as a soft lump by the real lights, and it fades where it meets the ground, the trunk or your eye, so it never shows as a card.

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform sampler2D depth_tex : hint_depth_texture, filter_linear, repeat_disable;
varying float v_age;
varying float v_seed;

void vertex() {
	v_age = INSTANCE_CUSTOM.y;
	v_seed = fract(INSTANCE_CUSTOM.x * 1.37 + float(INSTANCE_ID) * 0.618);
	float s = length(MODEL_MATRIX[0].xyz);
	mat4 face = mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2] * s, MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = VIEW_MATRIX * face;
	float a = INSTANCE_CUSTOM.x + v_age * (v_seed - 0.5) * 0.8;
	VERTEX.xy = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * VERTEX.xy;
}

float density(vec2 uv) {
	vec2 q = uv * 2.0 - 1.0;
	float ball = 1.0 - dot(q, q);
	float n = texture(noise, uv * 0.55 + vec2(v_seed * 3.1, v_seed * 7.7) + vec2(0.02, -0.05) * v_age).r * 0.62
		+ texture(noise, uv * 1.5 + vec2(v_seed * 5.3, v_seed) + vec2(-0.04, 0.03) * v_age).r * 0.38;
	return ball * 0.9 + (n - 0.5) * 1.5 - 0.12 - v_age * 0.75;   // thinning eats it from the edge inward
}

void fragment() {
	float d = density(UV);
	float a = smoothstep(0.0, 0.75, d);
	vec2 e = vec2(0.03, 0.0);
	vec2 g = vec2(density(UV + e.xy) - density(UV - e.xy), density(UV + e.yx) - density(UV - e.yx));
	NORMAL = normalize(vec3(-g.x, g.y, 0.55));
	float z = texture(depth_tex, SCREEN_UV).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
	float gap = VERTEX.z - behind.z / behind.w;
	a *= smoothstep(0.0, 0.45, gap) * smoothstep(0.25, 1.1, -VERTEX.z);
	a *= smoothstep(0.0, 0.04, v_age) * (1.0 - smoothstep(0.6, 1.0, v_age));
	ALBEDO = vec3(0.90, 0.93, 0.98);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	ALPHA = a * 0.62;
	FOG = whited((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, length(VERTEX), CAMERA_POSITION_WORLD);
}

void light() {   // light goes into a cloud of snow and comes out soft all round
	float wrap = clamp((dot(NORMAL, LIGHT) + 0.7) / 1.7, 0.0, 1.0);
	DIFFUSE_LIGHT += wrap * ATTENUATION * LIGHT_COLOR / PI;
}
