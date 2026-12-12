shader_type spatial;
// The drive's far scenery (road_vista.glb: the valley's lake, the layered ridges, the fog bands; and the far village). The
// night fog (sky.gd's fog quad, ck_fog) hides everything past about 60 m, so these draw after that quad (in the transparent
// pass, alpha 1) and haze themselves toward the same colour at haze_k of its density, capped so the peaks always read.
// band > 0 makes a soft fog band instead: the fog colour, fading in and out between band_lo and band_hi (world height).
render_mode cull_disabled, depth_draw_always, shadows_disabled;

global uniform vec4 ck_fog;
global uniform vec2 ck_fog_drive;
global uniform vec4 ck_key;     // sky.gd: the moon's or sun's direction and brightness, for the mist (mist.gdshaderinc)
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
// massif > 0: a range of 3D mountains. Snow on the faces that look up, bare rock on the steep ones, under a jagged snow line
// (snow_line, world height, with noise); no night fog, a light haze low at the feet (foot_lo..foot_hi) and a fixed
// aerial-perspective tint toward the sky's horizon colour (far_tint, the far rings).
uniform float massif = 0.0;
uniform vec3 snow_col : source_color = vec3(0.95, 0.97, 1.0);
uniform float snow_line = 60.0;
uniform float snow_jag = 40.0;
uniform float foot_lo = -20.0;
uniform float foot_hi = 40.0;
uniform float far_tint = 0.0;
uniform float massif_h = 150.0;
uniform float snow_bias = 0.0;   // more snow on a range: lowers how flat a face must be to hold it   // the range's height: scales its rock bands and snow noise
varying vec3 wp;
varying vec3 wns;   // massif: the smooth (unfaceted) world normal, so snow follows the landform, not each triangle
varying vec2 mc;    // massif: vertex colour R = concavity (0 gully, .5 flat, 1 crest), G = height / massif_h

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wns = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	mc = COLOR.rg;
}

#include "res://shaders/mist.gdshaderinc"

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	// dusk's rose haze, pulled a third toward grey-blue so the banks and far ridges stay soft, not candy pink
	vec3 fogc = mix(ck_fog.rgb, vec3(dot(ck_fog.rgb, vec3(0.3, 0.59, 0.11))) * vec3(0.92, 0.96, 1.1), 0.35);
	float k = ck_fog.a * ck_fog_drive.x * haze_k * length(VERTEX);
	float haze = min(1.0 - exp(-k * k), haze_max);
	// a foggy night or a storm: the far scenery fades into the same moonlit mist as the fog quad in front of it, instead of
	// standing crisp behind a fogged yard (fair weather keeps the light haze above)
	float fogk = mist_k(ck_fog.a) * ck_fog_drive.y;
	fogc = mix(fogc, mist_color(ck_fog.rgb, ck_fog.a, ck_alpen, ck_key, normalize(wp - CAMERA_POSITION_WORLD)), mist_k(ck_fog.a));
	haze = mix(haze, max(haze, min(1.0 - exp(-k * k * 4.0), 0.8)), fogk);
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
		NORMAL = normalize(mix(fn, NORMAL, 0.3));
		vec3 wf = normalize((INV_VIEW_MATRIX * vec4(fn, 0.0)).xyz);
		vec3 sn = normalize(wns);
		float sc = 1.0 / massif_h;
		float nz = vnoise(wp.xz * sc * 1.6) * 0.65 + vnoise(wp.xz * sc * 6.0) * 0.35;
		float fine = vnoise(wp.xz * sc * 14.0 + wp.y * sc * 3.0);
		float gully = clamp(0.5 - mc.r, 0.0, 0.5) * 2.0;   // 1 deep in a gully
		float crest = clamp(mc.r - 0.5, 0.0, 0.5) * 2.0;   // 1 on a sharp crest
		float line = snow_line + (nz - 0.5) * snow_jag * 2.0;
		float high = smoothstep(line - snow_jag * 0.4, line + snow_jag * 0.4, wp.y);
		// mostly the landform's slope, partly the facet's; gullies hold snow; wind strips the low crests but builds cornices on
		// the high ones; noise breaks the edges
		// fall-line streaks: rock ribs and snow couloirs run down the faces, narrow across and long downhill (two diagonals, so
		// every face has one running across it), instead of round blotches
		float fl = 0.5 * vnoise(vec2((wp.x + wp.z) * sc * 9.0, wp.y * sc * 2.2))
			+ 0.5 * vnoise(vec2((wp.x - wp.z) * sc * 9.0, wp.y * sc * 2.2 + 3.1));
		float slope = mix(sn.y, wf.y, 0.2) + gully * 0.22 - crest * mix(0.12, -0.06, high) + (fl - 0.5) * 0.18 + (fine - 0.5) * 0.04;
		float need = mix(0.93, 0.72, high) + (nz - 0.5) * 0.08 - snow_bias;
		// a crisp snow edge, only as soft as a pixel needs (no airbrushed smear between snow and rock)
		float aa = max(fwidth(slope), 0.004);
		float snow = smoothstep(need - 0.02 - aa, need - 0.02 + aa, slope);
		float deep = smoothstep(need + 0.0, need + 0.08, slope);   // within the snow: wind-scoured on the steep edge, deep fields higher
		// rock: darker in the gullies, faint strata along the height, a little warmer low down and cooler up high
		float strata = 0.94 + 0.08 * sin(wp.y * sc * 38.0 + nz * 7.0) * (1.0 - snow);
		vec3 rock = albedo.rgb * (0.82 + 0.22 * vnoise(wp.xz * sc * 5.0)) * strata * (1.0 - gully * 0.32);
		rock = mix(rock * vec3(1.06, 0.98, 0.96), rock * vec3(0.95, 0.99, 1.06), clamp(mc.g, 0.0, 1.0));
		// wind-packed snow: long faint drifts across the prevailing wind (from the west), and the crests' cornices a touch brighter
		vec2 wd = vec2(0.94, 0.34);
		float streak = vnoise(vec2(dot(wp.xz, wd) * sc * 3.0, dot(wp.xz, vec2(-wd.y, wd.x)) * sc * 26.0));
		vec3 sc_ = snow_col * (1.0 - gully * 0.14) * (0.95 + 0.07 * streak) * (1.0 + crest * high * 0.07);
		vec3 thin = sc_ * vec3(0.8, 0.85, 0.95);   // scoured snow: cooler and dimmer, but still clean snow, never mud
		// ambient occlusion by landform: the lower slopes and the gullies sit darker, so each formation stands off the next
		float ao = mix(0.8, 1.0, smoothstep(0.05, 0.55, mc.g)) * (1.0 - gully * 0.1);
		ALBEDO = mix(rock, mix(thin, sc_, deep), snow) * ao;
		ROUGHNESS = 1.0;
		SPECULAR = 0.0;
		// moonlit snow glows softly, the faces that look up the most; nothing by day next to the sun
		EMISSION = sc_ * snow * deep * (0.006 + 0.014 * clamp(wf.y, 0.0, 1.0)) * ao;   // toned down: it read as a glow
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
		float fa = min(clamp(feet + valley, 0.0, 1.0) * (1.0 - ht * 0.6) * 0.3 + far_tint * 0.5, 0.2 + 0.2 * (1.0 - ht));
		FOG = vec4(fogc * mix(0.85, 1.0, fogk), mix(fa, 0.8, fogk));
	} else {
		ALBEDO = albedo.rgb;
		if (facet > 0.0) {   // facets keep their shape in shade too: tops and one side a little paler
			vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
			ALBEDO *= 0.74 + 0.28 * wn.y + 0.12 * wn.x;
		}
		EMISSION = emission * emission_energy + albedo.rgb * sky_glow * dot(fogc, vec3(0.3, 0.59, 0.11));
		ALPHA = 1.0;
		FOG = vec4(fogc, haze);
	}
}

// Faceted, a little toon: a face turned to the sun (or moon) is lit almost fully, one turned away falls off fast, so every
// peak reads as a lit flank and a shaded one even when the light is high or behind the range.
void light() {
	float nl = dot(NORMAL, LIGHT);
	float sw = clamp((ALBEDO.b - 0.45) / 0.35, 0.0, 1.0);   // massif: 0 rock, 1 snow
	float lo = massif > 0.0 ? mix(0.3, 0.38, sw) : facet;   // shaded faces stay dark blue: snow a little paler than rock
	float ramp = massif > 0.0 ? smoothstep(-0.12, 0.42, nl) : smoothstep(-0.05, 0.3, nl);   // massif: a gentler terminator
	float k = (facet > 0.0 || massif > 0.0) ? mix(lo, 1.0, ramp) : max(nl, 0.0);
	vec3 tint = massif > 0.0 ? mix(vec3(0.62, 0.76, 1.16), vec3(1.0), ramp) : vec3(1.0);   // cool blue in the shade
	float dim = massif > 0.0 ? 1.0 - 0.35 * clamp(1.0 - abs(ck_alpen.y - 0.05) / 0.35, 0.0, 1.0) : 1.0;   // the low sun lit the ranges too hot
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * k * tint * dim / PI;
	if (massif > 0.0) {   // a soft sheen on the snow faces turned to the moon (or sun): crisp highlights on the lit flanks
		float sh = pow(clamp(dot(reflect(-LIGHT, NORMAL), VIEW), 0.0, 1.0), 6.0) * smoothstep(0.1, 0.5, nl);
		SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * sh * sw * 0.08;
	}
}
