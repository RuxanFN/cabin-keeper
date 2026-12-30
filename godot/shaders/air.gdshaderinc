// The fair-weather air over the ground: only from 160 m on and never much, so the valley's far side sits back a little and nothing
// near you greys. Shared by fog.gdshader's quad and the hills in vista.gdshader, which draw after it: with a fog of their own they
// stood behind the inn as a flat pink wall at sunset (Kevin, 2026-12-29). Whoever includes it declares ck_fog and ck_alpen.
// depth: metres in front of the eye. Returns the haze's colour and how much of it.
vec4 fair_air(vec3 wp, float depth) {
	// the haze lies low and thins up the slopes, so the peaks stay crisp above it
	float thin = mix(1.0, exp(-max(wp.y - 3.0, 0.0) * 0.012), 0.8);
	float air = min(1.0 - exp(-pow(max(depth - 160.0, 0.0) / 620.0, 1.4)), 0.22) * thin;
	float gold = clamp(1.0 - abs(ck_alpen.y - 0.05) / 0.35, 0.0, 1.0);
	vec3 col = ck_fog.rgb;
	float l = dot(col, vec3(0.3, 0.55, 0.15));
	col = mix(vec3(l), col, 1.25);   // a little more colour: the plain mix with grey read as mud
	// golden hour: the horizon colour is orange, so the haze takes a cool grey-lilac of the same brightness instead
	// (tinting the orange still lit the far trees orange, Kevin 2026-12-11)
	col = mix(col, vec3(l) * vec3(0.86, 0.86, 1.12), gold * 0.85);
	return vec4(col, air);
}
