shader_type spatial;
render_mode cull_disabled;
// The trunk the axe bites into (trunk_cut.gd). COLOR is the bark, taken from Kevin's tree. UV.x is how far the axe has cut in
// from it, UV.y the trunk's radius on that side before. Past a few mm the inside shows, and it is solid: the corky bark's
// own thickness, the pale wet cambium, sapwood, a warmer heart, uneven growth rings that follow the trunk's outline, rays,
// drying cracks from the pith and the long grain. It is worked out from where the point is in the trunk, so every cut shows
// the right piece of it. On top lie the axe's bites and the torn fibres.

uniform float height = 5.0;
uniform vec3 sapwood : source_color = vec3(0.93, 0.80, 0.58);
uniform vec3 latewood : source_color = vec3(0.70, 0.45, 0.24);
uniform vec3 heart : source_color = vec3(0.80, 0.52, 0.31);
uniform vec3 pith : source_color = vec3(0.42, 0.24, 0.14);
uniform vec3 cambium : source_color = vec3(0.90, 0.86, 0.62);
uniform vec3 inner_bark : source_color = vec3(0.46, 0.22, 0.13);
// where the blade will land (felling.gd): its side and height in the tree, how strongly it shows, and 0 cream, 1 gold (the peak)
instance uniform vec4 aim = vec4(0.0);
#include "res://shaders/tree_sway.gdshaderinc"

varying vec3 v_pos;
varying float v_tone;

float n3(vec3 p) {   // smooth noise, 0..1
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float z0 = i.z * 37.0;
	vec4 a = vec4(h1(i.xy + z0), h1(i.xy + vec2(1, 0) + z0), h1(i.xy + vec2(0, 1) + z0), h1(i.xy + vec2(1, 1) + z0));
	float z1 = z0 + 37.0;
	vec4 b = vec4(h1(i.xy + z1), h1(i.xy + vec2(1, 0) + z1), h1(i.xy + vec2(0, 1) + z1), h1(i.xy + vec2(1, 1) + z1));
	vec4 c = mix(a, b, f.z);
	return mix(mix(c.x, c.y, f.x), mix(c.z, c.w, f.x), f.y);
}

void vertex() {
	v_tone = 0.9 + h1(MODEL_MATRIX[3].xz) * 0.18;   // as pine_tripo.gdshader
	v_pos = VERTEX;
	VERTEX = tree_sway(VERTEX, MODEL_MATRIX, TIME, height);
}

void fragment() {
	vec3 bark = COLOR.rgb * v_tone;
	float edge = (n3(v_pos * 90.0) - 0.5) * 0.004;
	float is_in = smoothstep(0.003, 0.005, UV.x + edge);
	vec3 col = bark;
	float rough = 0.92;
	float own = 0.04;
	if (is_in > 0.0) {
		vec3 face = normalize(cross(dFdx(v_pos), dFdy(v_pos)));   // in the tree: is this cut across the grain or along it?
		float across = smoothstep(0.25, 0.8, abs(face.y));
		float r = length(v_pos.xz);
		float ang = atan(v_pos.z, v_pos.x);
		float big = UV.y;
		float deep = big - r;                                     // below the bark
		float thick = 0.011 + 0.005 * n3(vec3(cos(ang) * 9.0, v_pos.y * 14.0, sin(ang) * 9.0));
		// rings: narrow and wide years, nudged by noise, following the trunk's outline
		float wob = (n3(v_pos * vec3(14.0, 1.2, 14.0)) - 0.5) * 0.05 + (n3(v_pos * vec3(45.0, 2.5, 45.0)) - 0.5) * 0.012;
		float t = (r / big + wob);
		float years = t * 17.0 + 0.9 * sin(t * 9.0) + 0.5 * sin(t * 23.0);
		float fy = fract(years);
		float fw = fwidth(years);
		float line = smoothstep(0.35, 0.93, fy) * (1.0 - smoothstep(0.95, 1.0, fy));   // the summer wood darkens slowly, then stops dead
		line = mix(line, 0.30, clamp(fw * 1.6 - 0.25, 0.0, 1.0));                     // far off the rings blend instead of shimmering
		line *= 0.7 + 0.6 * h1(vec2(floor(years), 4.0));
		float to_heart = 1.0 - smoothstep(0.36, 0.52, t);
		vec3 wood = mix(sapwood, heart, to_heart * 0.75);
		wood = mix(wood, latewood * mix(vec3(1.0), vec3(0.86, 0.78, 0.72), to_heart), line * 0.85);
		// rays from the pith, and the pores between them, where it is cut across
		float ray = n3(vec3(v_pos.xz / max(r, 1e-4) * 46.0, r * 14.0));
		wood *= 1.0 + across * (smoothstep(0.62, 0.9, ray) * 0.10 - smoothstep(0.66, 0.3, ray) * 0.05);
		float pore = n3(vec3(v_pos.x, v_pos.y * 0.15, v_pos.z) * 620.0);
		wood *= 1.0 - across * 0.14 * smoothstep(0.62, 0.85, pore) * (1.0 - clamp(fwidth(v_pos.x) * 500.0, 0.0, 1.0));
		// the long grain where it is cut along: fine streaks up the trunk
		float streak = n3(v_pos * vec3(150.0, 5.0, 150.0)) * 0.6 + n3(v_pos * vec3(330.0, 11.0, 330.0)) * 0.4;
		wood *= mix(0.80 + 0.36 * streak, 0.95 + 0.09 * streak, across);
		// drying cracks out of the heart
		for (int k = 0; k < 3; k++) {
			float a0 = float(k) * 2.2 + 0.7 + (n3(vec3(r * 60.0, float(k) * 5.0, 1.0)) - 0.5) * 0.35;
			float da = abs(mod(ang - a0 + 3.14159, 6.28318) - 3.14159) * r;
			float reach = big * (0.45 + 0.2 * float(k % 2));
			wood = mix(wood, wood * 0.28, across * (1.0 - smoothstep(0.0004, 0.0014 * (1.0 - r / reach) + 0.0006, da)) * step(r, reach) * smoothstep(0.004, 0.012, r));
		}
		wood = mix(pith, wood, smoothstep(0.0035, 0.007, r));
		// the layers under the bark
		vec3 cork = inner_bark * (0.55 + 0.7 * n3(v_pos * vec3(130.0, 60.0, 130.0)));
		cork = mix(cork, inner_bark * 1.35, smoothstep(0.55, 0.8, n3(vec3(v_pos.xz / max(r, 1e-4) * 30.0, v_pos.y * 22.0 + deep * 420.0))) * 0.5);
		float in_cam = smoothstep(thick - 0.0008, thick + 0.0008, deep);
		float in_wood = smoothstep(thick + 0.0022, thick + 0.0040, deep);
		vec3 inside = mix(cork, cambium, in_cam);
		inside = mix(inside, wood, in_wood);
		// the axe's bites: each a smooth flat with a fine ridge where it meets the next
		vec2 s = vec2((ang / 6.28318 + 0.5) * 13.0, v_pos.y * 40.0);
		vec2 c0 = floor(s);
		float d1 = 9.0;
		float d2 = 9.0;
		vec2 id = vec2(0.0);
		for (int y = -1; y <= 1; y++) {
			for (int x = -1; x <= 1; x++) {
				vec2 c = c0 + vec2(float(x), float(y));
				vec2 at = c;
				c.x = mod(c.x, 13.0);   // they meet up round the back
				vec2 q = at + 0.15 + 0.7 * vec2(h1(c), h1(c + 5.3)) - s;
				float d = dot(q, q);
				if (d < d1) { d2 = d1; d1 = d; id = c; } else if (d < d2) { d2 = d; }
			}
		}
		float torn = step(0.9, UV.x);   // a broken end or a lifted sliver: fibres, no bites
		float ridge = (1.0 - smoothstep(0.0, 0.10, sqrt(d2) - sqrt(d1))) * (1.0 - torn);
		inside *= 1.0 + ridge * 0.14 * (1.0 - across * 0.5);
		inside *= 1.0 + (h1(id) - 0.5) * 0.10 * (1.0 - torn);
		// light it as it is cut: flat to each bite, then the grain and the ridges standing out
		vec3 flat_n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
		flat_n = dot(flat_n, VIEW) < 0.0 ? -flat_n : flat_n;
		vec3 tilt = (vec3(h1(id + 1.7), h1(id + 2.9), h1(id + 4.1)) - 0.5) * 0.35 * (1.0 - torn);
		float bump = (streak * mix(0.0013, 0.0004, across) - line * 0.0005 * across + ridge * 0.0007) * in_wood;
		vec3 px = dFdx(VERTEX);
		vec3 py = dFdy(VERTEX);
		vec3 rx = cross(py, flat_n);
		vec3 ry = cross(flat_n, px);
		float det = dot(px, rx);
		vec3 grad = sign(det) * (dFdx(bump) * rx + dFdy(bump) * ry);
		vec3 n = normalize(max(abs(det), 1e-9) * flat_n - clamp(grad, -abs(det), abs(det)));
		NORMAL = normalize(mix(NORMAL, normalize(n + tilt), is_in));
		col = mix(bark, inside, is_in);
		rough = mix(0.92, mix(0.95, mix(0.38, 0.66 - ridge * 0.2, in_wood), in_cam), is_in);   // the cambium is wet
		own = mix(0.04, 0.14, is_in);
	}
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = mix(0.2, 0.4, is_in);
	EMISSION = ALBEDO * mix(vec3(0.04, 0.06, 0.1), vec3(own), is_in);   // fresh wood stands out even in the crown's shade
	if (aim.z > 0.0) {   // the blade's edge laid on the wood: a fine line tapering to both ends, with a dark score under it
		vec2 a = vec2(cos(aim.x), -sin(aim.x));
		float along = (v_pos.x * a.y - v_pos.z * a.x) / 0.088;
		float facing = smoothstep(0.0, 0.04, dot(v_pos.xz, a));
		float taper = max(0.0, 1.0 - along * along) * facing;
		float off = abs(v_pos.y - aim.y - along * 0.006);
		float px1 = fwidth(v_pos.y);
		float core = (1.0 - smoothstep(0.0034 * taper, 0.0034 * taper + px1 + 0.0004, off)) * step(0.001, taper);
		float score = (1.0 - smoothstep(0.005 * taper, 0.016 * taper + px1, off)) * step(0.001, taper);
		vec3 tint = mix(vec3(1.0, 0.90, 0.72), vec3(1.0, 0.50, 0.06), aim.w);
		ALBEDO = mix(ALBEDO * (1.0 - 0.8 * score * aim.z), tint, core * aim.z);
		EMISSION = mix(EMISSION * (1.0 - 0.55 * score * aim.z), tint * (0.55 + 0.35 * aim.w), core * aim.z);
	}
}

void light() {   // as pine_tripo.gdshader, so the trunk matches above and below the bole
	float wrap = clamp((dot(NORMAL, LIGHT) + 0.45) / 1.45, 0.0, 1.0);
	DIFFUSE_LIGHT += wrap * ATTENUATION * LIGHT_COLOR / PI;
	vec3 h = normalize(LIGHT + VIEW);
	SPECULAR_LIGHT += pow(max(dot(NORMAL, h), 0.0), mix(90.0, 8.0, ROUGHNESS)) * (1.0 - ROUGHNESS) * 0.35 * ATTENUATION * LIGHT_COLOR / PI;
}
