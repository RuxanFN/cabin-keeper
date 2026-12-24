shader_type canvas_item;
// The loading screen's valley (loading_train.gd): the picture, hazed by its distance, its northern lights moving; the live train
// wherever the mask lets it show; and the train's own light, which the picture knows nothing of.
uniform sampler2D picture : filter_linear_mipmap;
uniform sampler2D mask : filter_linear_mipmap;   // white: the train shows
uniform sampler2D depth : filter_linear_mipmap;   // 0 at 160 m, 1 the sky, as sRGB
uniform sampler2D train : filter_linear;   // see-through viewport: its colour is already times its alpha
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform vec2 span = vec2(1.0);             // how much of the picture the window shows
uniform float wide = 1.7778;               // the window's shape: below, places are in window heights, so round things stay round
uniform float time = 0.0;
uniform vec2 lamp;                         // the headlight, and the way it shines
uniform vec2 lamp_to;
uniform float beam = 0.0;                  // 0 in the tunnel
uniform vec2 tail;                         // the deck under the last carriage and under the engine
uniform vec2 head;
uniform float metre = 0.003;               // a metre at the train
uniform int glow_taps = 16;                // 0: no bloom (low graphics)

const float LIFT = 1.3;                    // the night's own light is dim for a picture
const vec3 HAZE = vec3(0.155, 0.225, 0.40);
const vec3 WARM = vec3(1.0, 0.62, 0.24);

vec3 aurora(vec2 uv, float sky) {   // only its soft part moves: the stars, too small for this mip, stand still
	vec2 w = vec2(texture(noise, uv * vec2(0.7, 0.35) + vec2(time * 0.0040, time * 0.0017)).r,
			texture(noise, uv * vec2(0.5, 0.40) + vec2(-time * 0.0031, 0.4)).r) - 0.5;
	vec3 still = textureLod(picture, uv, 5.0).rgb;
	vec2 uv2 = uv + w * vec2(0.075, 0.06);
	vec3 moved = textureLod(picture, uv2, 5.0).rgb;
	float clear = smoothstep(0.986, 0.999, min(textureLod(depth, uv, 4.5).r, textureLod(depth, uv2, 4.5).r));   // no mountain mixed in, or its ghost swims in the sky
	float green = max(moved.g - max(moved.r, moved.b) * 0.9, 0.0);
	float ray = texture(noise, vec2(uv.x * 1.9 + w.y * 0.3 + time * 0.0060, uv.y * 0.12 + time * 0.0020)).r;   // tall soft curtains
	float breathe = 1.0 + 0.18 * sin(time * 0.23) + 0.10 * sin(time * 0.37 + uv.x * 5.0);
	vec3 add = (moved - still) * 0.8 * clear + vec3(0.10, 0.95, 0.55) * green * mix(0.35, 1.0, clear) * ((ray - 0.42) * 2.2 + breathe - 1.0);
	return add * smoothstep(0.985, 1.0, sky);
}

void fragment() {
	vec2 at = 0.5 + (UV - 0.5) * span;
	float far = pow(texture(depth, at).r, 2.2);
	vec3 p = texture(picture, at).rgb;
	float land = 1.0 - smoothstep(0.985, 1.0, far);
	vec3 col = mix(p, textureLod(picture, at, 2.2).rgb, 0.65 * smoothstep(0.45, 0.8, far) * land);   // far mountains a little soft
	float h = smoothstep(0.12, 0.85, far) * land;
	col = mix(col, vec3(dot(col, vec3(0.3, 0.59, 0.11))) * vec3(0.90, 0.98, 1.16), 0.35 * h);
	col = mix(col, HAZE, 0.42 * h);
	col += aurora(at, far);

	vec2 q = UV * vec2(wide, 1.0);
	// the windows' light on the deck, the rails and the stones under them
	vec2 along = head - tail;
	float len = max(length(along), 0.0001);
	along /= len;
	vec2 r = q - tail;
	float s = dot(r, along);
	float below = dot(r, vec2(-along.y, along.x)) / metre;   // m under the deck
	below *= sign(along.x);
	float on = smoothstep(-2.0, 5.0, s / metre) * smoothstep(-2.0, 5.0, (len - s) / metre);
	float panes = 0.8 + 0.2 * sin(s / metre * 2.9);
	float spill = on * panes * exp(-max(below, 0.0) * 0.42) * smoothstep(-3.5, -0.5, below);
	col += WARM * spill * (p * 4.0 + 0.07) * step(0.02, len);
	// the headlight: a cone of lit air and snow, and what it falls on
	vec2 b = q - lamp;
	vec2 dir = lamp_to - lamp;
	float reach = max(length(dir), 0.0001);
	dir /= reach;
	float fwd = dot(b, dir) / reach;
	float side = abs(dot(b, vec2(-dir.y, dir.x))) / (metre * (0.35 + max(fwd, 0.0) * 6.0));
	float cone = exp(-side * side * 1.6) * smoothstep(-0.004, 0.004, fwd) * (exp(-fwd * 2.4) + 0.9 * exp(-fwd * 14.0)) * smoothstep(1.0, 0.45, fwd) * beam;
	col += WARM * cone * (0.27 + p * 1.2);

	vec4 t = texture(train, UV) * pow(texture(mask, at).r, 2.2);
	col = col * (1.0 - t.a) + t.rgb;
	// a soft glow round the lit windows and lamps
	if (glow_taps > 0 && s > -8.0 * metre && s < len + 8.0 * metre && abs(below) < 14.0) {
		vec3 g = vec3(0.0);
		for (int i = 0; i < glow_taps; i++) {
			float f = (float(i) + 0.5) / float(glow_taps);
			float a = float(i) * 2.39996;
			vec2 o = vec2(cos(a), sin(a)) * sqrt(f) * metre * 2.6;
			vec4 c = texture(train, UV + o / vec2(wide, 1.0));
			g += max(c.rgb - vec3(0.42), vec3(0.0)) * step(c.b * 1.35, c.r) * exp(-f * 2.0);   // warm light only, not the steam
		}
		col += g / float(glow_taps) * vec3(1.0, 0.74, 0.42) * 2.8;
	}
	COLOR.rgb = col * LIFT;   // COLOR.a stays: the screen fades it
}
