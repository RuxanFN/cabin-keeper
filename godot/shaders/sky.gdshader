shader_type sky;
// The 1.0 skyDome (cabin-keeper.html, "The sky by the hour"): hour colours, stars wheeling round SKY_POLE, a moon with a phase
// and a dusk/dawn sun. Colours are linear and come from sky.gd (SKY_KEYS). The radiance pass is only the ambient: 1.0's
// HemisphereLight, sky colour above and ground colour below (Godot convolves that to three's (1 + n.y) / 2 mix; tools/render_calib.gd).
uniform vec3 uTop = vec3(0.01, 0.02, 0.05);
uniform vec3 uHor = vec3(0.02, 0.03, 0.08);
uniform vec3 uSun = vec3(0.0, -1.0, 0.0);
uniform vec3 uMoon = vec3(0.0, 1.0, 0.0);
uniform vec3 uGlow = vec3(0.0);
uniform float uStars = 1.0;
uniform float uPhase = 3.14159;
uniform float uCloud = 0.0;
uniform float uTimeS = 0.0;
uniform float uRot = 0.0;
uniform float uMoonK = 1.0;
uniform vec3 uHemiTop = vec3(0.0);
uniform vec3 uHemiGround = vec3(0.0);
uniform float uAurora = 0.0;   // northern lights (sky.gd aurora_tonight), 0 to 1

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float hash1(float x) { return fract(sin(x * 127.1) * 43758.5453); }
float noise1(float x) { float i = floor(x), f = fract(x); f = f * f * (3.0 - 2.0 * f); return mix(hash1(i), hash1(i + 1.0), f); }

// Northern lights: curtains hung in the north (behind the cabin, -Z, where the stars' pole is), drawn on a sky plane so they
// fold away toward the horizon; bright green at the curtain's foot, fading violet up its rays, the folds slowly wandering.
vec3 aurora(vec3 v, float t) {
	if (v.y < 0.01 || v.z > 0.25) return vec3(0.0);
	vec2 q = v.xz / (v.y + 0.08);
	float n = -q.y;   // how far north on the plane
	vec3 sum = vec3(0.0);
	for (int i = 0; i < 2; i++) {
		float fi = float(i);
		float w0 = 2.1 + fi * 1.1 + 0.55 * sin(q.x * (0.32 + fi * 0.1) + t * 0.021 + fi * 2.0) + 0.22 * sin(q.x * 1.05 - t * 0.037 + fi);
		float d = n - w0;
		float foot = smoothstep(0.35, 0.0, d) * exp(-max(-d, 0.0) / (0.5 + fi * 0.2));   // sharp foot on the far side, rays fading up
		float rays = 0.45 + 0.55 * noise1(q.x * 7.0 + t * 0.06 + fi * 9.0) * (0.6 + 0.4 * noise1(q.x * 2.3 - t * 0.03));
		float sweep = 0.55 + 0.45 * sin(q.x * 0.5 - t * 0.09 + fi * 3.0);
		vec3 c = mix(vec3(0.05, 0.9, 0.42), vec3(0.55, 0.2, 0.8), smoothstep(0.0, -1.3, d));
		sum += c * foot * rays * sweep * (1.0 - fi * 0.45);
	}
	float side = smoothstep(0.25, -0.2, v.z) * smoothstep(0.0, 0.1, v.y) * smoothstep(0.75, 0.35, v.y);
	return sum * side * 0.22;
}

void sky() {
	vec3 v = normalize(EYEDIR);
	float hz = pow(1.0 - clamp(v.y, 0.0, 1.0), 3.2);
	vec3 col = mix(uTop, uHor, hz);
	if (AT_CUBEMAP_PASS) {
		COLOR = v.y >= 0.0 ? uHemiTop : uHemiGround;
	} else {
		float sd = max(dot(v, uSun), 0.0);
		col += uGlow * (pow(sd, 5.0) * 0.8 + pow(sd, 1.6) * 0.18) * (hz * 0.75 + 0.25);   // the bright side of the sky round the sun
		col += (vec3(1.6, 1.1, 0.6) * smoothstep(0.9993, 0.9996, sd) + vec3(1.0, 0.6, 0.3) * pow(sd, 400.0) * 0.5) * step(-0.03, uSun.y) * (1.0 - uCloud);   // a warm disc and a halo
		float dark = clamp(1.0 - dot(col, vec3(0.3, 0.55, 0.15)) * 4.5, 0.0, 1.0);
		// stars, turning about a pole up behind the cabin
		vec3 A = normalize(vec3(0.0, 0.8, -0.6));
		float c = cos(uRot), s = sin(uRot);
		vec3 r = v * c + cross(A, v) * s + A * dot(A, v) * (1.0 - c);
		float st = 0.0;
		for (int k = 0; k < 2; k++) {
			float sc = k == 0 ? 150.0 : 290.0;
			vec3 p = r * sc;
			vec3 cell = floor(p);
			float h = hash(cell + float(k) * 31.0);
			float th = k == 0 ? 0.975 : 0.955;
			if (h > th) {
				vec3 cen = cell + 0.5 + (vec3(hash(cell + 1.7), hash(cell + 3.1), hash(cell + 5.3)) - 0.5) * 0.5;
				float b = (h - th) / (1.0 - th);
				float tw = 0.7 + 0.3 * sin(uTimeS * (1.5 + h * 6.0) + h * 50.0);
				st += smoothstep(0.34, 0.04, length(p - cen)) * (k == 0 ? 0.35 + b * b * 1.6 : 0.22 + b * 0.4) * tw;
			}
		}
		col += vec3(0.86, 0.9, 1.0) * st * uStars * dark * (1.0 - uCloud) * smoothstep(-0.02, 0.2, v.y);
		if (uAurora > 0.0) {
			col += aurora(v, uTimeS) * uAurora * dark * (0.8 + 0.2 * sin(uTimeS * 0.13));
		}
		// the moon: a disc lit from the side that faces the sun, with faint seas, and a halo
		float md = dot(v, uMoon);
		float mr = 0.03;
		vec3 mx = normalize(cross(vec3(0.0, 1.0, 0.0), uMoon));
		vec3 my = cross(uMoon, mx);
		vec2 q = vec2(dot(v, mx), dot(v, my)) / mr;
		float r2 = dot(q, q);
		float mk = uMoonK * (1.0 - uCloud * 0.92) * smoothstep(-0.06, 0.02, uMoon.y);
		if (md > 0.0 && r2 < 1.0) {
			vec3 n = vec3(q, sqrt(1.0 - r2));
			vec3 L = vec3(sin(uPhase), 0.0, -cos(uPhase));
			float lit = smoothstep(-0.06, 0.08, dot(n, L));
			float sea = 0.84 + 0.16 * sin(q.x * 6.3 + 1.0) * sin(q.y * 7.7 - q.x * 2.0);
			vec3 mc = mix(col + vec3(0.012, 0.016, 0.026), vec3(1.0, 0.97, 0.9) * sea * mix(1.0, 0.75, 1.0 - dark), lit);
			col = mix(col, mc, smoothstep(1.0, 0.9, r2) * mk);
		}
		float illum = 0.5 - 0.5 * cos(uPhase);
		col += vec3(0.5, 0.58, 0.78) * (pow(max(md, 0.0), 900.0) * 0.5 + pow(max(md, 0.0), 60.0) * 0.05) * illum * mk;
		col += vec3(0.16, 0.18, 0.24) * pow(max(md, 0.0), 14.0) * illum * uCloud * uMoonK * smoothstep(-0.1, 0.05, uMoon.y);   // glow through the cloud
		COLOR = col;
	}
}
