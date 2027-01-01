shader_type spatial;
render_mode cull_disabled;
// The fold-out tourist map, rolled out in clay (tourist_map.gd, build_tourist_map.py): ten panels, five across (UV2.x) and two down (UV2.y). Shut, the
// lower row is folded up over the front and the columns are pleated, so the last panel's back is the cover. `crease` is where the six
// fold lines down the sheet are (x, z: TouristMap.creases), `phi` how far the lower row is folded up, `curl` how far its free edge
// trails, `belly` how far a panel bends out. TouristMap.fold() is the same sum, for the pin.
// Lit like the mittens that hold it: by the hearth inside, the moon or sun outside (hands.gd _follow_world), each panel by the way it faces.

uniform sampler2D front_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D back_tex : source_color, filter_linear_mipmap_anisotropic;   // the lower row's backs, the way up they are seen folded
uniform sampler2D relief_tex : filter_linear_mipmap_anisotropic;   // what is drawn on it, raised (bake_map_relief.py): red and green its slope, blue the shade round it
#include "res://shaders/map_shut.gdshaderinc"
uniform vec2 crease[6];
uniform float phi = 3.14159;
uniform float curl = 0.0;
uniform float belly = 0.0;

const float PW = 0.08;
const float PH = 0.125;

varying float side;   // 1 on the printed side, -1 on the back

vec2 facing(int c) {
	vec2 along = normalize(crease[c + 1] - crease[c]);
	return vec2(-along.y, along.x);
}

void vertex() {
	int c = int(UV2.x + 0.5);
	float f = VERTEX.x / PW + 2.5 - UV2.x;
	float off = VERTEX.z;   // half the sheet's thickness, this side's
	side = sign(off);
	vec2 out_ = facing(c);
	vec2 along = vec2(out_.y, -out_.x);
	vec2 q = mix(crease[c], crease[c + 1], f) + out_ * belly * 4.0 * f * (1.0 - f);
	vec2 m = normalize(out_ - along * belly * 4.0 * (1.0 - 2.0 * f) / PW);
	vec2 fold = m;   // on a fold both panels go off the same way, so the clay stays whole round it
	if (f < 0.01 && c > 0) fold = normalize(m + facing(c - 1));
	if (f > 0.99 && c < 4) fold = normalize(m + facing(c + 1));
	vec2 soft = normalize(mix(m, fold, 0.5));
	vec3 n = vec3(soft.x, 0.0, soft.y);
	vec3 away = vec3(fold.x, 0.0, fold.y);
	vec3 up = vec3(0.0, 1.0, 0.0);
	vec3 p = vec3(q.x, VERTEX.y, q.y);
	if (UV2.y > 0.5) {
		float r = abs(VERTEX.y);
		float a = phi + curl * r / PH;
		p.y = -r * cos(a);
		p.z += r * sin(a);
		p += n * abs(off) * 1.15 * (1.0 - cos(phi)) * smoothstep(0.0, 0.01, r);   // folded flat, it lies on the panel above, not in it
		vec2 t = normalize(vec2(-cos(a) + r * sin(a) * curl / PH, sin(a) + r * cos(a) * curl / PH));   // down the sheet (y, z)
		n = normalize(vec3(n.x * -t.x, n.z * t.y, n.z * -t.x));
		away = normalize(vec3(away.x * -t.x, away.z * t.y, away.z * -t.x));
		up = -vec3(0.0, t.x, t.y);
	}
	vec3 right = normalize(cross(up, n));
	VERTEX = p + away * off;
	NORMAL = normalize(right * NORMAL.x + up * NORMAL.y + n * NORMAL.z);
	TANGENT = right;
	BINORMAL = up;
}

void fragment() {
	bool low = UV.y > 0.5;
	bool printed = side > 0.0;
	vec3 c = printed ? texture(front_tex, UV).rgb : texture(back_tex, low ? vec2(UV.x, 2.0 - UV.y * 2.0) : vec2(UV.x * 0.78, UV.y * 2.0)).rgb;
	if (printed) c = dim_shut(c, UV);
	vec3 r = texture(relief_tex, UV).rgb;
	ALBEDO = printed ? c * mix(0.62, 1.0, r.b) : c;   // blue: the shade in round what stands up
	if (printed) {
		vec2 g = r.rg * 2.0 - 1.0;
		NORMAL_MAP = vec3(g * 0.5 + 0.5, 1.0);
	}
	ROUGHNESS = 0.8;
	SPECULAR = 0.3;
	BACKLIGHT = c * 0.12;
}
