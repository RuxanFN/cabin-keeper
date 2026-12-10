shader_type spatial;
// The snow lying on the keeper's car (build_car.py's Snow and HoodSnow, material 'Snow'), brushed off where the keeper's
// snow brush has been (car_brush.gd). `brushed` is a top-down map in car-local x/z over BOX: 1 where it is still deep,
// 0 swept to the paint. The edge of a swept patch is ragged and a few crumbs stay behind.
uniform vec3 albedo : source_color = vec3(0.93, 0.95, 0.98);
uniform float roughness = 0.85;
uniform sampler2D brushed : filter_linear, repeat_disable;
uniform vec4 box = vec4(-1.0, -2.3, 2.0, 4.6);   // x0, z0, width, depth (car-local metres)
uniform mat4 to_car;                             // the mesh's own space to the car's, at rest (the hood shut)

varying vec3 cpos;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	cpos = (to_car * vec4(VERTEX, 1.0)).xyz;
	vec2 uv = (cpos.xz - box.xy) / box.zw;
	float k = textureLod(brushed, uv, 0.0).r;
	VERTEX.y -= (1.0 - k) * 0.02;   // what is left settles flatter
}

void fragment() {
	vec2 uv = (cpos.xz - box.xy) / box.zw;
	float k = texture(brushed, uv).r;
	float n = noise(cpos.xz * 38.0) * 0.6 + noise(cpos.xz * 9.0) * 0.4;
	// crumbs only where it was swept, on 3 cm cells (finer cells and a per-texel sparkle shimmered like glitter)
	float crumb = step(0.95, hash(floor(cpos.xz * 32.0))) * 0.6 * step(k, 0.6);
	if (k + (n - 0.5) * 0.35 + crumb < 0.42) discard;
	ALBEDO = albedo * (0.94 + 0.06 * n);
	ROUGHNESS = max(roughness, 0.9);
	SPECULAR = 0.25;
	EMISSION = vec3(0.04, 0.05, 0.07);
}
