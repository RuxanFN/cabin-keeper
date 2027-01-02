// The winter asphalt of every road (road.gdshader) and what shows through its worn paint (road_paint.gdshader): both work
// out the same surface at the same point, so paint wears down to exactly the road under it. Maps: tools/bake_road_maps.py.
// Kevin (2026-12-10): the lanes stay clear, no ice, slush or puddles. Snow lies only along a mountain road's very edge; in
// town there is none by the kerbs (Christian), only grit.
#include "res://shaders/water.gdshaderinc"
#include "res://shaders/clay_snow.gdshaderinc"

uniform sampler2D grain_tex : repeat_enable, filter_linear_mipmap_anisotropic;   // rg slope, b a stone's tone, a height
uniform sampler2D edge_tex : repeat_disable, filter_linear;                       // metres inside the asphalt's edge / EDGE
uniform vec4 edge_rect;       // x, z, width, depth of the map in the zone's own space
uniform bool town = false;
global uniform float ck_cheap;   // 1 on the Low quality preset

const float EDGE = 4.0;
const float GRAIN = 0.4;   // one over the tile's 2.5 m

varying float v_snow;   // how much of this pixel is snow, for light()

float road_edge(vec2 at) {
	return texture(edge_tex, (at - edge_rect.xy) / edge_rect.zw).r * EDGE;
}

// Where the tyres run: two paths a lane, `lat` metres from the centreline.
float wheel_paths(float lat, float mid) {
	float a = abs(abs(lat) - mid);
	float d = (a - 0.72) / 0.26;
	return exp(-d * d);
}

// The metres from p to a crack: the zero line of a smooth noise, straightened by its slope so it keeps one width.
float crack_at(vec2 p, float f) {
	vec3 n = wq_noise(p * f);
	return abs(n.x) / (max(length(n.yz), 0.25) * f);
}

// w: the world point, at: the same in the zone (x, z), along: metres along and right of the centreline (if `lane`), px: metres a pixel covers.
void road_surface(vec2 w, vec2 at, vec2 along, bool lane, float px, out vec3 alb, out vec2 slope, out float rgh, out float height, out float d) {
	d = road_edge(at);
	vec4 g = texture(grain_tex, w * GRAIN);
	vec4 g2 = texture(grain_tex, vec2(w.x * 0.8 - w.y * 0.6, w.x * 0.6 + w.y * 0.8) * GRAIN * 0.31);   // turned and larger: the tile never shows
	height = g.a;
	float broad = wq_noise(w * 0.09).x, mid = wq_noise(w * 0.43 + 7.0).x;

	float track = 0.0;
	if (lane) {
		track = wheel_paths(along.y, 1.4);
	} else if (town) {
		bool street = at.x < 20.0 && abs(at.y) < 9.0;   // it is wider than its lanes: parking bays both sides (build_town.py PK)
		track = wheel_paths(street ? at.y : 3.15 - d, 1.6) * smoothstep(3.1, 2.6, street ? 0.0 : d);
	}
	track *= 0.75 + 0.5 * mid;

	float tone = 0.150 * (1.0 + broad * 0.34 + mid * 0.20 + (g2.b - 0.5) * 0.35);
	tone *= 1.0 + (g.b - 0.5) * mix(1.5, 0.8, track);
	tone *= 1.0 - 0.20 * track;
	rgh = mix(0.90, 0.74, track) - (g.a - 0.4) * 0.10;
	slope = (g.rg - 0.5) * mix(1.5, 0.8, track) + (g2.rg - 0.5) * 0.5;

	// a repair now and then: a rectangle of newer, darker asphalt with a tarred seam
	vec2 q = lane ? along : at;
	float room = lane ? 34.0 : 27.0;
	vec2 cell = vec2(floor(q.x / room), lane ? 0.0 : floor(q.y / room));
	float h = wq_hash(cell + 3.7);
	if (h < 0.5 && d > 0.05) {
		float h2 = wq_hash(cell + 19.1), h3 = wq_hash(cell + 41.3);
		vec2 half_size = lane ? vec2(1.0 + h2 * 2.4, 0.5 + h3 * 0.45) : vec2(0.6 + h2 * 0.9, 0.6 + h3 * 0.7);
		vec2 c = lane ? vec2((cell.x + 0.3 + h3 * 0.4) * room, (h2 < 0.5 ? -1.0 : 1.0) * 1.45) : (cell + 0.3 + vec2(h2, h3) * 0.4) * room;
		vec2 b = abs(q - c) - half_size + mid * 0.05;
		float s = length(max(b, vec2(0.0))) + min(max(b.x, b.y), 0.0);
		float aa = max(px, 0.008);
		float in_it = 1.0 - smoothstep(-aa, aa, s);
		tone = mix(tone, 0.098 * (1.0 + (g.b - 0.5) * 0.9 + mid * 0.12), in_it * 0.85);
		slope *= 1.0 - 0.35 * in_it;
		float seam = (1.0 - smoothstep(0.022, 0.022 + aa, abs(s))) * min(1.0, 0.044 / max(px, 0.044));
		tone = mix(tone, 0.050, seam * 0.8);
		rgh = mix(rgh, 0.55, seam * 0.8);
	}
	// long cracks, sealed with tar, in some stretches only
	float where = smoothstep(0.17, 0.27, wq_noise(w * 0.075 + 31.0).x);
	if (where > 0.0) {
		// it breaks along the stones, in short jagged runs: a smooth curve looks like a dropped hose
		vec2 p = w + wq_noise(w * 1.1 + 2.0).yz * 0.16 + wq_noise(w * 4.3).yz * 0.030 + (g.rg - 0.5) * 0.02;
		float s = crack_at(p, 0.16);
		float seal = (1.0 - smoothstep(0.009, 0.016 + px, s)) * min(1.0, 0.025 / max(px, 0.025)) * where;
		tone = mix(tone, 0.052, seal * 0.85);
		rgh = mix(rgh, 0.80, seal);
		slope *= 1.0 - seal * 0.7;
	}
	// hair cracks, close by
	float close = (1.0 - smoothstep(0.004, 0.012, px)) * (1.0 - ck_cheap);
	if (close > 0.0) {
		float s = crack_at(w + wq_noise(w * 2.7).yz * 0.05 + wq_noise(w * 11.0).yz * 0.012, 0.7);
		float hair = (1.0 - smoothstep(0.002, 0.005 + px, s)) * smoothstep(0.02, 0.2, wq_noise(w * 0.31 + 5.0).x) * close;
		tone *= 1.0 - 0.55 * hair;
	}
	alb = tone * mix(vec3(0.92, 1.0, 1.13), vec3(1.0, 1.0, 1.02), clamp(0.5 + mid + (g.b - 0.5) * 0.8, 0.0, 1.0));

	if (town) {   // grit swept in along the kerbs
		float grit = 1.0 - smoothstep(0.05, 0.55 + mid * 0.4, d);
		alb = mix(alb, vec3(0.120, 0.112, 0.102) * (0.75 + g.b * 0.5), grit * 0.75);
		rgh = mix(rgh, 0.95, grit);
	}
}

// What the plough left along a mountain road's edge: snow, thinnest over the stones. 0 none .. 1 white. damp: the strip it melts into.
float road_snow(vec2 w, float d, float height, out float damp) {
	float n = wq_noise(w * 0.55 + 11.0).x + wq_noise(w * 1.9).x * 0.45 + wq_noise(w * 6.5).x * 0.22;
	float reach = 0.10 + 0.62 * max(n, -0.12);
	damp = 1.0 - smoothstep(0.0, 0.45, d - reach);
	return smoothstep(-0.05, 0.07, reach - d + (0.45 - height) * 0.10);
}

// It is the one snow (snow_core.gdshaderinc), or it stood out white by day and grey by night against the banks beside it (Christian, 2027-01-01).
// n: the world normal, the road's own slope in it already; glow: for EMISSION. Gives how much is snow, for v_snow.
float lay_snow(vec3 at_w, float d, float height, vec3 eye, inout vec3 alb, inout vec3 n, inout float rgh, out vec3 glow) {
	vec2 w = at_w.xz;
	float damp;
	float k = road_snow(w, d, height, damp);
	glow = vec3(0.0);
	alb *= 1.0 - 0.28 * damp;
	rgh = mix(rgh, 0.70, damp * 0.6);
	if (k > 0.0) {
		vec3 c = vec3(1.0), sn = vec3(0.0, 1.0, 0.0);   // the stones' slope lies under it
		float r = 1.0;
		clay_to_snow(1.0, at_w, true, eye, c, sn, r, glow);
		alb = mix(alb, c, k);
		n = normalize(mix(n, sn, k));
		rgh = mix(rgh, r, k);
		glow *= k;
	}
	return k;
}

void light() {
	vec3 d, f;
	float dg;
	clay_light(NORMAL, VIEW, LIGHT, ALBEDO, ROUGHNESS, 0.0, 0.0256, d, dg, f);   // SPECULAR 0.4
	DIFFUSE_LIGHT += mix(d * ATTENUATION * LIGHT_COLOR, snow_light(dot(NORMAL, LIGHT), ATTENUATION, LIGHT_COLOR), v_snow);
	SPECULAR_LIGHT += dg * f * SPECULAR_AMOUNT * ATTENUATION * LIGHT_COLOR * (1.0 - v_snow);
}
