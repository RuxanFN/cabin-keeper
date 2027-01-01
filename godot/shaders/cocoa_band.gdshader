shader_type spatial;
render_mode blend_mix, depth_draw_never, specular_disabled;
// Painted on the inside of the mug while you pour (cocoa_mug.gd): a gold band where to stop, and a dashed line at each end of what is still good.
// Heights are the mug's own, in metres from its foot.
uniform vec2 good = vec2(0.07, 0.08);
uniform vec2 gold = vec2(0.074, 0.078);
uniform float show = 0.0;    // 0 none .. 1
uniform float lit = 0.0;     // 1 while the cocoa stands in the gold
varying vec3 at;
varying vec3 out_;

void vertex() {
	at = VERTEX;
	out_ = NORMAL;
}

void fragment() {
	float r = length(at.xz);
	float inside = step(r, 0.0462) * step(dot(out_.xz, at.xz), 0.0);
	float band = smoothstep(gold.x - 0.0006, gold.x + 0.0006, at.y) * (1.0 - smoothstep(gold.y - 0.0006, gold.y + 0.0006, at.y));
	float dash = step(0.45, fract(atan(at.z, at.x) * 3.5));
	float line = dash * max(1.0 - smoothstep(0.0005, 0.0012, abs(at.y - good.x)), 1.0 - smoothstep(0.0005, 0.0012, abs(at.y - good.y)));
	vec3 col = mix(vec3(0.91, 0.56, 0.10), vec3(1.0, 0.80, 0.30), lit);
	ALBEDO = col;
	EMISSION = col * (0.25 + 0.75 * lit) * band;
	ROUGHNESS = 0.8;
	ALPHA = inside * show * max(band * 0.92, line * 0.7);
}
