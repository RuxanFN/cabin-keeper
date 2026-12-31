shader_type spatial;
// 1.0's scene.fog (THREE.FogExp2): 1 - exp(-(density * view depth)^2) towards the horizon colour, in linear light before the
// tonemap. Godot's own fog is plain exponential, so NightSky draws this on a full-screen quad first in the transparent pass:
// it fogs the opaque scene and leaves the sky clear like 1.0's dome (fog:false). ck_fog (project.godot): rgb linear, a density.
render_mode unshaded, fog_disabled, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled;

global uniform vec4 ck_fog;
global uniform vec4 ck_alpen;       // only xyz here: the sun's direction (sky.gd)
global uniform vec2 ck_fog_drive;   // x density scale, y most fog (world.gd / mountain_road.gd thin it on the drive; 1, 1 in the inn)
#include "mist.gdshaderinc"
#include "air.gdshaderinc"
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	float d = texture(depth_tex, SCREEN_UV).r;   // reverse z: the sky is at 0
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
	vec3 vp = v.xyz / v.w;
	// the sky, and on a clear day everything near (no air under 160 m), would blend in nothing
	if (d <= 0.0 || (ck_mist.a <= 0.0 && ck_white.x <= 0.0 && -vp.z <= 160.0)) discard;
	vec3 wp = (INV_VIEW_MATRIX * vec4(vp, 1.0)).xyz;
	// 2.0 on top of 1.0's exp2 fog: a light air, thinner up the slopes, cool at golden hour
	vec4 f = misted(fair_air(wp, -vp.z), wp, length(vp), CAMERA_POSITION_WORLD);
	ALBEDO = f.rgb;
	ALPHA = f.a;
}
