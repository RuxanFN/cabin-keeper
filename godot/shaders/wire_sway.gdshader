shader_type spatial;
render_mode cull_disabled;
// The telephone wires along the road (wires.gd): each span hangs from its two poles and swings in the wind (ck_wind) like a
// skipping rope, most in the middle, every span on its own beat.
global uniform vec4 ck_wind;
uniform vec4 albedo : source_color = vec4(0.1, 0.1, 0.11, 1.0);

void vertex() {
	vec2 w = ck_wind.xz;
	float ws = min(length(w), 7.0);
	float beat = TIME * (1.15 + UV2.y * 0.35) + UV2.y * 40.0;
	float give = UV2.x * UV2.x;   // 0 at the poles, 1 in the middle
	vec2 way = ws > 0.01 ? w / length(w) : vec2(0.0);
	float out_ = give * (0.045 * ws + (0.02 + 0.055 * ws) * sin(beat) + 0.014 * ws * sin(beat * 2.7 + 1.0));
	vec3 lean = inverse(mat3(MODEL_MATRIX)) * vec3(way.x * out_, abs(out_) * 0.18 + give * 0.012 * ws * sin(beat * 1.9), way.y * out_);
	VERTEX += lean;
}

void fragment() {
	ALBEDO = albedo.rgb;
	ROUGHNESS = 0.8;
}
