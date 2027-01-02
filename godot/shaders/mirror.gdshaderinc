// Cheap reflections worked out in the shader, with no probe and no extra pass: the sky, a dark line of banks or houses low in it,
// and the lamps and lit windows near by as glints (scripts/reflections.gd hands their places over). Used by the running water
// (falls_water, town_water), the shop windows (shop_glass) and the damp spots under the lamps (road_patch). Before including:
// declare `global uniform vec4 ck_fog` (the horizon's colour) and `global uniform vec4 ck_alpen` (where the sun is), and include
// water.gdshaderinc (wq_noise).
// On the Low preset (ck_cheap) the lamps are left out.
global uniform float ck_cheap;
const int GLINTS = 16;
uniform int glints = 0;
uniform vec4 glint_at[GLINTS];   // xyz in the world, w how bright

// What the world shows in direction r (the mirrored view).
vec3 mirror_sky(vec3 r) {
	float light = dot(ck_fog.rgb, vec3(0.3, 0.59, 0.11));
	float dusk = smoothstep(0.0, 0.3, (ck_fog.r - ck_fog.b) / max(light, 0.0001));   // the haze is tan then, the sky over it is not: mirrored alone it made the water muddy
	vec3 hor = mix(ck_fog.rgb, light * vec3(0.86, 0.96, 1.22), dusk * 0.75);
	vec3 sky = mix(hor, mix(ck_fog.rgb * vec3(0.55, 0.70, 1.0), light * vec3(0.44, 0.64, 1.15), dusk), sqrt(clamp(r.y, 0.0, 1.0)));
	float ridge = 0.16 + 0.22 * wq_noise(r.xz / (length(r.xz) + 0.001) * 7.0).x;   // roofs, pines and banks against the sky
	vec3 bank = mix(hor * vec3(0.16, 0.20, 0.26), hor * 0.55, 1.0 - smoothstep(0.0, 0.05, r.y));   // snow at its foot
	return mix(bank, sky, smoothstep(ridge - 0.05, ridge + 0.05, r.y));
}

// The lamps and lit windows seen in a mirror at p, drawn out up and down as on water. Nothing while the sun is up.
// `sharp`: how tight a glint is, across and up. Across is the turn between the two, so a glint runs out towards you as a streak.
vec3 mirror_lamps(vec3 p, vec3 r, vec2 sharp) {
	float on = 1.0 - smoothstep(0.08, 0.17, ck_alpen.y);   // lamp.gd ON_BELOW
	if (on <= 0.0 || ck_cheap > 0.5) {
		return vec3(0.0);
	}
	float sum = 0.0;
	for (int i = 0; i < glints; i++) {
		vec3 to = glint_at[i].xyz - p;
		float far = length(to);
		to /= far;
		float across = r.x * to.z - r.z * to.x;
		float up = r.y - to.y;
		float e = (across * across + max(-dot(r.xz, to.xz), 0.0)) * sharp.x + up * up * sharp.y;
		if (e < 6.0) {
			sum += exp(-e) * glint_at[i].w / (1.0 + far * far * 0.004);
		}
	}
	return vec3(0.85, 0.44, 0.15) * sum * on;
}

// What a wet or glassy surface at p gives back to an eye along v (towards it), with normal n, all in the world.
vec3 mirror_at(vec3 p, vec3 v, vec3 n) {
	vec3 r = reflect(-v, n);
	r.y = abs(r.y);
	float f = pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 4.0);
	return mirror_sky(r) * mix(0.10, 0.75, f) + mirror_lamps(p, r, vec2(520.0, 38.0)) * mix(0.9, 1.6, f);
}
