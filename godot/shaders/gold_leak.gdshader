shader_type spatial;
// Gold light round a shut door (scripts/golden_guest.gd): a pool on the floor in front of it, and a bright line up each crack.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec3 gold : source_color = vec3(1.0, 0.70, 0.22);
uniform float power = 0.0;
instance uniform float kind = 0.0;   // 0 the floor, 1 a side, 2 the top

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float a;
	if (kind < 0.5) {   // brightest along the sill (the quad's bottom), fading into the room
		float in_ = 1.0 - UV.y;
		float wide = smoothstep(1.0, 0.45, abs(p.x) / mix(0.78, 1.0, in_));
		a = wide * (exp(-in_ * 4.2) * 0.75 + 0.9 * exp(-in_ * 60.0)) * (1.0 - smoothstep(0.7, 1.0, in_));
		a *= 0.9 + 0.1 * sin(UV.x * 31.0 + TIME * 0.7) * sin(UV.x * 13.0 - TIME * 0.45);
	} else {
		float across = kind < 1.5 ? abs(p.x) : abs(p.y);
		float along = kind < 1.5 ? abs(p.y) : abs(p.x);
		a = (exp(-across * across * 260.0) * 1.1 + exp(-across * across * 14.0) * 0.22 * (1.0 - across)) * smoothstep(1.0, 0.86, along);
	}
	ALBEDO = gold * a * power * 1.6;
}
