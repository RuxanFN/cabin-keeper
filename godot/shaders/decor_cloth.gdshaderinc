// The finishes of decor.gdshader that cloth wears: plaid 8, tweed 9, cord 10 (DecorData.PATS). quilt.gdshader draws them on the throw while you get into bed.

uniform int pat = 0;
uniform float amt = 0.0;
uniform vec4 sec : source_color = vec4(0.0, 0.0, 0.0, 1.0);

float dHash(vec2 p) { p = fract(p * vec2(234.34, 435.345)); p += dot(p, p + 34.23); return fract(p.x * p.y); }
float dNoise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(dHash(i), dHash(i + vec2(1.0, 0.0)), f.x), mix(dHash(i + vec2(0.0, 1.0)), dHash(i + vec2(1.0, 1.0)), f.x), f.y);
}

vec3 cloth(vec3 col, vec3 uc, vec2 sp) {
	if (pat == 8) {
		vec2 q = sp / 0.11;
		float bx = step(0.5, fract(q.x)), by = step(0.5, fract(q.y));
		float k = bx * by;
		float half_ = (bx + by) * 0.5 - k;
		col = mix(col, uc, k * amt);
		col = mix(col, mix(col, uc, 0.5), half_ * amt * 0.9);
		col *= 0.96 + 0.06 * dNoise(q * 9.0);
	} else if (pat == 9) {
		col *= 1.0 + amt * (dHash(floor(sp * 220.0)) - 0.5) * 0.5;
		col *= 0.95 + 0.08 * dNoise(sp * 30.0);
	} else if (pat == 10) {
		col *= 1.0 - amt * 0.35 * smoothstep(0.2, 0.8, abs(sin(sp.x * 180.0)));
		col *= 0.96 + 0.06 * dNoise(sp * 12.0);
	}
	return col;
}
