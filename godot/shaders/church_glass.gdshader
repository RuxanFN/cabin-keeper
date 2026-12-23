shader_type spatial;
// The church's stained glass (church.gd; Christian, 2026-12-23: "The stained glass in the church is not being affected properly by lighting"): it has no
// light of its own. Inside, each pane is as bright as what stands behind it: the low sun on the side it shines on, the sky by day, next to nothing by
// night. Outside by day it is dark glass with a shine on it, and after dark the lamps inside light it up.
render_mode cull_back;
#include "res://shaders/water.gdshaderinc"
global uniform vec4 ck_alpen;   // xyz: where the sun is (sky.gd)
uniform vec4 glass : source_color = vec4(1.0);
uniform bool inside = true;
varying vec3 mp;
varying vec3 wn;

void vertex() {
	mp = VERTEX;
	wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 sun = normalize(ck_alpen.xyz + vec3(0.0, 0.0001, 0.0));
	float day = smoothstep(-0.16, 0.25, sun.y);
	float thick = 0.85 + 0.45 * wq_noise(vec2(mp.x + mp.z, mp.y) * 9.0).x + 0.35 * wq_noise(vec2(mp.x + mp.z, mp.y) * 23.0).x;   // hand-blown: uneven
	vec3 through;
	if (inside) {
		vec3 low = mix(vec3(1.0, 0.50, 0.24), vec3(1.0, 0.93, 0.80), smoothstep(0.03, 0.5, sun.y));
		float on_it = max(dot(sun, -wn), 0.0) * smoothstep(-0.03, 0.08, sun.y);
		through = mix(vec3(0.020, 0.034, 0.075), vec3(0.40, 0.48, 0.66), day) + low * on_it * 1.9;
	} else {
		through = vec3(1.0, 0.76, 0.46) * mix(0.95, 0.10, day);
	}
	ALBEDO = glass.rgb * (inside ? 0.16 : 0.30);
	EMISSION = glass.rgb * through * thick;
	ROUGHNESS = 0.14;
	SPECULAR = 0.5;
}
