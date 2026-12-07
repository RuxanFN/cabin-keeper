shader_type spatial;
// The village lane (build_road.py Look_lanesnow): packed snow, no painted ruts or wheel bands; fresh powder toward the edges, drifted streaks across it, and a cold sparkle. UV.y is the lateral position (lat + 3.2) / 6.4.
// Tyre tracks (lane_tracks.gd): a depth map in 256-texel chunks; the vertices sink into it, the normal and shading come from it
// per pixel (compressed snow in the dent is smoother and a little bluer, shadowed by its walls; the pushed-up rim is fresh powder).

uniform vec3 powder : source_color = vec3(0.90, 0.93, 0.97);
uniform vec3 packed : source_color = vec3(0.76, 0.81, 0.89);
uniform vec3 polish : source_color = vec3(0.68, 0.75, 0.86);
uniform sampler2DArray tracks : filter_nearest;
uniform vec4 track_rect = vec4(0.0, 0.0, 0.05, 0.0);   // origin x, origin z, metres a texel
uniform ivec2 track_n = ivec2(0, 0);                    // chunks across x, z (0: no map yet)
uniform float lane_len = 1e6;                           // metres: over the last ten the lane turns into the village's plain snow

varying vec3 wp;
varying float lat;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float tfetch(ivec2 t) {
	ivec2 c = t / 256;
	if (t.x < 0 || t.y < 0 || c.x >= track_n.x || c.y >= track_n.y) return 0.0;
	return texelFetch(tracks, ivec3(t - c * 256, c.y * track_n.x + c.x), 0).r;
}
float track(vec2 w) {   // bilinear by hand, so the chunk seams never show
	vec2 u = (w - track_rect.xy) / track_rect.z - 0.5;
	ivec2 i = ivec2(floor(u));
	vec2 f = fract(u);
	return mix(mix(tfetch(i), tfetch(i + ivec2(1, 0)), f.x), mix(tfetch(i + ivec2(0, 1)), tfetch(i + ivec2(1, 1)), f.x), f.y);
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	lat = UV.y * 6.4 - 3.2;
	float d = track(wp.xz);
	VERTEX += (inverse(MODEL_MATRIX) * vec4(0.0, d, 0.0, 0.0)).xyz;
	wp.y += d;
}

void fragment() {
	float n = vnoise(wp.xz * 0.3) * 0.5 + vnoise(wp.xz * 1.6) * 0.3 + vnoise(wp.xz * 7.0) * 0.2;
	float a = abs(lat);
	float fade = smoothstep(lane_len - 10.0, lane_len - 1.0, UV.x * 4.0);
	float band = 0.0;   // (Kevin: no painted wheel bands; only the tyres' real tracks, lane_tracks.gd)
	float edge = smoothstep(1.6, 2.55, a);                                                                      // loose powder at the sides
	float drift = smoothstep(0.62, 0.8, vnoise(vec2(UV.x * 1.3 + lat * 0.35, lat * 0.6)));                      // thin drifts blown across
	float e = track_rect.z;
	float d = track(wp.xz);
	float dent = clamp(-d / 0.07, 0.0, 1.0);
	float rim = clamp(d / 0.022, 0.0, 1.0);
	vec3 c = mix(packed, powder, 0.25 + 0.45 * n);
	c = mix(c, polish, band * 0.55);
	c = mix(c, powder, max(edge * 0.85, drift * 0.6 * (1.0 - band * 0.5)));
	c = mix(c, powder, fade * 0.8);
	c = mix(c, polish * 0.94, dent * 0.55);   // pressed snow
	c = mix(c, powder * 1.03, rim * 0.7);     // the crumbled rim
	float sparkle = step(0.992, hash(floor(wp.xz * 55.0))) * step(0.4, n) * (1.0 - dent);
	ALBEDO = c;
	ROUGHNESS = mix(mix(0.9, 0.5, band * (1.0 - edge)), 0.42, dent);
	SPECULAR = 0.35 + sparkle * 0.6;
	EMISSION = vec3(sparkle * 0.12);
	AO = 1.0 - dent * 0.35;
	AO_LIGHT_AFFECT = 0.4;
	// relief: the tracks' slopes from the map, plus fine grain (smoothed out where a tyre packed it)
	float gx = (track(wp.xz + vec2(e, 0.0)) - track(wp.xz - vec2(e, 0.0))) / (2.0 * e);
	float gz = (track(wp.xz + vec2(0.0, e)) - track(wp.xz - vec2(0.0, e))) / (2.0 * e);
	float h = 0.08;
	float hx = vnoise((wp.xz + vec2(h, 0)) * 7.0) - vnoise(wp.xz * 7.0);
	float hz = vnoise((wp.xz + vec2(0, h)) * 7.0) - vnoise(wp.xz * 7.0);
	float grain = 0.35 * (1.0 - band * 0.7) * (1.0 - dent * 0.8) * (1.0 - smoothstep(3.0, 10.0, length(VERTEX)));   // close up only: farther it read as cobbles
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	wn = normalize(wn + vec3(-gx - hx * grain, 0.0, -gz - hz * grain));
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
}
