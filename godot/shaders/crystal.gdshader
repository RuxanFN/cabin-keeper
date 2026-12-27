shader_type spatial;
// Glimmer Hollow's crystals and cut gems (crystal_mine.gd). Vertex colour r: how far up the crystal; it is clearer and brighter toward the tip.
// Opaque: a rim, a false inner facet that slides as you move, and a glow of its own stand in for the glass.
render_mode cull_back;
uniform vec3 tint : source_color = vec3(0.6, 0.38, 0.85);
uniform float glow = 0.5;
instance uniform float lit = 0.0;      // the piece you are aiming at, 0..1
instance uniform vec3 hue : source_color = vec3(1.0);   // times the tint: neighbours differ a little
varying float up;
varying vec3 at;

void vertex() {
	up = COLOR.r;
	at = VERTEX;
}

void fragment() {
	vec3 t = tint * hue;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	vec3 r = reflect(-VIEW, NORMAL);
	float inner = smoothstep(0.35, 0.95, abs(sin(dot(r, vec3(5.0, 3.0, 4.0)) + at.y * 2.0)));   // light caught on a face inside
	vec3 c = mix(t * 0.45, mix(t, vec3(1.0), 0.35), up);
	ALBEDO = c;
	ROUGHNESS = 0.12;
	SPECULAR = 0.8;
	EMISSION = t * glow * (0.15 + 0.55 * up + 0.5 * inner * up + 0.9 * rim) + mix(t, vec3(1.0), 0.6) * lit * (0.25 + 0.5 * rim);
}
