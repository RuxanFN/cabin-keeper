shader_type spatial;
render_mode cull_disabled;
// Bits of glass, flakes of paint and lumps of snow thrown off in a crash (crash_fx.gd): each tumbles about an axis of its own, by the
// particle's angle (INSTANCE_CUSTOM.x), which the stock material only turns on billboards.

uniform vec4 tint : source_color = vec4(0.8, 0.93, 0.93, 0.6);
uniform float rough = 0.06;
uniform float gloss = 0.9;
uniform float glow = 0.0;    // snow lets light through

float hash(float n) { return fract(sin(n * 91.345) * 47453.5453); }

void vertex() {
	float id = float(INSTANCE_ID);
	vec3 ax = normalize(vec3(hash(id + 1.0), hash(id + 2.0), hash(id + 3.0)) - 0.4999);
	float a = INSTANCE_CUSTOM.x + id;
	float s = sin(a), c = cos(a);
	VERTEX = VERTEX * c + cross(ax, VERTEX) * s + ax * dot(ax, VERTEX) * (1.0 - c);
	NORMAL = NORMAL * c + cross(ax, NORMAL) * s + ax * dot(ax, NORMAL) * (1.0 - c);
}

void fragment() {
	ALBEDO = tint.rgb;
	ROUGHNESS = rough;
	SPECULAR = gloss;
	EMISSION = tint.rgb * glow;
	ALPHA = tint.a;
}
