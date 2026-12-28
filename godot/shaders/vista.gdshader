shader_type spatial;
// The drive's far scenery (road_vista.glb: the valley's lake, the layered ridges, the fog bands; and the far village). The
// night fog (sky.gd's fog quad, ck_fog) hides everything past about 60 m, so these draw after that quad (in the transparent
// pass, alpha 1) and haze themselves toward the same colour at haze_k of its density, capped so the peaks always read.
// band > 0 makes a soft fog band instead: the fog colour, fading in and out between band_lo and band_hi (world height).
render_mode cull_disabled, depth_draw_always, shadows_disabled;

global uniform vec4 ck_fog;
global uniform vec2 ck_fog_drive;
#include "mist.gdshaderinc"
#include "clay_detail.gdshaderinc"
#include "clay_snow.gdshaderinc"   // the snow on the clay you can walk up to (the village's cliffs, banks and bowl)
global uniform vec4 ck_alpen;   // sky.gd: xyz the sun's direction, w alpenglow (0 to 1, after the sun has set behind the yard)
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
// massif > 0: a range of 3D mountains, its snow baked in Blender (build_mountains.py: fields, couloirs between bare rock ribs,
// deeper on the lee faces); no night fog, a light haze low at the feet (foot_lo..foot_hi) and a fixed aerial-perspective
// tint toward the sky's horizon colour (far_tint, the far rings).
uniform float massif = 0.0;
uniform float foot_lo = -20.0;
uniform float foot_hi = 40.0;
uniform float far_tint = 0.0;
uniform float clay = 0.0;   // 1: a clay model (its baked colour and normal maps; the fishing village; with massif, the falls' mountain: one more peak of the ranges)
uniform sampler2D rock_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;   // massif: the clay rock all the mountains share (build_mountain_rock.py), alpha its snowy ledges
uniform sampler2D rock_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D tex : source_color, hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D ntex : hint_normal, filter_linear_mipmap_anisotropic;
uniform float rocky = 0.0;   // 1: a cliff: the close surface again, six times bigger, seen from farther
uniform bool ringed = false;   // its snow is in the ground map, so the ring draws it near you
uniform float lift = 1.0;   // under 1: opens up a clay model's darks (rock in its own shade read as black)
uniform float fade = 0.0;   // 1: gone where UV.x is 0 (the shore's snow at its rim); 2: a trodden path, soft at both edges
uniform float vcol = 0.0;   // 1: coloured by its vertices (the maples)
const float ROCK_G = 0.158;   // rock_tex's middle green, linear
uniform float massif_h = 150.0;   // the range's height: scales its rock bands and snow noise
varying vec3 wp;
varying vec3 wn_;   // its normal in the world
varying float v_snow;   // how much of this pixel is the one snow, for light()
varying vec4 mc0;   // massif: vertex colour R = concavity (0 gully, .5 flat, 1 crest), G = height / massif_h, B = snow field
                    // (snow above .5), A = deep snow (1) or wind-scoured (0)

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn_ = MODEL_NORMAL_MATRIX * NORMAL;
	mc0 = COLOR;
}

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

// The mountains' rock laid on from the two sides, `side` how much of the second, `k` tiles a metre
vec4 on_sides(sampler2D t, vec3 p, float k, float side) {
	return mix(texture(t, p.xy * vec2(1.0, -1.0) * k), texture(t, p.zy * vec2(1.0, -1.0) * k), side);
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
		vec3 fn = normalize(cross(dFdy(VERTEX), dFdx(VERTEX)));
		fn = dot(fn, VERTEX) > 0.0 ? -fn : fn;
		// light mostly from the facet, partly from the landform: flat-shaded, but one face of a mountain reads as one face
		vec3 wf = normalize((INV_VIEW_MATRIX * vec4(fn, 0.0)).xyz);
		float sc = 1.0 / massif_h;
		float day = smoothstep(0.1, 0.4, ck_alpen.y);   // the day look (Kevin, 2026-12-28: "super bright"): dimmer than the snow you stand on, a sunny and a blue side
		float nz = vnoise(wp.xz * sc * 1.6) * 0.65 + vnoise(wp.xz * sc * 6.0) * 0.35;
		float fine = vnoise(wp.xz * sc * 30.0 + wp.y * sc * 6.0);
		vec4 mc = mc0;
		if (clay > 0.0) {   // the falls' mountain: its snow and rock are in its own maps, its height in the world's
			mc = vec4(0.5, clamp(wp.y / massif_h, 0.0, 1.0), 0.0, 1.0);
		}
		float gully = clamp(0.5 - mc.r, 0.0, 0.5) * 2.0;   // 1 deep in a gully
		float crest = clamp(mc.r - 0.5, 0.0, 0.5) * 2.0;   // 1 on a sharp crest
		// the baked snow field: a smooth, crisp edge (Kevin: not jagged), only as soft as a pixel needs
		float field = mc.b + (fine - 0.5) * 0.03;
		float aa = max(fwidth(field), 0.012);   // clay: the snow's edge is round, not cut
		float snow = smoothstep(0.5 - aa, 0.5 + aa, field);
		// clay (Christian, 2026-12-22): the landform's own smooth light, the rock standing in the falls' mountain's blocks, snow on their ledges.
		// The tile is laid on from the two sides, blocks about a sixteenth of the range's height, never under 9 m
		float ts = 1.0 / max(massif_h * 0.42, 60.0);
		vec3 sn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
		float side = smoothstep(0.35, 0.65, abs(sn.x) / (abs(sn.x) + abs(sn.z) + 1e-4));
		vec4 rk = on_sides(rock_tex, wp, ts, side);
		// the same rock again, much bigger (pale and dark walls, so the tile never shows) and smaller (broken stone in the blocks, up close)
		float near = 1.0 - smoothstep(250.0, 900.0, length(VERTEX));
		rk.rgb *= mix(1.0, on_sides(rock_tex, wp + 31.0, ts * 0.23, side).g / ROCK_G, 0.55) * mix(1.0, on_sides(rock_tex, wp, ts * 4.3, side).g / ROCK_G, 0.5 * near);
		if (clay > 0.0) {
			vec3 own = texture(tex, UV).rgb;
			snow = smoothstep(0.34, 0.62, own.g);
			// its smooth snow flanks: bare ribs down the fall line, as on the ranges
			float rib = vnoise(vec2((wp.x + wp.z) * 0.08, wp.y * 0.018)) * 0.6 + vnoise(vec2((wp.x - wp.z) * 0.13, wp.y * 0.03 + 5.0)) * 0.4;
			float bare = smoothstep(0.53, 0.56, rib) * smoothstep(0.80, 0.66, sn.y) * snow;
			rk = vec4(mix(own, rk.rgb, bare), 0.0);
			snow *= 1.0 - bare;
			NORMAL_MAP = texture(ntex, UV).rgb;
		} else {
			vec2 na = texture(rock_n, wp.xy * vec2(1.0, -1.0) * ts).xy * 2.0 - 1.0;
			vec2 nb = texture(rock_n, wp.zy * vec2(1.0, -1.0) * ts).xy * 2.0 - 1.0;
			na += (texture(rock_n, wp.xy * vec2(1.0, -1.0) * ts * 4.3).xy * 2.0 - 1.0) * 0.6 * near;
			nb += (texture(rock_n, wp.zy * vec2(1.0, -1.0) * ts * 4.3).xy * 2.0 - 1.0) * 0.6 * near;
			vec3 bump = mix(vec3(na.x, na.y, 0.0), vec3(0.0, nb.y, nb.x), side);
			snow = max(snow, rk.a * smoothstep(0.30, 0.46, field) * 0.95);
			vec3 cn = normalize(mix(wf, sn, mix(0.55, mix(0.82, 0.6, day), snow)) + bump * 0.85 * (1.0 - snow));
			NORMAL = normalize((VIEW_MATRIX * vec4(cn, 0.0)).xyz);
		}
		float deep = clamp(mc.a, 0.0, 1.0);   // within the snow: wind-scoured (cooler, thinner) or deep fields
		// rock: darker in the gullies, faint strata along the height, a little bluer up high
		float strata = 0.94 + 0.08 * sin(wp.y * sc * 38.0 + nz * 7.0) * (1.0 - snow);
		vec3 rock = pow(rk.rgb, vec3(lift)) * (0.86 + 0.18 * vnoise(wp.xz * sc * 5.0)) * strata * (1.0 - gully * 0.32);
		rock = mix(rock * vec3(1.0, 0.99, 1.01), rock * vec3(0.95, 0.99, 1.07), clamp(mc.g, 0.0, 1.0));   // cool grey-blue, never tan
		// wind-packed snow: long faint drifts across the prevailing wind (from the west), and the crests' cornices a touch brighter
		vec2 wd = vec2(0.94, 0.34);
		float streak = vnoise(vec2(dot(wp.xz, wd) * sc * 3.0, dot(wp.xz, vec2(-wd.y, wd.x)) * sc * 26.0));
		vec3 sc_ = bough_snow(1.0) * (1.0 - gully * 0.1) * (0.95 + 0.07 * streak) * (1.0 + crest * clamp(mc.g * 1.5 - 0.3, 0.0, 1.0) * 0.07);
		vec3 thin = sc_ * vec3(0.90, 0.93, 0.98);   // scoured snow: a little cooler and dimmer, as on the ground
		// ambient occlusion by landform: the lower slopes and the gullies sit darker, so each formation stands off the next
		float ao = mix(0.8, 1.0, smoothstep(0.05, 0.55, mc.g)) * (1.0 - gully * 0.1);
		ALBEDO = mix(rock * ao, mix(thin, sc_, deep) * mix(ao, 1.0, 0.6), snow);
		float back = 1.0 - exp(-max(length(VERTEX) - 90.0, 0.0) / 700.0);   // 0 close by, 1 far off
		ALBEDO *= mix(vec3(1.0), mix(vec3(0.9, 0.93, 0.97), vec3(0.74, 0.81, 0.92), back), day * (1.0 - snow));
		AO = 1.0 - 0.4 * day;   // the valley's bounce does not reach up there: without this the shaded sides came out white
		v_snow = snow;   // the one snow (Christian, 2026-12-27): the ground's colour, light and glow
		ROUGHNESS = 1.0;
		SPECULAR = 0.0;
		EMISSION = snow_glow(sc_, vec3(1e4), wf.y) * snow;   // far from the windows' light
		// alpenglow: once the sun is down, the high snow keeps a rose light that sinks up the peaks as the earth's shadow rises
		if (ck_alpen.w > 0.0) {
			float sline = clamp(0.25 - ck_alpen.y * 5.0, 0.05, 0.98);
			vec2 sh = normalize(ck_alpen.xz + vec2(1e-4));
			float face = 0.45 + 0.55 * clamp(dot(normalize(wf.xz + vec2(1e-4)), sh) * 0.5 + 0.5, 0.0, 1.0);
			float lit = smoothstep(sline - 0.22, sline + 0.12, mc.g + (nz - 0.5) * 0.12);   // wide, soft edge: no hard glow line on the peaks
			float up = smoothstep(sline, 1.0, mc.g);   // warmer peach at the very top, softer rose lower down
			vec3 glow = mix(vec3(0.9, 0.5, 0.52), vec3(1.0, 0.68, 0.55), up);
			EMISSION += glow * mix(0.06, 1.0, snow) * lit * lit * face * ck_alpen.w * 0.16;
		}
		ALPHA = 1.0;
		// aerial perspective: the farther the range, the bluer and paler, and at golden hour the haze toward the sun glows warm
		float gold = clamp(1.0 - abs(ck_alpen.y - 0.05) / 0.35, 0.0, 1.0);
		float sd = max(dot(normalize(wp - CAMERA_POSITION_WORLD), normalize(ck_alpen.xyz + vec3(1e-5))), 0.0);
		float air = clamp(length(VERTEX) / 2600.0, 0.0, 1.0) * (0.25 + far_tint);
		vec3 cool = mix(fogc, vec3(0.62, 0.7, 0.92), 0.35 * gold);
		ALBEDO = mix(ALBEDO, cool * (0.55 + 0.3 * clamp(mc.g, 0.0, 1.0)), clamp(air * 0.7, 0.0, 0.5));
		EMISSION += vec3(1.0, 0.55, 0.28) * (pow(sd, 4.0) * 0.18 + pow(sd, 16.0) * 0.25) * gold * snow * (0.4 + 0.6 * clamp(wf.y + 0.3, 0.0, 1.0)) * 0.2;
		float feet = 1.0 - smoothstep(foot_lo, foot_hi, wp.y + (vnoise(wp.xz * 0.02) - 0.5) * (foot_hi - foot_lo) * 0.5);
		float valley = gully * (1.0 - smoothstep(foot_hi * 0.6, foot_hi * 1.6, wp.y)) * 0.35;   // haze pools in the low gullies
		float ht = clamp(mc.g * 1.4, 0.0, 1.0);   // the upper slopes never fog over fully, so far ranges keep their facets and snow
		// toned down (Kevin, 2026-12-11): the feet melt into the near fog at about a third of the old strength, a little dimmer, never a glowing wall
		FOG = vec4(fogc * 0.85, min(clamp(feet + valley, 0.0, 1.0) * (1.0 - ht * 0.6) * 0.3 + far_tint * 0.5, 0.2 + 0.2 * (1.0 - ht)));
		// by day a blue veil of air, thicker low down and far off, so each range stands behind the last
		FOG = mix(FOG, vec4(mix(ck_fog.rgb, vec3(0.3, 0.52, 0.86), 0.6) * 0.85, max(FOG.a, back * mix(0.45, 0.26, ht))), day);
		FOG = misted(FOG, wp, length(VERTEX), CAMERA_POSITION_WORLD.y);
	} else {
		ALBEDO = albedo.rgb;
		float k_snow = 0.0;
		if (clay > 0.0) {
			vec3 own = texture(tex, UV).rgb;
			k_snow = rocky > 0.0 ? cliff_snow(own) : clay_snow(own);
			if (ringed && k_snow > 0.5 && under_ring(wp, 0.06)) discard;   // the ring draws it: the two crossed in hard creases. Only right on it: farther up, what was left of the drift hung in the air over the gap
			vec3 col = ALBEDO * mix(pow(own, vec3(lift)), own, k_snow);
			vec3 n = normalize(wn_);
			vec3 was = n;
			clay_detail(wp, n, col, length(VERTEX), 1.0 - k_snow);
			// rock is metres across: broken stone between the blocks and the prints
			if (rocky > 0.0) {
				vec3 rn = n;
				vec3 rc = vec3(1.0);
				clay_detail(wp * 0.16, rn, rc, length(VERTEX) * 0.22, rocky * (1.0 - smoothstep(0.25, 0.5, col.g)));   // not on the snow
				n = normalize(n + (rn - n) * 1.6);
				col *= pow(rc, vec3(1.6));
			}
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
		FOG = misted(vec4(fogc, haze), wp, length(VERTEX), CAMERA_POSITION_WORLD.y);
	}
}

// Faceted, a little toon: a face turned to the sun (or moon) is lit almost fully, one turned away falls off fast, so every
// peak reads as a lit flank and a shaded one even when the light is high or behind the range.
void light() {
	float nl = dot(NORMAL, LIGHT);
	float day = massif > 0.0 ? smoothstep(0.1, 0.4, ck_alpen.y) : 0.0;
	float lo = massif > 0.0 ? 0.3 * (1.0 - 0.5 * day) : facet;   // shaded faces stay dark blue
	float ramp = massif > 0.0 ? smoothstep(mix(-0.12, 0.1, day), mix(0.42, 0.85, day), nl) : smoothstep(-0.05, 0.3, nl);   // massif: a gentler terminator
	float k = (facet > 0.0 || massif > 0.0) ? mix(lo, 1.0, ramp) : max(nl, 0.0);
	vec3 tint = massif > 0.0 ? mix(mix(vec3(0.62, 0.76, 1.16), vec3(0.5, 0.74, 1.2), day), vec3(1.0), ramp) : vec3(1.0);   // cool blue in the shade
	float dim = massif > 0.0 ? 1.0 - 0.35 * clamp(1.0 - abs(ck_alpen.y - 0.05) / 0.35, 0.0, 1.0) : 1.0;   // the low sun lit the ranges too hot
	DIFFUSE_LIGHT += mix(LIGHT_COLOR * ATTENUATION * k * tint * dim / PI, snow_light(nl, ATTENUATION, LIGHT_COLOR) * dim, v_snow);
}
