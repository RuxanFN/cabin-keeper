#[compute]
#version 450
// The lake's water as waves that really travel (scripts/lake_sim.gd): a square of height cells that follows the keeper, one step a
// physics tick. The waves are deep-water ones (Tessendorf's iWave): long ones run faster than short ones, so a hull pushing through
// leaves a true feathered V, a splash spreads into a train of rings, and both come back off the ice and the pier's piles.
// Texel: r the height now, g a tick ago (the material draws between the two), b foam, a how far inside a hull (no water is drawn there).

layout(local_size_x = 8, local_size_y = 8) in;
layout(set = 0, binding = 0) uniform sampler2D src;
layout(set = 0, binding = 1, rgba32f) uniform writeonly image2D dst;
layout(set = 0, binding = 2) uniform sampler2D shore_tex;   // metres from the shore, lake.gd's grid
struct Hull {
	vec4 now;    // x, z, and the bow's direction
	vec4 was;
	vec4 size;   // half length, half beam, draught now, draught a tick ago
};
layout(set = 0, binding = 3, std430) readonly buffer P {
	vec4 win;      // the window's corner x, z; metres a cell; seconds a tick
	vec4 shift;    // cells the window moved since src; the clock; the shelf ice's reach
	vec4 grid;     // the shore grid's corner x, z; its cell; its points a side
	Hull hulls[8];
	vec4 wash[4];  // x, z, radius, strength: churn behind a propeller
	vec4 drops[16];// x, z, radius, metres pushed down
	vec4 posts[12];// x, z, 1: piles
	vec4 probes[64];
};
layout(set = 0, binding = 4, std430) writeonly buffer O { float heights[64]; };

const int R = 6;
// The vertical-derivative operator |k|, fitted by least squares over every wave a cell grid can hold; sums to zero.
const float W[49] = float[49](
	2.218064, -0.323652, -0.002485, -0.010409, -0.001008, -0.003127, -0.002525,
	-0.323652, -0.128837, 0.000675, -0.008364, -0.002113, -0.001932, -0.002828,
	-0.002485, 0.000675, -0.003720, -0.005863, -0.002129, -0.001109, -0.005066,
	-0.010409, -0.008364, -0.005863, -0.003117, -0.001295, -0.002520, 0.000000,
	-0.001008, -0.002113, -0.002129, -0.001295, -0.000824, -0.004862, 0.000000,
	-0.003127, -0.001932, -0.001109, -0.002520, -0.004862, 0.000000, 0.000000,
	-0.002525, -0.002828, -0.005066, 0.000000, 0.000000, 0.000000, 0.000000);
const float G = 8.0;         // a touch under 9.8: unhurried
const float DAMP = 0.16;
const float VISC = 0.035;    // the finest ripples die first

float hash(vec2 p) {
	vec3 q = fract(p.xyx * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float shape(vec2 w, vec4 at, vec4 size) {   // 1 inside the hull's plan, 0 at its side; it narrows to the stem
	vec2 d = w - at.xy;
	float z = dot(d, at.zw) / size.x;
	float x = dot(d, vec2(at.w, -at.z)) / (size.y * (1.0 - 0.8 * smoothstep(0.25, 1.0, z)));
	return smoothstep(1.0, 0.72, abs(z)) * smoothstep(1.0, 0.6, abs(x));
}

void main() {
	ivec2 id = ivec2(gl_GlobalInvocationID.xy);
	ivec2 n = textureSize(src, 0);
	ivec2 c = id + ivec2(shift.xy);
	vec2 w = win.xy + (vec2(id) + 0.5) * win.z;
	float dt = win.w;
	if (id.y == 0 && id.x < 64) {   // the heights the hulls ask for
		vec4 q = probes[id.x];
		vec2 uv = (q.xy - win.xy) / (win.z * vec2(n)) + shift.xy / vec2(n);
		heights[id.x] = q.z > 0.5 && all(greaterThan(uv, vec2(0.0))) && all(lessThan(uv, vec2(1.0))) ? textureLod(src, uv, 0.0).r : 0.0;
	}
	vec4 s = texelFetch(src, clamp(c, ivec2(0), n - 1), 0);
	float lift = 0.0;
	for (int j = -R; j <= R; j++) {
		for (int i = -R; i <= R; i++) {
			float k = W[abs(j) * 7 + abs(i)];
			if (k != 0.0) {
				lift += k * texelFetch(src, clamp(c + ivec2(i, j), ivec2(0), n - 1), 0).r;
			}
		}
	}
	vec4 e = texelFetch(src, clamp(c + ivec2(1, 0), ivec2(0), n - 1), 0), f = texelFetch(src, clamp(c - ivec2(1, 0), ivec2(0), n - 1), 0);
	vec4 g = texelFetch(src, clamp(c + ivec2(0, 1), ivec2(0), n - 1), 0), h = texelFetch(src, clamp(c - ivec2(0, 1), ivec2(0), n - 1), 0);
	float v = s.r - s.g;
	float dv = (e.r - e.g) + (f.r - f.g) + (g.r - g.g) + (h.r - h.g) - 4.0 * v;
	float y = s.r + v * (1.0 - DAMP * dt) + VISC * dv - G * dt * dt / win.z * lift;
	float foam = mix(s.b, (e.b + f.b + g.b + h.b) * 0.25, 0.06) * exp(-dt * 0.42);

	// a hull shoulders water aside at the bow and lets it fall in behind the stern
	float hull = 0.0;
	for (int i = 0; i < 8; i++) {
		Hull b = hulls[i];
		if (b.size.x <= 0.0 || distance(w, b.now.xy) > b.size.x + 0.5) {
			continue;
		}
		float a = shape(w, b.now, b.size);
		float push = a * b.size.z - shape(w, b.was, b.size) * b.size.w;
		y += push * 0.42;
		foam += max(push - 0.012, 0.0) * 1.6;
		hull = max(hull, a);
	}
	for (int i = 0; i < 4; i++) {
		vec2 d = (w - wash[i].xy) / max(wash[i].z, 0.01);
		float k = wash[i].w * exp(-dot(d, d) * 2.0);
		if (k > 0.004) {
			float r = hash(floor(w * 5.0) + floor(shift.z * 12.0) * 7.0);
			y += (r - 0.5) * 0.009 * k;
			foam += k * r * dt * 3.2;
		}
	}
	for (int i = 0; i < 16; i++) {
		vec2 d = (w - drops[i].xy) / max(drops[i].z, 0.01);
		float q = dot(d, d);
		if (drops[i].w != 0.0 && q < 9.0) {
			y -= drops[i].w * (1.0 - q) * exp(-q);   // as much up round it as down in it
			foam += max(drops[i].w - 0.03, 0.0) * 9.0 * exp(-q * 0.7);
		}
	}
	// a crest too steep to stand breaks
	foam += max(length(vec2(e.r - f.r, g.r - h.r)) / (2.0 * win.z) - 0.42, 0.0) * dt * 6.0;

	// what stops a wave: ice, shore and piles throw it back; the window's rim swallows it
	vec2 su = (w - grid.xy) / grid.z;
	float shore = textureLod(shore_tex, (su + 0.5) / grid.w, 0.0).r;
	float open_ = smoothstep(shift.w - 0.5, shift.w + 0.3, shore);
	for (int i = 0; i < 12; i++) {
		if (posts[i].z > 0.5) {
			open_ *= smoothstep(0.07, 0.19, distance(w, posts[i].xy));
		}
	}
	vec2 rim = min(vec2(id), vec2(n - 1 - id)) * win.z;
	open_ *= mix(0.9, 1.0, smoothstep(0.0, 4.0, min(rim.x, rim.y)));
	y = clamp(y * open_ * (1.0 - 0.05 * dt), -0.3, 0.3);
	imageStore(dst, id, vec4(y, s.r * open_, clamp(foam, 0.0, 1.0) * step(0.01, open_), hull));
}
