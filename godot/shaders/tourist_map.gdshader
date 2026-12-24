shader_type spatial;
render_mode cull_disabled;
// The fold-out tourist map (tourist_map.gd, build_tourist_map.py): ten panels, five across (UV2.x) and two down (UV2.y). Shut, the
// lower row is folded up over the front and the columns are pleated, so the last panel's back is the cover. `theta` is how far the
// pleats stand, `phi` how far the lower row is folded up. TouristMap.fold() is the same sum, for the pin and the mittens.
// Lit like the mittens that hold it: by the hearth inside, the moon or sun outside (hands.gd _follow_world), each panel by the way it faces.

uniform sampler2D front_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D back_tex : source_color, filter_linear_mipmap_anisotropic;   // the lower row's backs, the way up they are seen folded
uniform float theta = 1.52;
uniform float phi = 3.14159;

const float PW = 0.08;

void vertex() {
	float f = VERTEX.x / PW + 2.5 - UV2.x;
	bool even = mod(UV2.x + 0.5, 2.0) < 1.0;
	float s = even ? sin(theta) : -sin(theta);
	vec3 n = vec3(s, 0.0, cos(theta));
	float h = PW * sin(theta);
	vec3 p = vec3(VERTEX.x * cos(theta), VERTEX.y, (even ? 1.0 - f : f) * h - h * 0.5);
	if (UV2.y > 0.5) {
		p.y = VERTEX.y * cos(phi);
		p.z += abs(VERTEX.y) * sin(phi);
		p += n * 0.0004 * (1.0 - cos(phi)) * 0.5;   // folded flat, it lies on the panel above, not in it
	}
	VERTEX = p;
	NORMAL = UV2.y > 0.5 ? normalize(vec3(n.x * cos(phi), n.z * sin(phi), n.z * cos(phi))) : n;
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
