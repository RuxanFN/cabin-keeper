// The keeper's quilt while you get into bed: what shaders/quilt.gdshader (the bed's own quilt and throw) and quilt_flap.gdshader (its corner,
// folded back) share. bed_climb.gd `lie()` works out the same for the hands.
// "Flat" is the quilt laid out: x across the bed, going on past the edge where it hangs down the near side; z along it.

uniform float crease = 2.0;    // m along WAY where it is folded: nothing past it, no fold
uniform sampler2D drape : filter_linear, repeat_disable, hint_default_black;   // m the cloth is held up by whoever is under it (`_settle`)
uniform float legs = 0.0;      // 0..1 of you under it
uniform float body = 0.0;
uniform float pull = 0.0;      // m the hem is drawn up toward your chin

const vec2 WAY = vec2(-0.5587, -0.8294);
const vec4 AREA = vec4(-1.0, -0.8, 1.6, 1.8);   // the bed that covers: where from, how big
const float MID = 0.592;       // the middle of the cloth lying on the bed
const float R = 0.046;         // how round the crease is
const float EDGE = -0.69;      // where it turns down over the near side of the mattress
const float ROUND = 0.047;     // and how round

float you(vec2 p) {
	float h = textureLod(drape, (p - AREA.xy) / AREA.zw, 0.0).r;
	return h * mix(body, legs, smoothstep(-0.10, 0.12, p.y));
}

float flat_x(vec3 p) {
	if (p.x > EDGE) {
		return p.x;
	}
	float low = MID - ROUND;
	return p.y < low ? EDGE - ROUND * 1.5708 - (low - p.y) : EDGE - ROUND * atan(EDGE - p.x, p.y - low);
}

// A point of the laid out cloth, `h` over its middle, on the bed.
vec3 bend(vec3 q) {
	if (q.x >= EDGE) {
		return vec3(q.x, MID + q.y, q.z);
	}
	float d = EDGE - q.x;
	float a = min(d / ROUND, 1.5708);
	return vec3(EDGE - (ROUND + q.y) * sin(a), MID - ROUND + (ROUND + q.y) * cos(a) - max(0.0, d - ROUND * 1.5708), q.z);
}
