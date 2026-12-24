shader_type spatial;
render_mode cull_disabled;
// The fold-out tourist map (tourist_map.gd, build_tourist_map.py): ten panels, five across (UV2.x) and two down (UV2.y). Shut, the
// lower row is folded up over the front and the columns are pleated, so the last panel's back is the cover. `crease` is where the six
// fold lines down the sheet are (x, z: TouristMap.creases), `phi` how far the lower row is folded up, `curl` how far its free edge
// trails, `belly` how far a panel bends out. TouristMap.fold() is the same sum, for the pin.
// Lit like the mittens that hold it: by the hearth inside, the moon or sun outside (hands.gd _follow_world), each panel by the way it faces.

uniform sampler2D front_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D back_tex : source_color, filter_linear_mipmap_anisotropic;   // the lower row's backs, the way up they are seen folded
uniform vec2 crease[6];
uniform float phi = 3.14159;
uniform float curl = 0.0;
uniform float belly = 0.0;

const float PW = 0.08;
const float PH = 0.125;

void vertex() {
	int c = int(UV2.x + 0.5);
	float f = VERTEX.x / PW + 2.5 - UV2.x;
	vec2 along = normalize(crease[c + 1] - crease[c]);
	vec2 out_ = vec2(-along.y, along.x);
	vec2 q = mix(crease[c], crease[c + 1], f) + out_ * belly * 4.0 * f * (1.0 - f);
	vec2 m = normalize(out_ - along * belly * 4.0 * (1.0 - 2.0 * f) / PW);
	vec3 n = vec3(m.x, 0.0, m.y);
	vec3 p = vec3(q.x, VERTEX.y, q.y);
	if (UV2.y > 0.5) {
		float r = abs(VERTEX.y);
		float a = phi + curl * r / PH;
		p.y = -r * cos(a);
		p.z += r * sin(a);
		p += n * 0.0004 * (1.0 - cos(phi)) * 0.5;   // folded flat, it lies on the panel above, not in it
		vec2 t = normalize(vec2(-cos(a) + r * sin(a) * curl / PH, sin(a) + r * cos(a) * curl / PH));   // down the paper (y, z)
		n = normalize(vec3(n.x * -t.x, n.z * t.y, n.z * -t.x));
	}
	VERTEX = p;
	NORMAL = n;
}

void fragment() {
	bool low = UV.y > 0.5;
	bool printed = FRONT_FACING;
	vec3 c = printed ? texture(front_tex, UV).rgb : texture(back_tex, low ? vec2(UV.x, 2.0 - UV.y * 2.0) : vec2(UV.x * 0.78, UV.y * 2.0)).rgb;
	ALBEDO = c;
	ROUGHNESS = 0.95;
	SPECULAR = 0.15;
	BACKLIGHT = c * 0.35;   // thin paper: a fire behind it shows through a little
}
