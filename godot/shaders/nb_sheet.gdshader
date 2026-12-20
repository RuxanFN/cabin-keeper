shader_type spatial;
render_mode cull_disabled, unshaded;
// The notebook's paper (1.0 nbPaperMat, nbBend). Static pages show one texture. The turning sheet is a 24-segment strip
// that is bent here, every frame, from `k` (0..1) and `dir` (1.0 nbBend): it pivots at the gutter and its far edge lags
// behind, so it curls over; it hugs the curved page block at both ends. Its front face shows `front_tex`, its back `back_tex`.
// The textures are rendered 2x, so they are sampled with a small box filter over the pixel's footprint (a viewport
// texture has no mipmaps, and the page is drawn five times smaller than its texture).

uniform sampler2D front_tex : source_color, filter_linear;
uniform sampler2D back_tex : source_color, filter_linear;
uniform bool is_sheet = false;
uniform bool swap_faces = true;
uniform float k = 0.0;
uniform float dir = 1.0;
uniform float sheet = 1.0;   // NB_SHEET
// Unshaded: the hands' lights and cool sky ambient turned the cream paper grey-lavender and changed it from room to room.
uniform vec3 tone : source_color = vec3(0.9, 0.81, 0.64);   // under 1.0 so the paper does not blow out

const int N = 24;
const float G0 = 0.003;
const float PW = 0.150;
const float PH = 0.210;
const float T = 0.0075;
const float V = 0.0872665;   // 5 degrees

float ease(float x) { x = clamp(x, 0.0, 1.0); return x * x * (3.0 - 2.0 * x); }
float rise(float u) {   // NB_RISE
	float a = min(1.0, u / 0.2);
	float t = 1.0 - a;
	return T * (1.0 - t * t * t) * (1.0 + 0.12 * sin(PI * u)) * (1.0 - 0.05 * u);
}

void vertex() {
	if (is_sheet) {
		int idx = int(floor(UV.x / sheet * float(N) + 0.5));
		float A0 = dir > 0.0 ? V : PI - V;
		float A1 = dir > 0.0 ? PI - V : V;
		float edge = ease(k / 0.78);
		float spine = ease((k - 0.16) / 0.84);
		float lift = sin(PI * k);
		float px = 0.0;
		float pz = 0.0;
		float a = A0;
		for (int i = 0; i <= N; i++) {
			if (i > idx) break;
			float u = float(i) / float(N);
			a = mix(A0, A1, mix(spine, edge, pow(u, 1.6)));
			if (i == 0) {
				px = cos(a) * G0;
				pz = sin(a) * G0;
			} else {
				px += cos(a) * PW * sheet / float(N);
				pz += sin(a) * PW * sheet / float(N);
			}
		}
		float u = float(idx) / float(N);
		// lying on a page it rests on that page's curved top; in the air it just clears the gutter
		float onR = clamp(1.0 - (a - V) / 0.35, 0.0, 1.0);
		float onL = clamp(1.0 - (PI - V - a) / 0.35, 0.0, 1.0);
		float h = (rise(u * sheet) + 0.0008) * max(onR, onL) + 0.002 * lift;
		VERTEX = vec3(px, UV.y > 0.5 ? -PH / 2.0 : PH / 2.0, pz + h);
		NORMAL = vec3(-sin(a), 0.0, cos(a));
	}
}

vec3 paper(sampler2D t, vec2 uv) {
	vec2 d = fwidth(uv) * 0.5;
	vec3 c = vec3(0.0);
	for (int i = -1; i <= 1; i++) {
		for (int j = -1; j <= 1; j++) {
			c += texture(t, uv + vec2(float(i), float(j)) * d).rgb;
		}
	}
	return c / 9.0;
}

void fragment() {
	vec3 c;
	if (is_sheet) {
		bool front = FRONT_FACING != swap_faces;
		c = front ? paper(front_tex, UV) : paper(back_tex, vec2(1.0 - UV.x, UV.y));
	} else {
		c = paper(front_tex, UV);
	}
	// the turning sheet keeps a little shade as it stands up, so it still reads as curling
	float shade = is_sheet ? mix(0.8, 1.0, abs(dot(normalize(NORMAL), VIEW))) : 1.0;
	ALBEDO = c * tone * shade;
}
