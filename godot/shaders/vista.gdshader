shader_type spatial;
// The drive's far scenery (road_vista.glb: the valley's lake, the layered ridges, the fog bands; and the far village). The
// night fog (sky.gd's fog quad, ck_fog) hides everything past about 60 m, so these draw after that quad (in the transparent
// pass, alpha 1) and haze themselves toward the same colour at haze_k of its density, capped so the peaks always read.
// band > 0 makes a soft fog band instead: the fog colour, fading in and out between band_lo and band_hi (world height).
render_mode cull_disabled, depth_draw_always;

global uniform vec4 ck_fog;
global uniform vec2 ck_fog_drive;
#include "mist.gdshaderinc"
#include "clay_detail.gdshaderinc"
#include "clay_snow.gdshaderinc"   // the snow on the clay you can walk up to (the village's cliffs, banks and bowl)
#include "low_sun.gdshaderinc"
#include "air.gdshaderinc"
#include "hewn_stone.gdshaderinc"
uniform vec4 albedo : source_color = vec4(1.0);
uniform vec3 emission : source_color = vec3(0.0);
uniform float emission_energy = 0.0;
uniform float sky_glow = 0.0;   // snow: a glow that follows the sky's brightness (reads backlit by day, dark at night)
uniform float facet = 0.0;   // ridges: toon facet light, and how much light a face turned away still gets (see light())
uniform float haze_k = 0.3;
uniform float haze_max = 0.85;
uniform float band = 0.0;
uniform float band_lo = 0.0;
uniform float band_hi = 1.0;
// massif > 0: the mountains (build_ranges.py), their snow and rock traced from Kevin's drawings (trace_peaks.py); no night fog, a light haze low at the feet (foot_lo..foot_hi) and a fixed aerial-perspective
// tint toward the sky's horizon colour (far_tint, the far rings).
uniform float massif = 0.0;
uniform vec3 snow_col : source_color = vec3(0.95, 0.97, 1.0);
uniform float foot_lo = -20.0;
uniform float foot_hi = 40.0;
uniform float far_tint = 0.0;
uniform float clay = 0.0;   // 1: a clay model (its baked colour and normal maps; the fishing village; with massif, the falls' mountain: one more peak of the ranges)
uniform sampler2D rock_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;   // the clay rock of the falls' mountain's ribs (build_mountain_rock.py), alpha its snowy ledges
uniform sampler2D rock_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D tex : source_color, hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D ntex : hint_normal, filter_linear_mipmap_anisotropic;
uniform float rocky = 0.0;   // 1: a cliff: hewn stone laid over it (stone_tex), sharp however near you stand
uniform bool ringed = false;   // its snow is in the ground map, so the ring draws it near you
uniform bool shaded = false;   // the sun's shadows fall on it: the rocks, bridges, stalls and the shore down in the valley, which glowed white in the shade. The mountains and cliffs are too far off for them
uniform float lift = 1.0;   // under 1: opens up a clay model's darks (rock in its own shade read as black)
uniform float fade = 0.0;   // 1: gone where UV.x is 0 (the shore's snow at its rim); 2: a trodden path, soft at both edges
uniform float vcol = 0.0;   // 1: coloured by its vertices (the maples)
uniform float ice = 0.0;   // 1: the lake's frozen shelf: cloudy, cracked, the snow blown over it in drifts
uniform float massif_h = 150.0;   // the range's height: scales its rock bands and snow noise
uniform bool painted = false;   // massif: the hills' pines (Pines.hill_mesh): `tex` Kevin's paint, `rock_tex` his far pine's, whose UVs start at 4
uniform bool mapped = false;   // massif: a mountain with maps of its own (trace_peaks.py); else its vertices carry what peak_tex does
uniform sampler2D peak_tex : filter_linear_mipmap_anisotropic;   // R snow (its edge at half), G open sky (1) or hollow (0), B the rock's own tone
uniform sampler2D peak_n : filter_linear_mipmap_anisotropic;   // which way it faces: right, up, toward the viewer, in the mountain's own axes
uniform vec3 rock_col : source_color = vec3(0.47, 0.49, 0.57);
varying mat3 to_world;
varying vec3 wp;
varying vec3 wn_;   // its normal in the world
varying float v_snow;   // how much of this pixel is the one snow, for light()
varying vec4 mc0;   // its vertex colour. mapped: R 1 on a mountain's back, which is its front mirrored

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn_ = MODEL_NORMAL_MATRIX * NORMAL;
	mc0 = COLOR;
	to_world = MODEL_NORMAL_MATRIX;
}

// 1 from the late afternoon until morning: the valley's floor loses the sun before the peaks do
float late_sun() {
	return 1.0 - smoothstep(0.42, 0.62, ck_alpen.y);
}

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	v_snow = 0.0;
	// dusk's rose haze, pulled a third toward grey-blue so the banks and far ridges stay soft, not candy pink
	vec3 fogc = mix(ck_fog.rgb, vec3(dot(ck_fog.rgb, vec3(0.3, 0.59, 0.11))) * vec3(0.92, 0.96, 1.1), 0.35);
	float k = ck_fog.a * ck_fog_drive.x * haze_k * length(VERTEX);
	float haze = min(1.0 - exp(-k * k), haze_max);
	if (band > 0.0) {
		float t = clamp((wp.y - band_lo) / (band_hi - band_lo), 0.0, 1.0);
		ALBEDO = vec3(0.0);
		EMISSION = fogc * 1.08;
		ALPHA = band * smoothstep(0.0, 0.4, t) * smoothstep(1.0, 0.5, t);
	} else if (massif > 0.0) {
		// low-poly facets: light from the true face normal; snow from the smooth one, so it lies in fields and couloirs
		vec3 fn = normalize(cross(dFdy(VERTEX), dFdx(VERTEX)) + vec3(0.0, 0.0, 1e-12));   // never of length 0: that is NaN
		fn = dot(fn, VERTEX) > 0.0 ? -fn : fn;
		// light mostly from the facet, partly from the landform: flat-shaded, but one face of a mountain reads as one face
		vec3 wf = normalize((INV_VIEW_MATRIX * vec4(fn, 0.0)).xyz);
		float sc = 1.0 / massif_h;
		float day = smoothstep(0.1, 0.4, ck_alpen.y);   // the day look (Kevin, 2026-12-28: "super bright"): dimmer than the snow you stand on, a sunny and a blue side
		float nz = vnoise(wp.xz * sc * 1.6) * 0.65 + vnoise(wp.xz * sc * 6.0) * 0.35;
		float high = clamp(wp.y / massif_h, 0.0, 1.0);
		vec3 map = mapped ? texture(peak_tex, UV).rgb : clamp(mc0.rgb, 0.0, 1.0);   // MSAA extrapolates it below 0 on sliver edges, pow() then gives NaN and the glow made a white star of that pixel
		float open = clay > 0.0 ? 1.0 : map.g;
		vec3 sn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
		float side = smoothstep(0.35, 0.65, abs(sn.x) / (abs(sn.x) + abs(sn.z) + 1e-4));
		vec3 bump = vec3(0.0);
		if (!mapped && !painted && clay == 0.0) {   // the hills: the peaks' rock as a tile, laid on from the two sides, the snow broken up by its faces
			vec2 ua = wp.xy / vec2(44.0, -76.0);
			vec2 ub = wp.zy / vec2(44.0, -76.0);
			vec3 t = mix(texture(peak_tex, ua).rgb, texture(peak_tex, ub).rgb, side);
			vec2 na = texture(peak_n, ua).xy * 2.0 - 1.0;
			vec2 nb = texture(peak_n, ub).xy * 2.0 - 1.0;
			bump = mix(vec3(na.x, na.y, 0.0), vec3(0.0, nb.y, nb.x), side) * smoothstep(0.7, 0.95, t.g);   // not in the joints: they caught the sun like mortar
			map = vec3(map.r + (t.b - 0.5) * 0.7 * (1.0 - abs(map.r * 2.0 - 1.0)), map.g * t.g, t.b + (map.b - 0.5) * 0.3);
		}
		// the snow's edge: crisp (Kevin: not jagged), only as soft as a pixel needs
		float aa = clamp(fwidth(map.r), 0.03, mapped ? 1.0 : 0.1);   // the hills' tile jumps at every joint: unclamped, each was a pale line
		float snow = smoothstep(0.5 - aa, 0.5 + aa, map.r);
		// clay (Christian, 2026-12-22): the falls' mountain's own maps, its ribs' rock a tile.
		// The tile is laid on from the two sides, blocks about a sixteenth of the range's height, never under 9 m
		float ts = 1.0 / max(massif_h * 0.42, 60.0);
		vec4 rk = mix(texture(rock_tex, wp.xy * vec2(1.0, -1.0) * ts), texture(rock_tex, wp.zy * vec2(1.0, -1.0) * ts), side);
		if (clay > 0.0) {
			vec3 own = texture(tex, UV).rgb;
			snow = smoothstep(0.34, 0.62, own.g);
			// its smooth snow flanks: bare ribs down the fall line, as on the ranges
			float rib = vnoise(vec2((wp.x + wp.z) * 0.08, wp.y * 0.018)) * 0.6 + vnoise(vec2((wp.x - wp.z) * 0.13, wp.y * 0.03 + 5.0)) * 0.4;
			float bare = smoothstep(0.53, 0.56, rib) * smoothstep(0.80, 0.66, sn.y) * snow;
			rk = vec4(mix(own, rk.rgb, bare), 0.0);
			snow *= 1.0 - bare;
			// from the road it is one more of Kevin's peaks (2026-12-28): their rock, laid on as on the hills, and broad snowfields with a crisp edge.
			// Its own small stones and flecks of snow, busy beside them, are for the walk up to its pool
			float as_peak = smoothstep(60.0, 140.0, length(VERTEX));
			vec2 pa = wp.xy / vec2(64.0, -110.0);
			vec2 pb = wp.zy / vec2(64.0, -110.0);
			vec3 pt = mix(texture(peak_tex, pa).rgb, texture(peak_tex, pb).rgb, side);
			float field = vnoise(vec2((wp.x + wp.z) * 0.021 + wp.y * 0.012, wp.y * 0.016)) * 0.6 + vnoise(vec2((wp.x - wp.z) * 0.045, wp.y * 0.03 + 9.0)) * 0.25;
			float lies = field + 0.12 * sn.y + 0.12 * (pt.b - 0.5) + 0.10 * smoothstep(0.75, 1.0, high) - 0.48;   // hardly by its own bumps: they flecked it
			float fa = max(fwidth(lies), 0.012);
			snow = mix(snow, smoothstep(-fa, fa, lies), as_peak);
			rk.rgb = mix(rk.rgb, rock_col * (0.35 + 1.3 * pt.b), as_peak);
			open = mix(1.0, pt.g, as_peak * (1.0 - snow));
			NORMAL_MAP = texture(ntex, UV).rgb;
			NORMAL_MAP_DEPTH = 1.0 - 0.8 * as_peak;
		} else {
			rk = vec4(rock_col * (0.35 + 1.3 * map.b), 0.0);
			if (painted) {
				vec2 ux = dFdx(UV), uy = dFdy(UV);
				rk.rgb = UV.x > 2.0 ? textureGrad(rock_tex, UV - vec2(4.0, 0.0), ux, uy).rgb : textureGrad(tex, UV, ux, uy).rgb;
				snow = smoothstep(0.28, 0.42, min(rk.r, min(rk.g, rk.b)));   // his painted snow, as in pine_tripo.gdshader
				open = mix(1.0, clamp(rk.b / 0.82, 0.0, 1.0), 0.6 * snow);
			}
			if (mapped) {
				vec3 n = texture(peak_n, UV).rgb * 2.0 - 1.0;
				n.z *= mc0.r > 0.5 ? -1.0 : 1.0;
				sn = normalize(to_world * n);
				wf = sn;
			} else {
				sn = normalize(wn_);
				wf = painted ? sn : normalize(mix(wf, sn, max(0.6, snow)) + bump * 0.9 * (1.0 - snow));
			}
			NORMAL = normalize((VIEW_MATRIX * vec4(wf, 0.0)).xyz);
		}
		vec3 rock = pow(max(rk.rgb, vec3(0.0)), vec3(lift)) * (0.9 + 0.12 * vnoise(wp.xz * sc * 5.0));   // a little bluer up high
		rock = mix(rock * vec3(1.0, 0.99, 1.01), rock * vec3(0.95, 0.99, 1.07), high);   // cool grey-blue, never tan
		// wind-packed snow: long faint drifts across the prevailing wind (from the west)
		vec2 wd = vec2(0.94, 0.34);
		float streak = vnoise(vec2(dot(wp.xz, wd) * sc * 3.0, dot(wp.xz, vec2(-wd.y, wd.x)) * sc * 26.0));
		vec3 sc_ = snow_col * (0.95 + 0.07 * streak);
		// the lower slopes and the hollows sit darker, so each formation stands off the next
		float ao = mix(0.86, 1.0, smoothstep(0.05, 0.55, high)) * mix(1.0, open, mix(0.6, 0.35, snow));
		ALBEDO = mix(rock, sc_, snow) * ao;
		float back = 1.0 - exp(-max(length(VERTEX) - 90.0, 0.0) / 700.0);   // 0 close by, 1 far off
		ALBEDO *= mix(vec3(1.0), mix(vec3(0.94, 0.96, 0.98), vec3(0.88, 0.92, 0.98), back), day);
		float low = low_sun();
		AO = 1.0 - 0.25 * day - 0.35 * low;   // the valley's bounce does not reach up there: without this the shaded sides came out white
		ROUGHNESS = 1.0;
		SPECULAR = 0.0;
		// moonlit snow glows softly, the faces that look up the most; nothing by day next to the sun
		EMISSION = sc_ * snow * (0.006 + 0.014 * clamp(wf.y, 0.0, 1.0)) * ao + ALBEDO * vec3(0.05, 0.075, 0.15) * low;   // toned down: it read as a glow
		// alpenglow: once the sun is down, the high snow keeps a rose light that sinks up the peaks as the earth's shadow rises
		if (ck_alpen.w > 0.0) {
			float sline = clamp(0.25 - ck_alpen.y * 5.0, 0.05, 0.98);
			vec2 sh = normalize(ck_alpen.xz + vec2(1e-4));
			float face = 0.45 + 0.55 * clamp(dot(normalize(wf.xz + vec2(1e-4)), sh) * 0.5 + 0.5, 0.0, 1.0);
			float lit = smoothstep(sline - 0.22, sline + 0.12, high + (nz - 0.5) * 0.12);   // wide, soft edge: no hard glow line on the peaks
			float up = smoothstep(sline, 1.0, high);   // warmer peach at the very top, softer rose lower down
			vec3 glow = mix(vec3(0.9, 0.5, 0.52), vec3(1.0, 0.68, 0.55), up);
			EMISSION += glow * mix(0.06, 1.0, snow) * lit * lit * face * ck_alpen.w * 0.16;
		}
		ALPHA = 1.0;
		// aerial perspective: the farther the range, the bluer and paler, and at golden hour the haze toward the sun glows warm
		float gold = clamp(1.0 - abs(ck_alpen.y - 0.05) / 0.35, 0.0, 1.0);
		float sd = max(dot(normalize(wp - CAMERA_POSITION_WORLD), normalize(ck_alpen.xyz + vec3(1e-5))), 0.0);
		float air = clamp(length(VERTEX) / 2600.0, 0.0, 1.0) * (0.25 + far_tint);
		vec3 cool = mix(fogc, vec3(0.62, 0.7, 0.92), 0.35 * gold);
		ALBEDO = mix(ALBEDO, cool * (0.55 + 0.3 * high), clamp(air * 0.7, 0.0, 0.5));
		EMISSION += vec3(1.0, 0.55, 0.28) * (pow(sd, 4.0) * 0.18 + pow(sd, 16.0) * 0.25) * gold * snow * (0.4 + 0.6 * clamp(wf.y + 0.3, 0.0, 1.0)) * 0.2;
		float feet = 1.0 - smoothstep(foot_lo, foot_hi, wp.y + (vnoise(wp.xz * 0.02) - 0.5) * (foot_hi - foot_lo) * 0.5);
		float ht = clamp(high * 1.4, 0.0, 1.0);   // the upper slopes never fog over fully, so far ranges keep their facets and snow
		// toned down (Kevin, 2026-12-11): the feet melt into the near fog at about a third of the old strength, a little dimmer, never a glowing wall
		FOG = vec4(fogc * 0.85, min(feet * (1.0 - ht * 0.6) * 0.3 + far_tint * 0.5, 0.2 + 0.2 * (1.0 - ht)));
		// by day a blue veil of air, thicker low down and far off, so each range stands behind the last
		FOG = mix(FOG, vec4(mix(ck_fog.rgb, vec3(0.3, 0.52, 0.86), 0.6) * 0.85, max(FOG.a, back * mix(0.24, 0.13, ht))), day);
		if (!mapped && clay == 0.0) FOG.a *= 0.3;   // the hills stand nearer than the peaks: as thick on them, it was a pale wall
		// close by it is the ground you stand on: the one snow, and the ground's own fog
		float here = painted || clay > 0.0 ? 0.0 : 1.0 - smoothstep(mapped ? 120.0 : 450.0, mapped ? 320.0 : 900.0, length(VERTEX));
		if (here > 0.0) {
			FOG = mix(FOG, fair_air(wp, -VERTEX.z), here * (1.0 - smoothstep(120.0, 320.0, length(VERTEX))));
			vec3 c = SNOW;
			vec3 wn = sn;
			float r = 1.0;
			vec3 glow;
			clay_to_snow(1.0, wp, true, CAMERA_POSITION_WORLD, c, wn, r, glow);
			v_snow = snow * here;
			ALBEDO = mix(ALBEDO, c * mix(0.75, 1.0, open), v_snow);
			EMISSION = mix(EMISSION, glow, v_snow);
			AO = mix(AO, 1.0, v_snow);
			NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(wn, 0.0)).xyz, v_snow));
		}
		FOG = misted(FOG, wp, length(VERTEX), CAMERA_POSITION_WORLD);
	} else {
		ALBEDO = albedo.rgb;
		float k_snow = 0.0;
		if (ice > 0.0) {
			vec2 at = wp.xz;
			float near = 1.0 - smoothstep(25.0, 60.0, length(VERTEX));   // the cracks only where they can be seen: farther off they shimmer
			float lies = vnoise(at * 0.45) * 0.55 + vnoise(at * 1.3 + 7.0) * 0.3 + vnoise(at * 4.1) * 0.15;
			float split = abs(vnoise(at * 0.8 + 0.7 * vnoise(at * 1.9 + 3.0)) - 0.5);
			ALBEDO *= mix(vec3(0.5, 0.68, 0.78), vec3(0.85, 0.95, 1.0), vnoise(at * 2.2 + 3.0));
			ALBEDO = mix(ALBEDO, vec3(0.86, 0.93, 0.97), (1.0 - smoothstep(0.004, 0.02, split)) * 0.6 * near);
			k_snow = smoothstep(0.38, 0.56, lies);
			ALBEDO = mix(ALBEDO, SNOW, k_snow);
			ROUGHNESS = 0.35;
		}
		if (clay > 0.0) {
			vec3 own = texture(tex, UV).rgb;
			k_snow = rocky > 0.0 ? cliff_snow(own) : clay_snow(own);
			if (ringed && k_snow > 0.5 && under_ring(wp, 0.06)) discard;   // the ring draws it: the two crossed in hard creases. Only right on it: farther up, what was left of the drift hung in the air over the gap
			vec3 col = ALBEDO * mix(pow(own, vec3(lift)), own, k_snow);
			vec3 n = normalize(wn_);
			vec3 was = n;
			clay_detail(wp, n, col, length(VERTEX), 1.0 - k_snow);
			if (rocky > 0.0) col *= mix(vec3(1.06, 1.20, 1.42), vec3(1.0), k_snow);   // the mountains' cool grey, not brown
			if (rocky > 0.0) hewn_stone(wp, normalize(wn_), n, col, rocky * (1.0 - smoothstep(0.25, 0.5, k_snow)) * mix(1.0, 0.45, smoothstep(20.0, 90.0, length(VERTEX))));   // not on the snow, and softer far off, where the big shapes should read
			ALBEDO = col;
			vec3 t = texture(ntex, UV).xyz * 2.0 - 1.0;
			t.z = sqrt(max(0.0, 1.0 - dot(t.xy, t.xy)));
			NORMAL = normalize(normalize(TANGENT * t.x + BINORMAL * t.y + NORMAL * t.z) + (VIEW_MATRIX * vec4(n - was, 0.0)).xyz);
		}
		if (vcol > 0.0) {
			ALBEDO *= mc0.rgb;
		}
		if (facet > 0.0) {   // facets keep their shape in shade too: tops and one side a little paler
			vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
			ALBEDO *= mix(0.74 + 0.28 * wn.y + 0.12 * wn.x, 1.0, k_snow);
		}
		EMISSION = emission * emission_energy + ALBEDO * sky_glow * dot(fogc, vec3(0.3, 0.59, 0.11));
		if (k_snow > 0.0) {
			vec3 c = ALBEDO;
			vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
			float r = 1.0;
			vec3 glow;
			clay_to_snow(k_snow, wp, true, CAMERA_POSITION_WORLD, c, wn, r, glow);
			ALBEDO = c;
			if (rocky > 0.0) ALBEDO *= mix(vec3(1.0), mix(vec3(1.10, 1.04, 0.95), vec3(1.25, 1.08, 0.86), late_sun()), k_snow * smoothstep(0.0, 0.15, ck_alpen.y));   // by day the cliffs' ledges have only the sky's light: bright blue stripes
			NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
			ROUGHNESS = r;
			EMISSION += glow;
			v_snow = k_snow;
		}
		ALPHA = 1.0;
		if (fade > 1.5) {
			ALPHA = 0.75 * smoothstep(0.02, 0.30, min(UV.x, 1.0 - UV.x) + 0.16 * (vnoise(wp.xz * 1.7) - 0.5));
		} else if (fade > 0.5) {
			ALPHA = smoothstep(0.08, 0.92, UV.x + 0.25 * (vnoise(wp.xz * 0.6) - 0.5) * (1.0 - UV.x));
		}
		FOG = misted(vec4(fogc, haze), wp, length(VERTEX), CAMERA_POSITION_WORLD);
	}
}

// Faceted, a little toon: a face turned to the sun (or moon) is lit almost fully, one turned away falls off fast, so every
// peak reads as a lit flank and a shaded one even when the light is high or behind the range.
void light() {
	float nl = dot(NORMAL, LIGHT);
	float shade = LIGHT_IS_DIRECTIONAL && !shaded ? 1.0 : ATTENUATION;
	vec3 sun = LIGHT_COLOR;
	float sw = clamp((ALBEDO.b - 0.45) / 0.35, 0.0, 1.0);   // massif: 0 rock, 1 snow
	float lo = massif > 0.0 ? mix(0.3, 0.38, sw) : facet;   // shaded faces stay dark blue: snow a little paler than rock
	float day = massif > 0.0 ? smoothstep(0.1, 0.4, ck_alpen.y) : 0.0;
	float ramp = massif > 0.0 ? smoothstep(mix(-0.12, 0.1, day), mix(0.42, 0.85, day), nl) : smoothstep(-0.05, 0.3, nl);   // massif: a gentler terminator
	float k = (facet > 0.0 || massif > 0.0) ? mix(lo, 1.0, ramp) : max(nl, 0.0);
	vec3 tint = massif > 0.0 ? mix(mix(vec3(0.62, 0.76, 1.16), vec3(0.68, 0.84, 1.14), day), vec3(1.0), ramp) : vec3(1.0);   // cool blue in the shade
	if (massif == 0.0 && LIGHT_IS_DIRECTIONAL) {   // the cliffs down in the valley: the peaks have the low sun by then, and nothing throws their shadow this far. Unshaded, the village's glowed orange over blue snow
		shade *= mix(1.0, 0.2, low_sun());
	}
	if (massif > 0.0) {   // the far range's shadow climbs them as the sun goes down: warm tops over cold blue feet
		k *= ridge_shadow(wp.y / massif_h);
		if (!mapped && clay == 0.0) {   // the near hills and their pines stand in the valley, like its cliffs. In its shade the sky lights them, from all round and blue as the snow in front of them: the last of the sun made that snow brown (Kevin, 2026-12-29)
			float late = late_sun();
			float dusk = late * (1.0 - smoothstep(0.12, 0.35, ck_alpen.y));
			shade *= mix(1.0, mix(0.4, 0.8, smoothstep(0.02, -0.1, ck_alpen.y)), late);
			sun = mix(sun, vec3(dot(sun, vec3(0.3, 0.59, 0.11))) * vec3(0.50, 0.78, 1.55), 0.9 * dusk);
			nl = mix(nl, max(nl, 0.6), dusk);   // by night too: with the moon behind them their snow was black over a moonlit field
		}
	}
	float dim = massif > 0.0 ? 1.0 - 0.15 * clamp(1.0 - abs(ck_alpen.y - 0.05) / 0.35, 0.0, 1.0) : 1.0;   // the low sun lit the ranges too hot
	DIFFUSE_LIGHT += mix(sun * shade * k * tint * dim / PI, snow_light(nl, shade, sun), v_snow);
	if (massif > 0.0) {   // a soft sheen on the snow faces turned to the moon (or sun): crisp highlights on the lit flanks
		float sh = pow(clamp(dot(reflect(-LIGHT, NORMAL), VIEW), 0.0, 1.0), 6.0) * smoothstep(0.1, 0.5, nl);
		SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * sh * sw * 0.08;
	}
}
