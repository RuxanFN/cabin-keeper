shader_type spatial;
// Maplewood Falls' own water and all of it that runs outside the town (mountain_road.gd: maplewood_falls.glb, village_cliffs.glb): clay
// (clay_water.gdshaderinc), drawn after the night fog with a light haze of its own, as vista.gdshader does.
render_mode cull_disabled, depth_draw_always, shadows_disabled;

#include "res://shaders/clay_water.gdshaderinc"
global uniform vec4 ck_fog;
global uniform vec2 ck_fog_drive;
uniform int kind = 0;               // 0 still, 1 a river, 2 falls, 3 the foam where they land
uniform float wide = 5.0;           // the river's ribbon, metres
uniform vec3 centre = vec3(0.0);    // still: where the falls land (world x, z), and how far the rings go
uniform float grain = 1.0;          // falls: the ropes' size
uniform float speed = 1.6;
uniform float haze_k = 0.08;
uniform float haze_max = 0.3;
varying vec3 wp;

vec4 water(vec2 uv) {
	if (kind == 1) return cw_river(uv, wide, 0.0, TIME, speed);
	if (kind == 2) return cw_falls(uv * 6.0 / grain, TIME, speed / grain);
	if (kind == 3) return vec4(CW_FOAM * (0.9 + 0.1 * cw_n(wp.xz * 0.8 + TIME * 0.6)), 0.5);
	return cw_still(wp.xz, centre, TIME);
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (kind == 3) {   // it churns
		VERTEX += NORMAL * 0.10 * sin(TIME * 3.0 + (wp.x * 0.7 + wp.z * 0.9) / grain) * grain;
	}
}

void fragment() {
	vec4 c = water(UV);
	ALBEDO = c.rgb;
	ROUGHNESS = 0.35;
	SPECULAR = 0.4;
	EMISSION = c.rgb * (kind >= 2 ? 0.10 : 0.02);   // the falls still read at night
	ALPHA = 1.0;
	vec3 fogc = mix(ck_fog.rgb, vec3(dot(ck_fog.rgb, vec3(0.3, 0.59, 0.11))) * vec3(0.92, 0.96, 1.1), 0.35);
	float k = ck_fog.a * ck_fog_drive.x * haze_k * length(VERTEX);
	FOG = vec4(fogc, min(1.0 - exp(-k * k), haze_max));
}
