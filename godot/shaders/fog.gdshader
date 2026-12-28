shader_type spatial;
// 1.0's scene.fog (THREE.FogExp2): 1 - exp(-(density * view depth)^2) towards the horizon colour, in linear light before the
// tonemap. Godot's own fog is plain exponential, so NightSky draws this on a full-screen quad first in the transparent pass:
// it fogs the opaque scene and leaves the sky clear like 1.0's dome (fog:false). ck_fog (project.godot): rgb linear, a density.
render_mode unshaded, fog_disabled, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled;

global uniform vec4 ck_fog;
global uniform vec4 ck_alpen;       // only xyz here: the sun's direction (sky.gd)
global uniform vec2 ck_fog_drive;   // x density scale, y most fog (world.gd / mountain_road.gd thin it on the drive; 1, 1 in the inn)
#include "mist.gdshaderinc"
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	float d = texture(depth_tex, SCREEN_UV).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
	vec3 vp = v.xyz / v.w;
	vec3 wp = (INV_VIEW_MATRIX * vec4(vp, 1.0)).xyz;
	// 2.0 on top of 1.0's exp2 fog: the haze lies low and thins up the slopes (so the peaks stay crisp above it), and at golden
	// hour the haze toward the sun scatters its warm light, so the sunset glow is a soft gradient and not a flat brown wash
	float thin = mix(1.0, exp(-max(wp.y - 3.0, 0.0) * 0.012), 0.8);
	// fair weather: only air, from 160 m on and never much, so the valley's far side sits back a little and nothing near you greys
	float air = min(1.0 - exp(-pow(max(-vp.z - 160.0, 0.0) / 620.0, 1.4)), 0.34) * thin;
	float gold = clamp(1.0 - abs(ck_alpen.y - 0.05) / 0.35, 0.0, 1.0);
	vec3 col = ck_fog.rgb;
	float l = dot(col, vec3(0.3, 0.55, 0.15));
	col = mix(vec3(l), col, 1.25);   // a little more colour: the plain mix with grey read as mud
	// golden hour: the horizon colour is orange, so the haze takes a cool grey-lilac of the same brightness instead
	// (tinting the orange still lit the far trees orange, Kevin 2026-12-11)
	col = mix(col, vec3(l) * vec3(0.86, 0.86, 1.12), gold * 0.85);
	vec4 f = misted(vec4(col, air), wp, length(vp), CAMERA_POSITION_WORLD.y);
	ALBEDO = f.rgb;
	ALPHA = d > 0.0 ? f.a : 0.0;   // reverse z: the sky is at 0
}
