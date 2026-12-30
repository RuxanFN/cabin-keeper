shader_type spatial;
render_mode cull_disabled;
// The corner of the keeper's quilt folded back: it rolls over the crease and lies on the rest, its lining up, hanging down the bed's side where it
// reaches past the edge. The mesh (bed_climb.gd `_flap_mesh`) is the cloth laid out, twice: VERTEX.y is -1 for the lining, 1 for the patchwork side.
#include "res://shaders/quilt.gdshaderinc"

uniform vec4 lining : source_color = vec4(0.86, 0.80, 0.69, 1.0);
uniform vec2 from;             // its near top corner, laid out
const float THICK = 0.017;

varying vec2 flat_at;
varying float past;
varying float side;

vec3 lie(vec3 v, float rounded) {
	vec2 rim = v.xz - from;
	float h = v.y * THICK * sqrt(clamp(mix(1.0, min(rim.x, rim.y) / 0.03, rounded), 0.0, 1.0));   // rounded off to its hem
	h += 0.003 * sin(v.x * 23.0 + v.z * 9.0) * sin(v.z * 31.0);
	float s = dot(v.xz, WAY) - crease;
	vec3 q = vec3(v.x, h, v.z);
	if (s > 0.0) {
		float a = s / R;
		float along = a < PI ? (R - h) * sin(a) : PI * R - s;
		q = vec3(v.x + WAY.x * (along - s), a < PI ? R - (R - h) * cos(a) : 2.0 * R - h, v.z + WAY.y * (along - s));
		q.y += 0.035 * smoothstep(0.24, 0.38, q.z) * smoothstep(PI * 0.7, PI, a);   // over the throw, not through it
	}
	vec3 p = bend(q);
	p.y += you(p.xz);
	return p;
}

void vertex() {
	flat_at = VERTEX.xz - from;
	past = dot(VERTEX.xz, WAY) - crease;
	side = VERTEX.y;
	const float STEP = 0.006;
	vec3 dx = lie(VERTEX + vec3(STEP, 0.0, 0.0), 0.0) - lie(VERTEX - vec3(STEP, 0.0, 0.0), 0.0);
	vec3 dz = lie(VERTEX + vec3(0.0, 0.0, STEP), 0.0) - lie(VERTEX - vec3(0.0, 0.0, STEP), 0.0);
	vec3 n = cross(dz, dx) * VERTEX.y;
	VERTEX = lie(VERTEX, 1.0);
	NORMAL = dot(n, n) > 1e-14 ? normalize(n) : vec3(0.0, 1.0, 0.0);
}

void fragment() {
	if (past < 0.0 || side > 0.0 && flat_at.x + flat_at.y < 0.021) {   // at the very tip the two sides are one
		discard;
	}
	float rim = min(flat_at.x, flat_at.y);
	float run = flat_at.x < flat_at.y ? flat_at.y : flat_at.x;
	float seam = smoothstep(0.004, 0.0, abs(rim - 0.035));
	float stitch = seam * step(0.4, fract(run / 0.022));
	float weave = 0.5 + 0.25 * sin(flat_at.x * 1400.0) + 0.25 * sin(flat_at.y * 1400.0);
	ALBEDO = lining.rgb * (1.0 - 0.13 * seam) * mix(vec3(1.0), vec3(0.72, 0.36, 0.30), stitch * 0.8) * mix(1.0, 0.95 + 0.05 * weave, clamp(1.0 - fwidth(flat_at.x) * 900.0, 0.0, 1.0));
	ROUGHNESS = 0.92;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
