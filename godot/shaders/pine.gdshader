shader_type spatial;
// Pine needles (trees.gltf Needles*, Pines.dress): the same flat 1.0 colours, but no two trees alike. Each tree (its
// origin, so it works per MultiMesh instance too) gets its own shade between blue-green and olive, the boughs darken
// toward the trunk and the ground and lighten at the tips, and the light wraps round the needles a little so a crown
// lit from behind still shows its shape. A faint cold glow keeps silhouettes readable at night, like 1.0's emissive.

uniform vec4 albedo : source_color = vec4(0.1, 0.25, 0.15, 1.0);
uniform float height = 5.0;   // the model's crown height, metres before scale
global uniform vec4 ck_alpen;   // sun direction (xyz), for the golden-hour rim
global uniform vec4 ck_wind;   // Snowfall's wind now: x, z in m/s (zero where nothing sets it)

varying vec3 v_tint;
varying float v_shade;

float h1(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453); }

void vertex() {
	vec2 o = MODEL_MATRIX[3].xz;
	float a = h1(o);
	float b = h1(o + 17.7);
	v_tint = mix(vec3(0.86, 1.0, 1.12), vec3(1.14, 1.06, 0.84), a) * (0.82 + b * 0.32);   // blue spruce .. olive fir, light .. dark
	float r = length(VERTEX.xz);
	float y = clamp(VERTEX.y / height, 0.0, 1.0);
	v_shade = mix(0.7, 1.05, y) * mix(0.72, 1.12, smoothstep(0.1, 1.0, r / (1.4 * (1.05 - y * 0.8))));   // inner boughs and the base in shadow
	// the crown leans with the wind and sways in its gusts, each tree on its own beat; the trunk's foot stays put
	vec2 w = ck_wind.xz;
	float ws = length(w);
	if (ws > 0.01) {
		float sway = (0.6 + 0.4 * sin(TIME * (0.9 + a * 0.5) + a * 40.0)) * min(ws, 6.0) * 0.022 + sin(TIME * 2.3 + b * 30.0 + r) * 0.004 * min(ws, 6.0);
		vec3 lean = inverse(mat3(MODEL_MATRIX)) * vec3(w.x / ws, 0.0, w.y / ws);
		VERTEX += lean * sway * y * y * height;
	}
}

void fragment() {
	ALBEDO = albedo.rgb * v_tint * v_shade;
	ROUGHNESS = 0.92;
	SPECULAR = 0.2;
	EMISSION = ALBEDO * vec3(0.04, 0.06, 0.1);
	// golden hour: boughs turned toward the low sun catch a warm rim along their edges, so crowns do not read as black cutouts
	float gold = clamp(1.0 - abs(ck_alpen.y - 0.05) / 0.35, 0.0, 1.0);
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float toward = clamp(dot(wn, normalize(ck_alpen.xyz + vec3(1e-5))) * 0.5 + 0.5, 0.0, 1.0);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	EMISSION += vec3(1.0, 0.5, 0.2) * (fres * 0.5 + 0.1) * toward * toward * gold * 0.18 * v_shade;   // was 0.4: far trees glowed orange (Kevin)
}

void light() {
	float nl = dot(NORMAL, LIGHT);
	float wrap = clamp((nl + 0.45) / 1.45, 0.0, 1.0);
	DIFFUSE_LIGHT += wrap * ATTENUATION * LIGHT_COLOR / PI;
	DIFFUSE_LIGHT += clamp(-nl, 0.0, 1.0) * 0.18 * ATTENUATION * LIGHT_COLOR * vec3(0.6, 1.0, 0.5) / PI;   // light through the needles
}
