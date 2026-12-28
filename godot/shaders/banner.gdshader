shader_type spatial;
// The cloth banners the little planes tow (ad_plane.gd). One mesh runs back along -Z from the plane: it swings after the plane's own rise and fall,
// ripples more the farther back, and small folds run down it in the shading. clay_banners.glb is painted in keys (build_banners.py), dyed here:
// grey the cloth, red the trim, green the bulbs along the hems. `keyed` 0: the round patches, in their own colours.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform vec3 cloth : source_color = vec3(1.0);
uniform vec3 trim : source_color = vec3(0.7, 0.1, 0.1);
uniform float keyed = 1.0;
uniform float clock = 0.0;       // s
uniform float lit = 0.4;         // from below it is all shade against a bright sky: its colours show a little by themselves
uniform float glow = 0.0;        // the bulbs, 0 by day to 1 after dark
varying float back;
varying float side;
varying vec3 along;

float bob(float t) { return 1.6 * sin(t * 0.55); }   // AdPlane.bob

void vertex() {
	back = max(0.0, -VERTEX.z);
	side = NORMAL.x;
	float loose = smoothstep(6.0, 40.0, back);
	VERTEX.y += (bob(clock - back / 26.0) - bob(clock)) * smoothstep(3.0, 14.0, back) + sin(clock * 2.6 - back * 0.22) * 0.35 * loose - loose * 1.2;
	VERTEX.x += sin(clock * 1.9 - back * 0.15) * 0.45 * loose + sin(clock * 4.3 - back * 0.55) * 0.10 * loose;
	along = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 1.0, 0.0)).xyz;
}

void fragment() {
	vec3 c = texture(albedo_tex, UV).rgb;
	vec3 t = texture(normal_tex, UV).xyz * 2.0 - 1.0;
	t.z = sqrt(max(0.0, 1.0 - dot(t.xy, t.xy)));
	vec3 n = TANGENT * t.x + BINORMAL * t.y + NORMAL * t.z;
	float fold = 0.30 * cos(back * 1.25 - clock * 4.6) + 0.18 * cos(back * 2.3 - clock * 6.1 + UV.y);
	NORMAL = normalize(n + along * fold * side * smoothstep(8.0, 24.0, back));
	float bulb = 0.0;
	if (keyed > 0.5) {
		float top = max(c.r, max(c.g, c.b));
		float hue = (top - min(c.r, min(c.g, c.b))) / max(top, 0.001);
		bulb = c.g > c.r * 1.3 ? hue : 0.0;
		vec3 dyed = mix(cloth * top, trim * top, c.r > c.g ? hue : 0.0);
		// the pole, the cords and the bulbs' caps keep their own browns: neither grey nor a pure key
		float own = smoothstep(0.08, 0.25, hue) * (1.0 - smoothstep(0.90, 0.97, hue)) * step(0.02, c.b);
		c = mix(mix(dyed, c, own), vec3(1.0, 0.72, 0.30), bulb);
	}
	ALBEDO = c;
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
	EMISSION = c * lit + vec3(1.0, 0.62, 0.24) * bulb * (0.25 + 3.2 * glow) + c * vec3(1.0, 0.70, 0.42) * 0.22 * glow;
}
