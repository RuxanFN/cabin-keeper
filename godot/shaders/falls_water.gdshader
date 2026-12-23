shader_type spatial;
// Maplewood Falls' own water and all of it that runs outside the town (mountain_road.gd: maplewood_falls.glb, village_cliffs.glb): the town's classic
// water (run_water.gdshaderinc), drawn after the night fog with a light haze of its own, as vista.gdshader does.
render_mode cull_disabled, depth_draw_always, shadows_disabled;

#include "res://shaders/run_water.gdshaderinc"
global uniform vec4 ck_fog;
global uniform vec2 ck_fog_drive;
uniform vec4 deep : source_color = vec4(0.08, 0.16, 0.21, 1.0);      // town_water.gdshader's
uniform vec4 shallow : source_color = vec4(0.32, 0.46, 0.52, 1.0);
uniform int kind = 0;               // 0 still, 1 a river, 2 falls, 3 the foam where they land
uniform float grain = 1.0;          // falls: the streaks' size
uniform float speed = 1.1;          // metres a second
uniform float haze_k = 0.08;
uniform float haze_max = 0.3;
varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (kind == 3) {   // it churns
		VERTEX += NORMAL * 0.10 * sin(TIME * 3.0 + (wp.x * 0.7 + wp.z * 0.9) / grain) * grain;
	}
}

void fragment() {
	vec3 col;
	SPECULAR = 0.5;
	if (kind == 2) {   // UVs in metres / 6 both ways
		vec4 c = rw_falls(vec2(UV.x * 0.9, rw_down(UV) * 1.0) / grain, TIME * speed / 6.0 / grain, 0.0);
		col = c.rgb;
		ROUGHNESS = 0.3;
		NORMAL_MAP = vec3(0.5 + (c.a - 0.5) * 0.5, 0.5, 1.0);
		EMISSION = col * 0.06;   // the falls still read at night
	} else if (kind == 3) {
		col = vec3(0.92, 0.96, 0.98) * (0.9 + 0.1 * (wq_noise(wp.xz * 0.8 + TIME * 0.6).x + 0.5));
		ROUGHNESS = 0.5;
		EMISSION = col * 0.06;
	} else {
		vec3 r = wq_ripples(wp.xz, TIME, 0.6, length(fwidth(wp.xz)));
		float wk = wq_wind_k();
		vec2 g = r.yz * (0.08 + 0.14 * wk);
		float tone = r.x + 0.5;
		if (kind == 1) {
			vec3 w = rw_river(vec2(UV.x, rw_down(UV)), TIME * speed / 6.0, TIME);
			tone = w.x;
			NORMAL_MAP = normalize(vec3(-(vec2(w.y, -w.z) + g), 1.0)) * 0.5 + 0.5;
		} else {
			NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(-g.x, 1.0, -g.y)), 0.0)).xyz);
		}
		col = mix(deep.rgb, shallow.rgb, tone * 0.35);
		ROUGHNESS = 0.05 + 0.05 * wk;
		SPECULAR = 0.6;
	}
	ALBEDO = col;
	ALPHA = 1.0;
	vec3 fogc = mix(ck_fog.rgb, vec3(dot(ck_fog.rgb, vec3(0.3, 0.59, 0.11))) * vec3(0.92, 0.96, 1.1), 0.35);
	float k = ck_fog.a * ck_fog_drive.x * haze_k * length(VERTEX);
	FOG = vec4(fogc, min(1.0 - exp(-k * k), haze_max));
}
