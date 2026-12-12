shader_type spatial;
// 1.0's scene.fog (THREE.FogExp2): 1 - exp(-(density * view depth)^2) towards the horizon colour, in linear light before the
// tonemap. Godot's own fog is plain exponential, so NightSky draws this on a full-screen quad first in the transparent pass:
// it fogs the opaque scene and leaves the sky clear like 1.0's dome (fog:false). ck_fog (project.godot): rgb linear, a density.
render_mode unshaded, fog_disabled, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled;

global uniform vec4 ck_fog;
global uniform vec4 ck_alpen;       // only xyz here: the sun's direction (sky.gd)
global uniform vec2 ck_fog_drive;   // x density scale, y most fog (world.gd / mountain_road.gd thin it on the drive; 1, 1 in the inn)
global uniform vec4 ck_wind;        // x, z: the wind in m/s (snowfall.gd); the mist drifts with it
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

void fragment() {
	float d = texture(depth_tex, SCREEN_UV).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
	vec3 vp = v.xyz / v.w;
	vec3 wp = (INV_VIEW_MATRIX * vec4(vp, 1.0)).xyz;
	vec3 dir = normalize(wp - CAMERA_POSITION_WORLD);
	// 2.0 on top of 1.0's exp2 fog: the haze lies low and thins up the slopes (so the peaks stay crisp above it), and at golden
	// hour the haze toward the sun scatters its warm light, so the sunset glow is a soft gradient and not a flat brown wash
	vec3 ray = wp - CAMERA_POSITION_WORLD;
	float dist = length(ray);   // distance along the ray, not view depth: the haze no longer slides when the head turns
	// the haze lies low and thins up the slopes (so the peaks stay crisp above it): its density, averaged along the ray from the
	// eye to the surface, so looking down into the valley crosses the haze and looking out from inside it keeps the near fog
	float b = 0.012;
	float y0 = max(CAMERA_POSITION_WORLD.y - 3.0, 0.0), y1 = max(wp.y - 3.0, 0.0);
	float dy = y1 - y0;
	float avg = abs(dy) > 0.5 ? (exp(-b * y0) - exp(-b * y1)) / (b * dy) : exp(-b * 0.5 * (y0 + y1));
	float thin = mix(1.0, avg, 0.8);
	// drifting mist: sampled at two points on the ray, so near wisps move past and far banks swell and thin; stronger as the fog thickens
	float near = min(dist, 60.0);
	float m = 0.5 * (mist(CAMERA_POSITION_WORLD + dir * near * 0.35) + mist(CAMERA_POSITION_WORLD + dir * near * 0.85));
	float amp = mix(0.35, 0.6, smoothstep(0.02, 0.1, ck_fog.a));
	thin *= 1.0 + (m - 0.5) * 2.0 * amp;
	float k = ck_fog.a * ck_fog_drive.x * dist * thin;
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
	// soft knee into the cap: a hard min() made every far thing the same flat veil
	float f = 1.0 - exp(-k * k);
	f = most * (1.0 - exp(-f / most));
	// 8-bit haze gradients band into stripes: half a step of interleaved-gradient dither breaks them up
	f += (fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))) - 0.5) / 255.0;
	ALPHA = d > 0.0 ? clamp(f, 0.0, 1.0) : 0.0;   // reverse z: the sky is at 0
}
