shader_type spatial;
// The flame in the storm lantern (LanternFlameMesh, Hands.glow_lantern): a real shape, not a card. It stands on the wick at `foot`, sways and
// stretches, more the nearer its tip. The bands of colour are the hearth fire's (flame.gdshader). UV.y runs from its foot to its tip.
render_mode unshaded, cull_back, shadows_disabled;
uniform float phase = 0.0;   // each lantern burns in its own time
uniform vec3 foot = vec3(0.0, 0.074, 0.0);   // the wick's top, in the model
uniform float size = 1.0;

void vertex() {
	float h = UV.y;
	float t = TIME + phase;
	float gust = 0.6 + 0.4 * sin(t * 0.9) * sin(t * 0.37 + 1.0);   // calm, then restless
	VERTEX.xz = foot.xz + (VERTEX.xz - foot.xz) * (1.0 + 0.16 * sin(h * 8.0 - t * 9.0) * h * (1.0 - h) * 3.0 * gust);
	VERTEX.y = foot.y + (VERTEX.y - foot.y) * (1.0 + gust * (0.11 * sin(t * 7.3) + 0.06 * sin(t * 12.7 + 2.0)));
	VERTEX.x += size * h * h * 0.0056 * gust * (sin(t * 4.3 - h * 2.0) + 0.5 * sin(t * 9.7 - h * 3.0));
	VERTEX.z += size * h * h * 0.0044 * gust * (sin(t * 3.7 - h * 2.0 + 1.3) + 0.5 * sin(t * 8.9 - h * 3.0));
}

void fragment() {
	float h = UV.y;
	float face = clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	float heat = face * 1.15 - h * 0.74 - smoothstep(0.16, 0.0, h) * 0.45;
	vec3 c = mix(vec3(1.15, 0.20, 0.015), vec3(1.6, 0.56, 0.06), smoothstep(0.05, 0.50, heat));
	c = mix(c, vec3(1.75, 1.02, 0.27), smoothstep(0.55, 0.95, heat));
	ALBEDO = mix(c, vec3(0.42, 0.24, 0.50), smoothstep(0.10, 0.0, h) * 0.55);   // blue where it leaves the wick
}
