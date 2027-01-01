shader_type spatial;
// The frozen waterfall behind which the cellar's tunnel comes out (cellar_tunnel.gd), and Ada's ice lanterns. Opaque, but it looks deep: under the baked skin lie
// two layers that slide against it as you move, long milky veils and cracks with air in them. It turns bluer where you look into it, lets the sun through,
// wears the baked frost dull and the bare ice wet, and glitters. By night the cave's own light stands in it (`glow`).
render_mode cull_disabled;
#include "res://shaders/water.gdshaderinc"
uniform sampler2D albedo_tex : source_color, hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform vec3 deep : source_color = vec3(0.20, 0.55, 0.72);
uniform vec3 milk : source_color = vec3(0.88, 0.96, 1.0);
uniform vec3 glow_col : source_color = vec3(0.35, 0.72, 1.0);
uniform float glow = 0.0;
uniform vec2 glow_up = vec2(1.9, 5.2);   // from and to what height it stands, in the model's metres
varying vec3 mp;   // the model's own space
varying vec3 mn;
varying vec3 mv;   // from the eye, the same space

void vertex() {
	mp = VERTEX;
	mn = NORMAL;
	mv = VERTEX - (inverse(MODELVIEW_MATRIX) * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
}

float cell(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

// What lies `in_` metres under the skin: x the veils, y the cracks. Stretched along the fall, as the water ran.
vec2 under(vec3 v, float in_, float seed) {
	vec3 q = mp + v * in_;
	vec2 a = vec2(q.x + q.z * 0.7 + seed, q.y);
	float veil = wq_noise(a * vec2(3.1, 0.7)).x + 0.5 * wq_noise(a * vec2(8.0, 1.5) + 5.0).x;
	float seam = abs(wq_noise(a * vec2(1.7, 1.1) + 11.0).x);
	return vec2(smoothstep(-0.15, 0.75, veil), (1.0 - smoothstep(0.0, 0.035, seam)) * smoothstep(0.0, 0.5, wq_noise(a * 0.9 + 3.0).x));
}

void fragment() {
	vec3 skin = texture(albedo_tex, UV).rgb;
	float d = length(VERTEX);
	float near = 1.0 - smoothstep(9.0, 26.0, d);
	vec3 v = normalize(mv);
	vec3 n = normalize(mn);
	vec3 in_v = refract(v, FRONT_FACING ? n : -n, 0.76);
	float frost = smoothstep(0.60, 0.86, dot(skin, vec3(0.34, 0.45, 0.21)));   // baked white: rime and snow, which nothing shows through
	float clear = 1.0 - frost;
	skin *= mix(vec3(1.0), vec3(0.83, 0.91, 1.0), frost);   // as white as the yard's snow, not cream in the sun
	vec2 a = under(in_v, 0.07, 0.0);
	vec2 b = under(in_v, 0.24, 17.0);
	float face = clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	vec3 body = mix(deep, skin, 0.66);
	body = mix(body, milk, 0.40 * b.x);
	body = mix(body, skin * 1.06, 0.45 * a.x);
	// fine white threads down it, and the crazed bloom every old icicle has
	float thread = wq_noise(vec2((mp.x + mp.z) * 24.0, mp.y * 2.2)).x + 0.6 * wq_noise(vec2((mp.x - mp.z) * 47.0, mp.y * 5.0) + 7.0).x;
	float bloom = wq_noise(vec2(mp.x + mp.z * 0.8, mp.y) * 9.0).x + 0.6 * wq_noise(vec2(mp.x - mp.z, mp.y * 1.3) * 27.0).x;
	body = mix(body, milk, (0.26 * smoothstep(0.15, 0.9, thread) + 0.30 * smoothstep(0.35, 1.0, bloom)) * near);
	body *= 1.0 - 0.10 * smoothstep(0.1, 0.9, -thread) * near;
	body += milk * (0.07 * a.y + 0.05 * b.y) * near;
	body = mix(body * mix(0.90, 1.0, face), milk, 0.35 * pow(1.0 - face, 3.0));
	ALBEDO = mix(body, skin, frost);
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = 1.15;
	// the ripples every icicle has round it, and a fine unevenness
	vec3 r = wq_noise(vec2(mp.x * 7.0 + mp.z * 7.0, mp.y * 13.0));
	vec3 f = wq_noise(vec2(mp.x + mp.z, mp.y) * 31.0);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(0.0, (r.z * 0.020 + f.z * 0.018) * clear, f.y * 0.018, 0.0)).xyz * near);
	ROUGHNESS = mix(0.10 + 0.14 * a.x + 0.25 * smoothstep(0.35, 1.0, bloom), 0.82, frost);
	SPECULAR = mix(0.62, 0.25, frost);
	BACKLIGHT = mix(vec3(0.38, 0.62, 0.74), vec3(0.20), frost);
	// glitter in the rime: a grain now and then turned just so
	vec3 g = floor(mp * 190.0);
	float turn = cell(g);
	float spark = smoothstep(0.9965, 1.0, fract(turn * 7.0 + dot(v, vec3(3.1, 4.7, 3.7)) * 1.6)) * step(0.55, turn) * (1.0 - smoothstep(4.0, 15.0, d)) * (0.3 + 0.7 * frost);
	ROUGHNESS = mix(ROUGHNESS, 0.15, spark);
	ALBEDO += spark * 0.9;
	float up = smoothstep(glow_up.x - 0.4, glow_up.x + 0.6, mp.y) * (1.0 - smoothstep(glow_up.x + 1.4, glow_up.y, mp.y));
	EMISSION = glow_col * glow * up * (0.35 + 0.65 * face) * (0.45 + 0.55 * b.x) * mix(1.0, 0.45, frost);
}
