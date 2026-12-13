shader_type spatial;
render_mode cull_disabled, shadows_disabled;
// The 2.0 card pines (pine_cards.glb, Pines.look): pine.gdshader's per-tree tint, bough shading, wrap light, cold night glow
// and golden-hour rim, on the spray atlas, alpha-cut. Without this the warm low sun turned the dark sprays brown.

uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic;
uniform float height = 5.0;
global uniform vec4 ck_alpen;
#include "res://shaders/tree_sway.gdshaderinc"

varying vec3 v_tint;
varying float v_shade;

void vertex() {
	vec2 o = MODEL_MATRIX[3].xz;
	float a = h1(o);
	float b = h1(o + 17.7);
	v_tint = mix(vec3(0.9, 1.0, 1.08), vec3(1.1, 1.04, 0.88), a) * (0.88 + b * 0.24);
	float y = clamp(VERTEX.y / height, 0.0, 1.0);
	v_shade = mix(0.85, 1.05, y);
	VERTEX = tree_sway(VERTEX, MODEL_MATRIX, TIME, height);
}

void fragment() {
	vec4 t = texture(tex, UV);
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	float snow = smoothstep(0.55, 0.8, min(t.r, min(t.g, t.b)));   // the white lying keeps its colour, the needles take the tint
	vec3 g = t.rgb * COLOR.rgb * v_tint * v_shade;
	ALBEDO = mix(g, t.rgb * mix(0.9, 1.0, v_shade), snow);
	ROUGHNESS = 0.92;
	SPECULAR = 0.2;
	EMISSION = ALBEDO * vec3(0.04, 0.06, 0.1);
	float gold = clamp(1.0 - abs(ck_alpen.y - 0.05) / 0.35, 0.0, 1.0);
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float toward = clamp(dot(wn, normalize(ck_alpen.xyz + vec3(1e-5))) * 0.5 + 0.5, 0.0, 1.0);
	EMISSION += vec3(1.0, 0.5, 0.2) * 0.1 * toward * toward * gold * 0.18 * v_shade;
}

void light() {
	float nl = dot(NORMAL, LIGHT);
	float wrap = clamp((nl + 0.45) / 1.45, 0.0, 1.0);
	DIFFUSE_LIGHT += wrap * ATTENUATION * LIGHT_COLOR / PI;
	DIFFUSE_LIGHT += clamp(-nl, 0.0, 1.0) * 0.18 * ATTENUATION * LIGHT_COLOR * vec3(0.6, 1.0, 0.5) / PI;
}
