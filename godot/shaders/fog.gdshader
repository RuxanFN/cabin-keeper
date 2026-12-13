shader_type spatial;
// 1.0's scene.fog (THREE.FogExp2): 1 - exp(-(density * view depth)^2) towards the horizon colour, in linear light before the
// tonemap. Godot's own fog is plain exponential, so NightSky draws this on a full-screen quad first in the transparent pass:
// it fogs the opaque scene and leaves the sky clear like 1.0's dome (fog:false). ck_fog (project.godot): rgb linear, a density.
render_mode unshaded, fog_disabled, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled;

global uniform vec4 ck_fog;
global uniform vec4 ck_alpen;       // only xyz here: the sun's direction (sky.gd)
global uniform vec2 ck_fog_drive;   // x density scale, y most fog (world.gd / mountain_road.gd thin it on the drive; 1, 1 in the inn)
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	float d = texture(depth_tex, SCREEN_UV).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
	vec3 vp = v.xyz / v.w;
	vec3 wp = (INV_VIEW_MATRIX * vec4(vp, 1.0)).xyz;
	vec3 dir = normalize(wp - CAMERA_POSITION_WORLD);
	// 2.0 on top of 1.0's exp2 fog: the haze lies low and thins up the slopes (so the peaks stay crisp above it), and at golden
	// hour the haze toward the sun scatters its warm light, so the sunset glow is a soft gradient and not a flat brown wash
	float thin = mix(1.0, exp(-max(wp.y - 3.0, 0.0) * 0.012), 0.8);
	// the haze lies only out by the mountains (Christian, 2026-12-12): clear for CLEAR_M in fair weather, closing in for storms
	float clear_m = 320.0 * (1.0 - smoothstep(0.03, 0.07, ck_fog.a));
	float k = ck_fog.a * ck_fog_drive.x * max(-vp.z - clear_m, 0.0) * thin;
	float gold = clamp(1.0 - abs(ck_alpen.y - 0.05) / 0.35, 0.0, 1.0);
	float sd = max(dot(dir, normalize(ck_alpen.xyz + vec3(1e-5))), 0.0);
	vec3 col = ck_fog.rgb;
	float l = dot(col, vec3(0.3, 0.55, 0.15));
	col = mix(vec3(l), col, 1.25);   // a little more colour: the plain mix with grey read as mud
	col += vec3(1.0, 0.52, 0.22) * (pow(sd, 3.0) * 0.5 + pow(sd, 12.0) * 0.6) * gold * 0.0;   // off: it lit the far trees orange (Kevin, 2026-12-11)
	// golden hour: the horizon colour is orange, so the haze takes a cool grey-lilac of the same brightness instead
	// (tinting the orange still lit the far trees orange, Kevin 2026-12-11)
	col = mix(col, vec3(l) * vec3(0.86, 0.86, 1.12), gold * 0.85);
	ALBEDO = col;
	// fair weather caps the far haze, so the valley and the mountains' feet never wash into a wall (Kevin, 2026-12-11);
	// storms and foggy nights (higher density) still close in fully
	float most = ck_fog_drive.y * mix(0.3, 1.0, smoothstep(0.03, 0.07, ck_fog.a));
	ALPHA = d > 0.0 ? min(1.0 - exp(-k * k), most) : 0.0;   // reverse z: the sky is at 0
}
