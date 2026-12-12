shader_type spatial;
// The far peaks' soft weather (peak_life.gd): kind 0 a lenticular cap sat on a summit (a flattened sphere), 1 a plume of
// spindrift streaming off a crest downwind (a quad, u along the wind), 2 a billowing puff (a camera-facing quad: the
// avalanche's powder cloud), 3 a layer of valley mist (a flat disc that thins as the camera comes near). Unshaded: lit by
// `tint` (the sky's light, NightSky.snow_light) and, high up, the alpenglow.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

global uniform vec4 ck_fog;
global uniform vec4 ck_alpen;
uniform int kind = 0;
uniform float amount = 1.0;
uniform vec3 tint : source_color = vec3(1.0);
uniform float seed = 0.0;
uniform float near_fade = 0.0;   // mist: gone this close to the camera, full at 3x
uniform float glow_k = 0.0;
uniform float stretch = 1.0;     // puffs: wider than tall (a cap's bank)      // caps and plumes up high: how much alpenglow they catch
varying vec3 lp;
varying vec3 wp;

void vertex() {
	lp = VERTEX;
	if (kind == 2) {   // billboard, keeping the node's scale
		float sc = length(MODEL_MATRIX[0].xyz);
		vec3 c = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
		VERTEX = c + vec3(VERTEX.xy * sc * vec2(stretch, 1.0), 0.0);
		wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
		POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
	} else {   // POSITION is written above, so every path must write it
		wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		POSITION = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	}
}

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { return vnoise(p) * 0.55 + vnoise(p * 2.1 + 3.7) * 0.3 + vnoise(p * 4.3 + 7.1) * 0.15; }

void fragment() {
	float t = TIME;
	float a = 0.0;
	if (kind == 0) {   // cap: a soft lens wrapped round the summit, its edge torn by noise, faint stacked layers inside
		vec3 vn = normalize(VERTEX);
		float rim = clamp(abs(dot(NORMAL, vn)), 0.0, 1.0);
		float n = fbm(lp.xz * 0.03 + vec2(t * 0.004, seed));
		float layers = 0.75 + 0.25 * sin(lp.y * 1.6 + n * 4.0);
		a = smoothstep(0.25, 0.85, rim * (0.55 + 0.9 * n)) * layers * 0.75;
	} else if (kind == 1) {   // plume: streaks along the wind, widening and thinning downwind
		float u = UV.x, v = UV.y - 0.5;
		float w = 0.05 + 0.32 * u;
		float across = exp(-v * v / (w * w));
		float st = fbm(vec2(u * 3.0 - t * 0.22 + seed, v * 9.0 / (0.4 + u)));
		a = across * smoothstep(0.0, 0.15, u) * pow(1.0 - u, 1.8) * smoothstep(0.35, 0.85, st) * 0.7;
	} else if (kind == 2) {   // puff: a lumpy round cloud
		vec2 q = UV * 2.0 - 1.0;
		float r = length(q) + (fbm(q * 2.2 + seed + t * 0.05) - 0.5) * 0.5;
		a = smoothstep(1.0, 0.35, r);
	} else {   // mist: a round sheet, breaking up at the edge, drifting; never in the camera's face
		vec2 q = UV * 2.0 - 1.0;
		float n = fbm(wp.xz * 0.035 + vec2(t * 0.012, t * 0.007) + seed);
		a = smoothstep(1.0, 0.45, length(q) + (n - 0.5) * 0.6) * (0.35 + 0.65 * smoothstep(0.25, 0.7, n));
		float d = length(wp - CAMERA_POSITION_WORLD);
		a *= smoothstep(near_fade, near_fade * 3.0, d);
	}
	vec3 col = kind == 3 ? mix(tint * 0.85, ck_fog.rgb * 1.25, 0.45) : tint;
	col += vec3(1.0, 0.46, 0.5) * ck_alpen.w * glow_k * 0.55;
	ALBEDO = col;
	ALPHA = clamp(a * amount, 0.0, 1.0);
}
