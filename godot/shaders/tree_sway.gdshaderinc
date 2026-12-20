// The wind sway every part of a tree shares (pine.gdshader for the needles, tree_part.gdshader for the snow and the bark), so
// the snow rides its boughs and never parts from them: the crown leans with the wind and sways in its gusts, each tree on
// its own beat (from where it stands, so it works per MultiMesh instance); the trunk's foot stays put.
global uniform vec4 ck_wind;   // Snowfall's wind now: x, z in m/s (zero where nothing sets it)

float h1(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453); }

vec3 tree_sway(vec3 v, mat4 model, float time, float tall) {
	vec2 w = ck_wind.xz;
	float ws = length(w) * smoothstep(0.7, 1.0, normalize(model[1].xyz).y);   // a felled pine no longer sways
	if (ws <= 0.01) {
		return v;
	}
	vec2 o = model[3].xz;
	float a = h1(o);
	float b = h1(o + 17.7);
	float r = length(v.xz);
	float y = clamp(v.y / tall, 0.0, 1.0);
	float sway = (0.6 + 0.4 * sin(time * (0.9 + a * 0.5) + a * 40.0)) * min(ws, 6.0) * 0.022 + sin(time * 2.3 + b * 30.0 + r) * 0.004 * min(ws, 6.0);
	vec3 lean = inverse(mat3(model)) * vec3(w.x / length(w), 0.0, w.y / length(w));
	return v + lean * sway * y * y * tall;
}
