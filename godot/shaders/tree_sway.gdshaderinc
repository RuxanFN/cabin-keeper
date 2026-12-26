// The wind sway every part of a tree shares (pine.gdshader for the needles, tree_part.gdshader for the snow and the bark), so
// the snow rides its boughs and never parts from them: the crown leans with the wind and sways in its gusts, each tree on
// its own beat (from where it stands, so it works per MultiMesh instance); the trunk's foot stays put.
global uniform vec4 ck_wind;   // Snowfall's wind now: x, z in m/s (zero where nothing sets it)
global uniform vec4 ck_brush;  // where the keeper is in among the boughs, world space; w: how far they are pressed aside (bough_brush.gd)

float h1(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453); }

// The boughs round that point go aside and down, and swing back past their rest when it lets go. The trunk stays.
vec3 tree_brush(vec3 v, mat4 model) {
	if (ck_brush.w == 0.0) {
		return v;
	}
	vec3 at = (model * vec4(v, 1.0)).xyz;
	vec3 d = (at - ck_brush.xyz) * vec3(1.0, 0.7, 1.0);
	float k = (1.0 - smoothstep(0.2, 1.25, length(d))) * smoothstep(0.12, 0.6, length(at.xz - model[3].xz));
	vec2 away = d.xz / max(length(d.xz), 0.05);
	return v + inverse(mat3(model)) * (vec3(away.x * 0.36, -0.24, away.y * 0.36) * k * ck_brush.w);
}

vec3 tree_sway(vec3 v, mat4 model, float time, float tall) {
	v = tree_brush(v, model);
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
