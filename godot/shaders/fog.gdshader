shader_type spatial;
// 1.0's scene.fog (THREE.FogExp2): 1 - exp(-(density * view depth)^2) towards the horizon colour, in linear light before the
// tonemap. Godot's own fog is plain exponential, so NightSky draws this on a full-screen quad first in the transparent pass:
// it fogs the opaque scene and leaves the sky clear like 1.0's dome (fog:false). ck_fog (project.godot): rgb linear, a density.
render_mode unshaded, fog_disabled, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled;

global uniform vec4 ck_fog;
global uniform vec4 ck_alpen;       // only xyz here: the sun's direction (sky.gd)
global uniform vec2 ck_fog_drive;   // x density scale, y most fog (world.gd / mountain_road.gd thin it on the drive; 1, 1 in the inn)
global uniform vec4 ck_key;         // xyz the moon's or sun's direction, w its brightness (0 at golden hour) (sky.gd)
global uniform vec4 ck_wind;        // x, z: the wind in m/s (snowfall.gd); the mist drifts with it
#include "res://shaders/mist.gdshaderinc"

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float hash3(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

float vnoise(vec3 p) {
	vec3 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash3(i), hash3(i + vec3(1, 0, 0)), f.x), mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), f.x), f.y),
			mix(mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), f.x), mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

// slow drifting banks of mist, ~0..1 around 0.5: two octaves, world space, carried by the wind
float mist(vec3 p) {
	vec3 w = vec3(ck_wind.x, 0.0, ck_wind.z) * TIME + vec3(TIME * 0.4, 0.0, TIME * 0.25);
	return vnoise((p - w) * vec3(0.035, 0.07, 0.035)) * 0.65 + vnoise((p - w * 1.6) * vec3(0.09, 0.15, 0.09)) * 0.35;
}

// the fog's amount along a ray from the eye: 1.0's exp2 on the haze's density, which lies low and thins up the slopes,
// averaged from the eye to the end (looking down into the valley crosses the haze, looking out from inside it keeps the near fog)
const float FOG_START = 15.0;   // m of clear air round the eye

float fog_k(vec3 from, vec3 to, float dist, float lie) {
	float b = 0.012;
	float y0 = max(from.y - 3.0, 0.0), y1 = max(to.y - 3.0, 0.0);
	float dy = y1 - y0;
	float avg = abs(dy) > 0.5 ? (exp(-b * y0) - exp(-b * y1)) / (b * dy) : exp(-b * 0.5 * (y0 + y1));
	// the yard round the keeper stays clear: the haze starts past FOG_START and builds gently, only the distance fogs over (Kevin)
	float de = max(dist - FOG_START, 0.0);
	return ck_fog.a * ck_fog_drive.x * de * mix(1.0, avg, lie) * mix(1.0, 0.45, mist_k(ck_fog.a));   // a foggy night soft, not harsh
}

void fragment() {
	float d = texture(depth_tex, SCREEN_UV).r;
	bool sky = d <= 0.0;   // reverse z: the sky is at 0
	vec2 ndc = SCREEN_UV * 2.0 - 1.0;
	vec4 vn = INV_PROJECTION_MATRIX * vec4(ndc, 1.0, 1.0);
	vec3 dir = normalize(mat3(INV_VIEW_MATRIX) * (vn.xyz / vn.w));
	vec3 eye = CAMERA_POSITION_WORLD;
	float fogk = mist_k(ck_fog.a);   // 0 fair weather .. 1 a foggy night or a storm
	float lie = mix(0.8, 0.45, fogk);               // real fog climbs the slopes; fair haze stays low
	float k;
	float dist;
	if (sky) {
		// the sky gets the haze too, but only as a band along the horizon: silhouettes melt into it instead of a cut-out line,
		// and on a foggy night the stars fade out low down
		dist = 600.0;
		k = fog_k(eye, eye + dir * dist, dist, lie);
	} else {
		vec4 v = INV_PROJECTION_MATRIX * vec4(ndc, d, 1.0);
		vec3 wp = (INV_VIEW_MATRIX * vec4(v.xyz / v.w, 1.0)).xyz;
		dist = distance(wp, eye);   // along the ray, not view depth: the haze no longer slides when the head turns
		k = fog_k(eye, wp, dist, lie);
	}
	// drifting mist: two points on the ray, so near wisps move past and far banks swell and thin; stronger as the fog thickens
	float near = min(dist, 60.0);
	float m = 0.5 * (mist(eye + dir * near * 0.35) + mist(eye + dir * near * 0.85));
	k *= 1.0 + (m - 0.5) * 2.0 * mix(0.35, 0.6, fogk);

	ALBEDO = mist_color(ck_fog.rgb, ck_fog.a, ck_alpen, ck_key, dir);

	// fair weather caps the far haze, so the valley and the mountains' feet never wash into a wall (Kevin, 2026-12-11);
	// storms and foggy nights (higher density) still close in fully. A soft knee into the cap: a hard min() made every far
	// thing the same flat veil
	float most = ck_fog_drive.y * mix(0.3, 0.8, fogk);   // even a foggy night keeps the far shapes faintly (not a wall)
	float f = 1.0 - exp(-k * k);
	f = most * (1.0 - exp(-f / most));
	if (sky) {
		f *= exp(-max(dir.y, 0.0) * mix(14.0, 1.1, fogk));   // a foggy night is mist overhead too: the stars only glimmer through
	}
	// 8-bit haze gradients band into stripes: half a step of interleaved-gradient dither breaks them up
	f += (fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))) - 0.5) / 255.0;
	ALPHA = clamp(f, 0.0, 1.0);
}
