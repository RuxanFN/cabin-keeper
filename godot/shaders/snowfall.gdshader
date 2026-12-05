shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, skip_vertex_transform;
// 1.0's falling snow (Particles section, SNOW_L): three layers in one mesh of quads, animated entirely here.
// Vertex VERTEX = the flake's fixed 0..1 spot in its layer's box, UV = the quad corner (-1..1),
// CUSTOM0 = (scale, seed, layer, speed). The CPU only integrates the wind (wind_acc) and the fall (fall_acc).
// Seeds under a layer's density draw, so weather thins or thickens the fall without moving anything.

uniform sampler2D flakes : source_color, filter_linear, repeat_disable;
uniform vec3 dens = vec3(0.4);        // near, mid, far
uniform vec4 warm = vec4(0.0, 1.9, 3.7, 1.0); // porch lamp xyz (inn space), strength w
uniform float size = 0.07;
uniform float t = 0.0;
uniform float fall_acc = 0.0;
uniform vec3 wind_acc = vec3(0.0);
uniform float wind_speed = 1.0;
uniform mat4 inn_xf;                  // world -> inn space (the cabin box is in the inn's own coordinates)
uniform vec3 mid_lo = vec3(-20.0, 0.0, -16.0);
uniform vec3 mid_hi = vec3(20.0, 14.0, 20.0);
uniform vec3 far_lo = vec3(-48.0, 0.0, -42.0);
uniform vec3 far_hi = vec3(48.0, 22.0, 48.0);
uniform vec2 near_box = vec2(4.2, 2.6);

varying float v_near;
varying float v_a;
varying float v_rot;
varying float v_b;
varying float v_warm;
varying float v_px;
varying float v_tum;
varying float v_far;
varying vec2 v_cell;
varying vec2 v_uv;

void vertex() {
	float scale = CUSTOM0.x;
	float seed = CUSTOM0.y;
	float layer = CUSTOM0.z;
	float spd = CUSTOM0.w;
	float ph = fract(seed * 91.7) * 6.283;
	float fq = 0.45 + fract(seed * 53.1) * 1.1;
	float sw = layer < 0.5 ? 0.3 + fract(seed * 17.3) * 0.35 : (layer < 1.5 ? 0.12 + fract(seed * 17.3) * 0.4 : 0.1 + fract(seed * 17.3) * 0.25);
	float wr = layer > 1.5 ? 0.8 : 1.0;
	vec3 world;
	vec3 inn;
	vec3 cam = (INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 lo = layer < 1.5 ? mid_lo : far_lo;
	vec3 hi = layer < 1.5 ? mid_hi : far_hi;
	vec3 sz = layer < 0.5 ? vec3(near_box.x * 2.0, near_box.y * 2.0, near_box.x * 2.0) : hi - lo;
	vec3 mv = wind_acc * wr + vec3(sin(t * fq + ph) * sw, -spd * fall_acc, cos(t * fq * 0.73 + ph * 1.7) * sw * 0.8);
	vec3 p = mod(VERTEX * sz + mv, sz);
	float ed = min(1.2, wind_speed) * 0.3;
	p.x += sin(p.y * 0.45 + t * 0.7 + p.z * 0.3) * ed;
	if (layer < 0.5) {
		world = cam + p - vec3(near_box.x, near_box.y, near_box.x);
		inn = (inn_xf * vec4(world, 1.0)).xyz;
	} else {
		inn = lo + p;
		world = (inverse(inn_xf) * vec4(inn, 1.0)).xyz;
	}
	bool in_cabin = inn.x > -4.5 && inn.x < 4.5 && inn.z > -3.7 && inn.z < 3.5 && inn.y < 4.6;
	bool in_mid = inn.x > mid_lo.x + 2.0 && inn.x < mid_hi.x - 2.0 && inn.z > mid_lo.z + 2.0 && inn.z < mid_hi.z - 2.0;
	float dn = layer < 0.5 ? dens.x : (layer < 1.5 ? dens.y : dens.z);
	v_a = clamp((dn - seed) * 30.0, 0.0, 1.0) * (layer < 0.5 ? 0.3 : (layer > 1.5 ? 0.75 : 1.0));
	if (layer < 1.5 && in_cabin) v_a = 0.0;
	if (layer > 1.5 && in_mid) v_a = 0.0;
	if (layer < 0.5 && inn.y < 0.0) v_a = 0.0;
	float pk = fract(seed * 13.37);
	v_cell = layer < 0.5 ? vec2(1.0) : (pk < 0.5 ? vec2(0.0) : (pk < 0.78 ? vec2(1.0, 0.0) : vec2(0.0, 1.0)));
	v_rot = seed * 40.0 + t * (fract(seed * 7.1) - 0.5) * 1.6;
	v_b = 0.9 + 0.14 * fract(seed * 31.7);
	v_tum = 0.55 + 0.45 * abs(sin(t * (0.7 + fract(seed * 5.3) * 1.6) + seed * 21.0));
	v_warm = warm.w * (1.0 - smoothstep(0.5, 5.0, distance(inn, warm.xyz)));
	vec4 vp = VIEW_MATRIX * vec4(world, 1.0);
	float depth = max(0.05, -vp.z);
	v_near = smoothstep(0.35, 1.1, depth);
	float ps = size * scale * VIEWPORT_SIZE.y * 0.5 / depth;   // three.js points: size * (height / 2) / depth
	v_px = ps;
	v_far = smoothstep(8.0, 30.0, depth);
	vec4 clip = PROJECTION_MATRIX * vp;
	clip.xy += UV * ps / VIEWPORT_SIZE * clip.w * step(0.001, v_a);
	POSITION = clip;
	v_uv = UV;
}

void fragment() {
	vec2 pc = v_uv * 0.5;
	float cr = cos(v_rot);
	float sr = sin(v_rot);
	pc = vec2(cr * pc.x - sr * pc.y, sr * pc.x + cr * pc.y);
	vec4 fl = texture(flakes, (v_cell + clamp(vec2(pc.x, pc.y) + 0.5, 0.03, 0.97)) * 0.5);
	float a = 0.92 * mix(1.0, fl.a, smoothstep(3.0, 9.0, v_px));
	vec2 po = vec2(pc.x / mix(1.0, v_tum, smoothstep(2.5, 6.0, v_px)), pc.y);
	a *= smoothstep(0.5, 0.36, length(po)) * v_a;
	a *= 1.0 - v_far * 0.35;
	vec3 c = vec3(0.918, 0.949, 1.0) * v_b;
	c = mix(c, vec3(1.0, 0.8, 0.56), v_warm * 0.6);
	c *= mix(vec3(1.0), vec3(0.82, 0.88, 1.0), v_far);
	ALBEDO = c;
	ALPHA = a * v_near;
}
