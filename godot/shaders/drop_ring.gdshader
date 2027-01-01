shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
// Under the marshmallow in your fingers (cocoa_mug.gd): a small dashed ring over the mug, gold when letting go now would land it.
uniform float lit = 0.0;
uniform float show = 0.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float w = fwidth(r);
	float ring = smoothstep(0.70 - w, 0.70, r) * (1.0 - smoothstep(0.88, 0.88 + w, r));
	float dash = max(step(0.40, fract(atan(p.y, p.x) * 1.2732 + TIME * 0.15)), lit);
	ALBEDO = mix(vec3(1.0, 0.95, 0.85), vec3(1.0, 0.72, 0.16), lit);
	ALPHA = ring * dash * show * mix(0.65, 1.0, lit);
}
