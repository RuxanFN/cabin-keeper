// The night fog's colour, shared by the fog quad (fog.gdshader) and the far scenery drawn after it (vista.gdshader), so a range
// melts into exactly the mist in front of it. The shader declares ck_fog, ck_alpen and ck_key (globals, sky.gd).

// 0 fair weather .. 1 a foggy night or a storm
float mist_k(float density) {
	return smoothstep(0.03, 0.1, density);
}

// the haze colour seen along `dir`: the horizon colour, a little more saturated; a cool grey-lilac at golden hour (tinting it
// orange, or a warm glow toward the sun, lit the far trees orange, Kevin 2026-12-11); and the mist catches the moon (or a high
// sun): a soft halo round it and a silvery lift as it thickens, so a foggy night is pale moonlit mist, not the scene going dark
vec3 mist_color(vec3 fog_rgb, float density, vec4 alpen, vec4 key, vec3 dir) {
	float l = dot(fog_rgb, vec3(0.3, 0.55, 0.15));
	vec3 col = mix(vec3(l), fog_rgb, 1.25);   // the plain mix with grey read as mud
	float gold = clamp(1.0 - abs(alpen.y - 0.05) / 0.35, 0.0, 1.0);
	col = mix(col, vec3(l) * vec3(0.86, 0.86, 1.12), gold * 0.85);
	vec3 kd = normalize(key.xyz + vec3(1e-5));
	float sd = max(dot(dir, kd), 0.0);
	float halo = pow(sd, 5.0) * 0.35 + pow(sd, 40.0) * 0.8;
	float up = smoothstep(-0.05, 0.1, kd.y);
	vec3 silver = vec3(0.55, 0.62, 0.8);
	col += silver * key.w * (0.13 * mist_k(density) + halo * mix(0.04, 0.12, mist_k(density))) * up;
	return col;
}
