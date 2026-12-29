shader_type spatial;
// Spindrift off a far summit (peak_plumes.gd): a ribbon that starts at the crest and streams downwind (wind), turned about
// its own length to face the camera, drawn as torn, scrolling streaks of blown snow. Lit like the ranges' snow, glowing when
// the sun or moon is behind it (forward scatter), rose at alpenglow; hazed like its ring (haze).
render_mode cull_disabled, depth_draw_never, shadows_disabled;
#include "res://shaders/mist.gdshaderinc"

global uniform vec4 ck_fog;
global uniform vec4 ck_alpen;
uniform vec2 wind = vec2(1.0, 0.0);   // the wind's direction (xz, normalized)
uniform float amount = 0.6;           // how hard it blows: thicker, longer plumes
uniform float haze = 0.0;            // its range's haze toward the sky (far_tint)
varying vec2 pv;   // x along the plume 0..1, y across -.5...5 (of the widest)
varying float seed;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float size = length(MODEL_MATRIX[0].xyz);   // the node's scale: the plume's length (m), from its range's height
	seed = fract(sin(dot(o.xz, vec2(12.9898, 78.233))) * 43758.5453) * 50.0;
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	vec3 w = normalize(vec3(wind.x, 0.0, wind.y));
	float len = size * (0.75 + 0.45 * amount);
	float u = UV.x;
	float along = (u - 0.04) * len;
	// it lifts off the crest, then sinks a little in the lee
	vec3 p = o + w * along + vec3(0.0, 1.0, 0.0) * len * (0.05 * u - 0.12 * u * u);
	vec3 side = normalize(cross(w, normalize(cam - p)));
	pv = vec2(u, UV.y - 0.5);
	p += side * pv.y * len * 0.22;
	VERTEX = (p - o) / size;   // back into the node's space: it is moved and scaled (peak_plumes.gd), never turned
	NORMAL = normalize(cam - p);
}

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { return vnoise(p) * 0.55 + vnoise(p * 2.1 + 3.7) * 0.3 + vnoise(p * 4.3 + 7.1) * 0.15; }

void fragment() {
	float u = pv.x;
	float wdt = mix(0.15, 1.0, pow(u, 0.6));   // narrow where it leaves the crest, fanning out downwind
	float q = abs(pv.y) * 2.0 / wdt;
	float t = TIME * (0.04 + 0.05 * amount);
	float s = fbm(vec2(u * 1.6 - t, pv.y * 10.0 / wdt + seed));          // long streaks along the wind
	float m = fbm(vec2(u * 6.0 - t * 1.6, pv.y * 6.0 / wdt + seed * 2.0));   // puffs, and the torn edges
	float body = (1.0 - smoothstep(0.2, 1.0, q + (m - 0.5) * 0.6)) * smoothstep(0.0, 0.05, u) * pow(max(1.0 - u - (m - 0.5) * 0.2, 0.0), 1.6);
	float d = body * (0.4 + 0.6 * smoothstep(0.35, 0.75, s * 0.6 + m * 0.4)) * (0.5 + 0.5 * amount);
	ALBEDO = vec3(0.95, 0.97, 1.0);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	EMISSION = ALBEDO * 0.04 + vec3(1.0, 0.42, 0.5) * ck_alpen.w * 0.45;
	ALPHA = clamp(d * 1.2, 0.0, 0.9);
	FOG = misted(vec4(ck_fog.rgb, haze), (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, length(VERTEX), CAMERA_POSITION_WORLD);
}

// thin blown snow: soft all round, and bright when the light is behind it
void light() {
	float wrap = 0.55 + 0.25 * max(dot(NORMAL, LIGHT), 0.0);
	float scatter = pow(max(dot(LIGHT, -VIEW), 0.0), 6.0) * 1.6;
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * (wrap + scatter) / PI;
}
