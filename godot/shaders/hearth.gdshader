shader_type spatial;
// The logs and coals in the hearth (build_cabin_clay.py `firewood`). The cracks in the burnt wood are painted a red nothing else on the map has:
// they are found by it, so one map holds the wood and where it glows.
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D bumps : hint_normal, filter_linear_mipmap_anisotropic;
uniform float glow = 1.0;   // how high the fire is (fire.gd); 0 with it out
varying vec3 at;

float ember(vec3 c) {
	return clamp((c.r - 4.0 * max(c.g, c.b)) * 2.2, 0.0, 1.0);
}

void vertex() {
	at = VERTEX;
}

void fragment() {
	vec3 c = texture(tex, UV).rgb;
	float hot = ember(c);
	float near = ember(textureLod(tex, UV, 4.5).rgb * 1.6);   // the same, blurred: the char beside a crack glows dully with it
	// the draught runs over them: each stretch of wood brightens and dies back in its own time
	float breath = 0.62 + 0.25 * sin(TIME * 1.1 + at.x * 17.0 + at.y * 9.0) + 0.18 * sin(TIME * 2.7 - at.z * 31.0 + at.x * 23.0);
	ALBEDO = mix(c, vec3(0.025, 0.018, 0.016), hot);
	NORMAL_MAP = texture(bumps, UV).rgb;
	ROUGHNESS = 0.93;
	SPECULAR = 0.25;
	vec3 fire = mix(vec3(0.85, 0.07, 0.008), vec3(1.6, 0.48, 0.07), smoothstep(0.35, 1.0, hot * breath * min(glow, 1.3)));
	EMISSION = (fire * hot * 1.7 + vec3(0.55, 0.05, 0.006) * near * 0.5) * breath * glow;
}
