shader_type spatial;
// The rock cut beside the mountain road (build_rock_cuts.py -> rock_cuts.glb). Its vertices carry the paint: RGB the rock's tone, A how much snow lies there.
render_mode cull_disabled;
#include "clay_detail.gdshaderinc"
#include "clay_snow.gdshaderinc"
#include "hewn_stone.gdshaderinc"
varying vec3 w_at;
varying vec3 w_n;
varying float v_snow;   // for light()

void vertex() {
	w_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	w_n = MODEL_NORMAL_MATRIX * NORMAL;
}

void fragment() {
	vec3 was = normalize(w_n);
	vec3 n = was;
	vec3 col = min(COLOR.rgb * 2.3, vec3(0.75));   // they face away from the sun most of the day: in the cliffs' own grey they were black
	float k = smoothstep(0.42, 0.58, COLOR.a);
	hewn_stone(w_at * 2.0, was, n, col, 1.0 - k);   // at half its size: these are a few metres high, not thirty
	float r = 0.92;
	v_snow = k;
	vec3 sky = snow_glow(col, (snow_inn_inv * vec4(w_at, 1.0)).xyz, n.y) * (1.0 - k) * mix(1.0, 0.25, smoothstep(0.0, 0.3, ck_alpen.y));   // the light the snow round it gets, or it is a black hole at night; less by day, when it turned the rock blue
	EMISSION = sky;
	if (k > 0.0) {
		vec3 glow;
		vec3 c = SNOW;
		clay_to_snow(k, w_at, true, CAMERA_POSITION_WORLD, c, n, r, glow);
		col = mix(col, c, k);
		EMISSION = sky + glow;
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = col;
	ROUGHNESS = r;
}

void light() {
	vec3 d, f;
	float dg;
	clay_light(NORMAL, VIEW, LIGHT, ALBEDO, ROUGHNESS, 0.0, 0.04, d, dg, f);
	DIFFUSE_LIGHT += mix(d * ATTENUATION * LIGHT_COLOR, snow_light(dot(NORMAL, LIGHT), ATTENUATION, LIGHT_COLOR), v_snow);
	SPECULAR_LIGHT += dg * f * SPECULAR_AMOUNT * ATTENUATION * LIGHT_COLOR * (1.0 - v_snow);
}
