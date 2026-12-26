shader_type spatial;
// A drink or soup that moves in its cup (scripts/liquids.gd works out how): the clay model's own surface, bent to the waves, wet, and swirled round.
// `loose`: the vegetables in a bowl (SoupBits), each piece (its number in UV2) floating where Liquids.Cup has it.
render_mode cull_disabled;
uniform sampler2D albedo_tex : source_color, hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform vec4 tint : source_color = vec4(1.0);
uniform float rough = 0.2;
uniform float radius = 0.04;    // of the surface, m
uniform float wall = 0.0;       // how much wider the cup gets per metre up
uniform float deep = 0.07;      // m from the surface at rest to the cup's floor
uniform bool loose = false;
uniform vec2 home[24];           // each piece's middle in the model
uniform vec4 pieces[24];         // xy: where it is now, z: its turn
instance uniform vec4 lean = vec4(0.0);    // xy: the slope that keeps it level in a tipped cup, zw: the slosh's, m/m
instance uniform vec4 wave = vec4(0.0);    // x: the ring wave, yz: the two-sided ones, w: how far it has sunk, m
instance uniform float swirl = 0.0;        // rad
varying vec2 at;

// x: height, yz: its slope. The same sum as Liquids.Cup.height.
vec3 surface(vec2 p) {
	vec2 q = p / radius;
	float r2 = min(dot(q, q), 1.0), side = dot(lean.zw, p);
	float h = wave.w + dot(lean.xy, p) + side * (1.5 - 0.5 * r2) + wave.x * (1.0 - 2.0 * r2) + wave.y * (q.x * q.x - q.y * q.y) + wave.z * 2.0 * q.x * q.y;
	vec2 g = lean.xy + lean.zw * (1.5 - 0.5 * r2) - side * q / radius - 4.0 * wave.x * q / radius + 2.0 * vec2(wave.y * q.x + wave.z * q.y, wave.z * q.x - wave.y * q.y) / radius;
	return vec3(h, g);
}

void vertex() {
	int id = loose ? int(UV2.x + 0.5) : 0;
	float a = loose ? pieces[id].z : swirl;
	float c = cos(a), s = sin(a);
	if (loose) {
		VERTEX.xz -= home[id];
	}
	mat3 turn = mat3(vec3(c, 0.0, -s), vec3(0.0, 1.0, 0.0), vec3(s, 0.0, c));
	VERTEX = turn * VERTEX;
	NORMAL = turn * NORMAL;
	TANGENT = turn * TANGENT;
	BINORMAL = turn * BINORMAL;
	at = VERTEX.xz;
	if (loose) {   // stiff: the whole piece takes the height and the slope under its middle
		at = pieces[id].xy;
		vec3 f = surface(at);
		float y = max(f.x, -deep);
		vec3 up = normalize(vec3(-f.y, 1.0, -f.z)), x = normalize(vec3(up.y, -up.x, 0.0));
		mat3 tip = mat3(x, up, cross(x, up));
		VERTEX = tip * VERTEX + vec3(at.x, y, at.y);
		VERTEX.xz += at * (max(0.2, 1.0 + wall * y / radius) - 1.0);
		NORMAL = tip * NORMAL;
		TANGENT = tip * TANGENT;
		BINORMAL = tip * BINORMAL;
	} else {
		float h = max(surface(at).x, -deep);
		VERTEX.xz *= max(0.2, 1.0 + wall * h / radius);   // out to the cup's side at that height
		VERTEX.y += h;
	}
}

void fragment() {
	vec3 t = texture(normal_tex, UV).xyz * 2.0 - 1.0;
	t.z = sqrt(max(0.0, 1.0 - dot(t.xy, t.xy)));
	vec3 vn = normalize(TANGENT * t.x + BINORMAL * t.y + NORMAL * t.z);
	ROUGHNESS = rough;
	SPECULAR = 0.55;
	vec3 col = texture(albedo_tex, UV).rgb * tint.rgb;
	NORMAL = vn;
	if (!loose) {
		vec2 g = surface(at).yz;
		vec3 bend = normalize(MODEL_NORMAL_MATRIX * normalize(vec3(-g.x, 1.0, -g.y))) - normalize(MODEL_NORMAL_MATRIX * vec3(0.0, 1.0, 0.0));
		NORMAL = normalize(vn + (VIEW_MATRIX * vec4(bend, 0.0)).xyz);
		float crest = clamp((surface(at).x - wave.w - dot(lean.xy, at)) / (radius * 0.25), -1.0, 1.0);
		col *= 1.0 + 0.45 * crest;                                              // thin on a crest and light through it, deep in a trough
		col += (col * 0.8 + 0.012) * smoothstep(0.84, 1.0, length(at) / radius);   // and thin where it climbs the wall
	}
	ALBEDO = col;
}
