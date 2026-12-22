shader_type spatial;
render_mode cull_disabled;
// 1.0's decorShader (cabin-keeper.html "Decorating the cabin"): finishes drawn in world space, so no model needs UVs.
// `pat` is DecorData.PATS (0 = none), `amt` how strong, `sec` the second colour (stain, mortar, check squares),
// `is_floor` paints every face as a floor (boards run along x). Brick, carpet and tile lie flat over the geometry.

uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D tone : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;   // the clay's grain, creases and lumps (clay_cabin.glb)
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float rough = 0.9;
uniform float metal = 0.0;
uniform int pat = 0;
uniform float amt = 0.0;
uniform vec4 sec : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float is_floor = 0.0;
uniform vec3 origin = vec3(0.0);   // the inn's own origin: the patterns are laid out in its space

varying vec3 vDW;
varying vec3 vDN;
varying vec3 vAX;   // the object's own across direction, level: cloth patterns follow it over folds

float dHash(vec2 p) { p = fract(p * vec2(234.34, 435.345)); p += dot(p, p + 34.23); return fract(p.x * p.y); }
float dNoise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(dHash(i), dHash(i + vec2(1.0, 0.0)), f.x), mix(dHash(i + vec2(0.0, 1.0)), dHash(i + vec2(1.0, 1.0)), f.x), f.y);
}
float dFbm(vec2 p) { return dNoise(p) * 0.55 + dNoise(p * 2.1 + 7.3) * 0.3 + dNoise(p * 4.3 - 3.1) * 0.15; }

void vertex() {
	vDW = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - origin;
	vDN = normalize(mat3(MODEL_MATRIX) * NORMAL);
	vec3 ax = mat3(MODEL_MATRIX) * vec3(1.0, 0.0, 0.0);
	vAX = normalize(vec3(ax.x, 0.0, ax.z) + vec3(1e-4, 0.0, 0.0));
}

void fragment() {
	vec3 n = normalize(vDN);
	bool fl = is_floor > 0.5 || abs(n.y) > 0.6;
	vec3 tg = normalize(vec3(-n.z, 0.0, n.x) + vec3(1e-4, 0.0, 0.0));
	// plaid, tweed and cord on folded cloth (curtains, cushions): each pleat faces its own way, so a tangent from the
	// surface normal flipped from fold to fold and scrambled the checks into noise; the object's axis keeps them straight
	if (pat >= 8 && pat <= 10) tg = vAX;
	float u = fl ? vDW.x : dot(vDW, tg);
	float v = fl ? vDW.z : vDW.y;
	vec2 sp = fl ? vDW.xz : vec2(u, v);
	vec3 col = albedo.rgb;
	vec3 uc = sec.rgb;
	vec2 bulge = vec2(0.0);   // which way a brick or tile rounds off here, along its row and up
	if (pat == 1) {
		float g = dNoise(vec2(u * 1.3, v * 34.0)) * 0.6 + dNoise(vec2(u * 3.1, v * 90.0)) * 0.4;
		float ring = smoothstep(0.82, 1.0, sin(v * 140.0 + dNoise(vec2(u * 1.7, v * 6.0)) * 9.0));
		col *= 1.0 + amt * ((g - 0.5) * 0.55 - ring * 0.22);
	} else if (pat == 2) {
		float m = smoothstep(0.42, 0.82, dNoise(vec2(u * 1.1, v * 26.0)) * 0.7 + dNoise(vec2(u * 4.0, v * 70.0)) * 0.3);
		col = mix(col, uc, m * amt * 0.75);
		col *= 0.97 + 0.06 * dNoise(vec2(u * 0.7, v * 5.0));
	} else if (pat == 3) {
		float wear = smoothstep(0.7, 0.86, dFbm(vec2(u, v) * 3.2 + 1.7));
		col *= 0.95 + 0.08 * dNoise(vec2(u * 0.8, v * 9.0)) + 0.03 * dNoise(vec2(u * 18.0, v * 3.0));
		col = mix(col, uc, wear * amt);
	} else if (pat == 4) {
		float c = mod(floor(vDW.x / 0.4) + floor(vDW.z / 0.4), 2.0);
		if (fl) col = mix(col, uc, c * amt);
		col *= 0.95 + 0.08 * dNoise(vDW.xz * 7.0);
		col = mix(col, col * 0.82, smoothstep(0.75, 0.9, dFbm(vDW.xz * 2.3)) * 0.5);
	} else if (pat == 5) {
		vec2 tq = sp / 0.1;
		vec2 cell = floor(tq), f = fract(tq);
		float grout = 1.0 - step(0.07, f.x) * step(0.07, f.y) * step(f.x, 0.97) * step(f.y, 0.97);
		float blue = mod(cell.x + cell.y, 2.0);
		col = mix(col, uc, blue * amt) * (0.93 + 0.1 * dHash(cell));
		col = mix(col, vec3(0.78, 0.76, 0.72), grout);
	} else if (pat == 6) {
		col *= 0.88 + 0.2 * dFbm(sp * 5.0);
		col = mix(col, uc, step(0.9, dHash(floor(sp * 140.0))) * amt * 0.8);
	} else if (pat == 7) {
		float w = dFbm(sp * 2.4) * 6.0;
		float vein = 1.0 - smoothstep(0.0, 0.07, abs(sin((sp.x * 0.8 + sp.y * 1.3) * 4.0 + w)));
		float fine = 1.0 - smoothstep(0.0, 0.03, abs(sin((sp.x * 1.9 - sp.y) * 9.0 + w * 1.6)));
		col = mix(col, uc, (vein * 0.85 + fine * 0.35) * amt);
		col *= 0.97 + 0.05 * dNoise(sp * 20.0);
	} else if (pat == 8) {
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
	} else if (pat == 11) {
		// brick in running bond, 21 x 7 cm, every brick its own shade, sec is the mortar
		vec2 q = sp / vec2(0.21, 0.07);
		q.x += 0.5 * mod(floor(q.y), 2.0);
		vec2 cell = floor(q), f = fract(q);
		float mortar = 1.0 - step(0.035, f.x) * step(f.x, 0.975) * step(0.1, f.y) * step(f.y, 0.92);
		col *= 0.8 + 0.3 * dHash(cell);
		col *= 0.92 + 0.12 * dNoise(sp * 30.0);
		col = mix(col, col * 0.85, smoothstep(0.6, 0.9, dFbm(sp * 3.0)) * 0.6);
		col = mix(col, uc * (0.9 + 0.15 * dNoise(sp * 50.0)), mortar * amt);
		bulge = sign(f - 0.5) * smoothstep(vec2(0.36, 0.22), vec2(0.5), abs(f - 0.5));
	} else if (pat == 12) {
		col *= 0.9 + 0.12 * dNoise(sp * 70.0) + 0.06 * dNoise(sp * 6.0);
		col *= 1.0 - 0.07 * dHash(floor(sp * 420.0));
	} else if (pat == 13) {
		vec2 q = sp / 0.3;
		vec2 cell = floor(q), f = fract(q);
		float grout = 1.0 - step(0.025, f.x) * step(f.x, 0.975) * step(0.025, f.y) * step(f.y, 0.975);
		col *= 0.86 + 0.22 * dHash(cell);
		col *= 0.95 + 0.08 * dNoise(sp * 14.0) + 0.04 * dNoise(sp * 80.0);
		col = mix(col, uc, grout * amt);
		bulge = sign(f - 0.5) * smoothstep(vec2(0.38), vec2(0.5), abs(f - 0.5));
	}
	ALBEDO = col * mix(vec3(1.0), texture(tone, UV).rgb, pat >= 11 ? 0.4 : 1.0);
	NORMAL_MAP = pat >= 11 ? vec3(0.5, 0.5, 1.0) : texture(relief, UV).rgb;
	ROUGHNESS = rough;
	METALLIC = metal;
	if (pat >= 11) {
		// lie flat over whatever is under it: a floor faces straight up, a wall straight out
		vec3 nf = is_floor > 0.5 ? vec3(0.0, 1.0, 0.0) : (abs(n.y) > 0.6 ? vec3(0.0, sign(n.y), 0.0) : normalize(vec3(n.x, 0.0, n.z) + vec3(1e-4, 0.0, 0.0)));
		vec3 along = fl ? vec3(1.0, 0.0, 0.0) : tg;   // each brick and tile is its own pressed piece, soft at the edges
		vec3 up = fl ? vec3(0.0, 0.0, 1.0) : vec3(0.0, 1.0, 0.0);
		NORMAL = normalize((VIEW_MATRIX * vec4(nf + (along * bulge.x + up * bulge.y) * 0.7, 0.0)).xyz);
	}
}
