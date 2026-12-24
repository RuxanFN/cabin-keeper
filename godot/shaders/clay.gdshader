shader_type spatial;
// A baked clay model (cabin-keeper/blender/clay_kit.py): its own colour and normal maps, as its StandardMaterial3D drew them, with the clay's
// close surface on top. clay_look.gd puts it on every material named ...Clay.
render_mode cull_disabled;
#include "clay_detail.gdshaderinc"
#include "res://shaders/water.gdshaderinc"
#include "clay_snow.gdshaderinc"
uniform sampler2D albedo_tex : source_color, hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform vec4 tint : source_color = vec4(1.0);
uniform float rough = 0.78;
uniform float metal = 0.0;
uniform bool vertex_tint = false;
uniform int stuff = 0;   // what a plain-coloured thing is made of: 1 wood, 2 stone. The baked models have theirs in their maps (clay_kit.py wood_tone, stone_tone_)
uniform bool banks = false;   // the river: its broad banks are in the ground map and the ring draws them, so they are cut out under it
uniform bool snowy = false;   // an outside model: the snow painted on it is real snow (ClayLook)
varying vec3 cp;   // the model's own space, in metres
varying vec3 cn;
varying vec3 w_at;
varying float v_snow;   // how much of this pixel is snow, for light()

void vertex() {
	vec3 s = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	cp = VERTEX * s;
	cn = NORMAL / s;
	w_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (snowy && !banks && cp.y < LOW) {
		float dy = clay_dent(albedo_tex, UV, w_at);
		VERTEX += inverse(mat3(MODEL_MATRIX)) * vec3(0.0, dy, 0.0);
		w_at.y += dy;
	}
}

// The same grain and the same cloudy, pitted stone as the baked models', on one of the three sides. x: the tone about 1, yz: the slope of its lines.
vec3 lines(vec2 p) {   // p: metres along, across (up a wall)
	if (stuff == 2) {
		vec3 a = wq_noise(p * 3.1), b = wq_noise(p * 8.3 + 4.0), c = wq_noise(p * 17.0);
		float pit = smoothstep(0.16, 0.34, c.x);
		return vec3(1.0 + a.x * 0.22 + b.x * 0.10 - 0.14 * pit, (a.yz * 0.02 + b.yz * 0.03 - c.yz * 0.05 * pit));
	}
	vec3 a = wq_noise(p * vec2(0.9, 3.0));
	vec3 b = wq_noise(p * vec2(0.6, 7.0) + 9.0);
	float t = (p.y + 0.05 * a.x) / 0.036 * TAU + 3.0 * b.x;
	float line = smoothstep(0.25, 1.0, sin(t));
	float px = 1.0 - smoothstep(0.25, 0.6, fwidth(p.y) / 0.036);
	return vec3(1.05 - 0.20 * line * px - 0.05 * (1.0 - px) + 0.12 * wq_noise(p * vec2(0.7, 11.0)).x, 0.0, -0.10 * cos(t) * step(0.25, sin(t)) * px);
}

void fragment() {
	vec3 col = texture(albedo_tex, UV).rgb * tint.rgb * (vertex_tint ? COLOR.rgb : vec3(1.0));
	float k = snowy ? clay_snow(col) : 0.0;
	if (banks) {
		// only where the trail goes down: elsewhere the two lie together and look the same, and a cut at the ice's lip showed the void past the ring's edge
		float any = 0.0;
		if (clay_cold(col) > 0.5 && trail_at(w_at.xz, any) < -0.004 && under_ring(w_at, 0.025)) discard;
		if (!FRONT_FACING) {   // looking in under that edge: snow, not the shell's black inside
			col = vec3(0.855, 0.888, 0.939);
			k = 1.0;
		}
	}
	vec3 n = normalize(cn);
	vec3 was = n;
	clay_detail(cp, n, col, length(VERTEX), 1.0 - k);
	if (stuff > 0) {
		vec3 w = pow(abs(was), vec3(6.0));
		w /= w.x + w.y + w.z;
		vec3 a = w.x > 0.04 ? lines(cp.zy) : vec3(1.0, 0.0, 0.0);
		vec3 b = w.z > 0.04 ? lines(cp.xy) : vec3(1.0, 0.0, 0.0);
		vec3 c = w.y > 0.04 ? lines(cp.xz) : vec3(1.0, 0.0, 0.0);
		col *= a.x * w.x + b.x * w.z + c.x * w.y;
		n = normalize(n - (vec3(0.0, a.z, a.y) * w.x + vec3(b.y, b.z, 0.0) * w.z + vec3(c.y, 0.0, c.z) * w.y) * (1.0 - smoothstep(8.0, 16.0, length(VERTEX))));
	}
	METALLIC = metal;
	// the baked normal first, then the tilt the close surface adds, turned from the model's space to the view's
	vec3 t = texture(normal_tex, UV).xyz * 2.0 - 1.0;
	t.z = sqrt(max(0.0, 1.0 - dot(t.xy, t.xy)));
	vec3 vn = normalize(TANGENT * t.x + BINORMAL * t.y + NORMAL * t.z);
	vec3 add = normalize(MODEL_NORMAL_MATRIX * n) - normalize(MODEL_NORMAL_MATRIX * was);
	NORMAL = normalize(vn + (VIEW_MATRIX * vec4(add, 0.0)).xyz * (FRONT_FACING ? 1.0 : -1.0));
	float r = rough;
	v_snow = k;
	if (k > 0.0) {
		vec3 wn = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
		vec3 glow;
		clay_to_snow(k, w_at, cp.y < LOW, CAMERA_POSITION_WORLD, col, wn, r, glow);
		NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
		EMISSION = glow;
	}
	ALBEDO = col;
	ROUGHNESS = r;
}

void light() {
	vec3 d, f;
	float dg;
	clay_light(NORMAL, VIEW, LIGHT, ALBEDO, ROUGHNESS, METALLIC, 0.04, d, dg, f);
	DIFFUSE_LIGHT += mix(d * ATTENUATION * LIGHT_COLOR, snow_light(dot(NORMAL, LIGHT), ATTENUATION, LIGHT_COLOR), v_snow);
	SPECULAR_LIGHT += dg * f * SPECULAR_AMOUNT * ATTENUATION * LIGHT_COLOR * (1.0 - v_snow);
}
