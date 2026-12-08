shader_type spatial;
render_mode cull_disabled;   // seen from the driver's seat too (car_cockpit.gd)
// The keeper's car glass (Windshield, RearGlass). Snow: `snow_map` is car_parts.gd's simulated depth on the pane (one
// float per 5 mm cell; flakes land, the blades scrape it and push ridges), drawn here with soft clumpy edges, lumps lit
// from the map's own slope, and sparkle. Godot's glTF import puts UV.y = 0 at the top of the pane, as the map's rows run.
// Frost creeps in from the frame and breath mists the inside (car_cockpit.gd); both are cleared by the heater.

uniform vec3 glass : source_color = vec3(0.118, 0.165, 0.2);
uniform sampler2D snow_map : filter_linear, repeat_disable;
uniform vec2 size = vec2(1.28, 0.58);   // the pane in metres (u, v)
uniform float frost = 0.0;          // feathery frost from the edges, 0..1
uniform float mist = 0.0;           // breath on the inside, cleared from the defroster vents up, 0..1

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float depth_at(vec2 uv) { return texture(snow_map, uv).r; }

void fragment() {
	float vu = 1.0 - UV.y;
	vec2 m = vec2(UV.x, vu) * size;
	vec2 px = 1.0 / vec2(textureSize(snow_map, 0));
	// a soft five-tap sample: the 5 mm cells never show as steps along a scraped edge
	float d = depth_at(UV) * 0.4 + (depth_at(UV + vec2(px.x, 0.0)) + depth_at(UV - vec2(px.x, 0.0))
		+ depth_at(UV + vec2(0.0, px.y)) + depth_at(UV - vec2(0.0, px.y))) * 0.15;
	// a little grain so cell edges never show: flakes clump, the edge of a scraped band is ragged
	float n = noise(m * 260.0) * 0.45 + noise(m * 90.0) * 0.4 + noise(m * 30.0) * 0.15;
	float dn = d + (n - 0.5) * 0.14;
	// thin snow is single round flakes, drawn here (the 5 mm map cells would show as squares): one jittered flake per
	// 4 mm cell, there with a chance that grows with the depth, a soft round dot 0.8-2 mm across
	vec2 fc = m / 0.004;
	vec2 fi = floor(fc);
	float flakes = 0.0;
	for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
		vec2 c = fi + vec2(float(i), float(j));
		float h = hash(c);
		vec2 at = c + 0.5 + (vec2(hash(c + 17.3), hash(c + 41.9)) - 0.5) * 0.8;
		float r = mix(0.2, 0.5, hash(c + 7.1));
		float there = step(h, clamp(d * 3.0, 0.0, 0.9));
		flakes = max(flakes, there * smoothstep(r, r * 0.45, length(fc - at)));
	}
	float layer = smoothstep(0.3, 0.75, dn);           // packed snow, no longer single flakes
	float cover = max(layer, flakes * 0.85);           // where there is any snow
	float thick = smoothstep(0.5, 1.4, dn);            // how heaped it is
	// lumps: the slope of the depth map, in the pane's tangent space (u right, v up)
	float dx = depth_at(UV + vec2(px.x, 0.0)) - depth_at(UV - vec2(px.x, 0.0));
	float dy = depth_at(UV - vec2(0.0, px.y)) - depth_at(UV + vec2(0.0, px.y));
	vec3 bump = normalize(vec3(-dx * 2.2, -dy * 2.2, 1.0));
	// frost: feathers in from the frame, thickest in the corners, never far into the view
	float edge = min(min(m.x, size.x - m.x), min(m.y, size.y - m.y));
	float corner = length(max(vec2(0.12) - min(m, size - m), vec2(0.0)));
	float fn = noise(m * 31.0) * 0.55 + noise(m * 67.0) * 0.3 + noise(m * 140.0) * 0.15;
	float reach = frost * (0.07 + 0.6 * corner) * (0.55 + 0.9 * fn);
	float fr = smoothstep(reach, reach * 0.35, edge) * frost * (0.55 + 0.45 * fn) * (1.0 - cover);
	vec3 frost_col = vec3(0.86, 0.91, 0.97);
	float sparkle = step(0.985, hash(floor(m * 900.0))) * thick;
	if (!FRONT_FACING) {
		// the cabin side: bare glass nearly clear; snow is a dim layer with the light behind it; breath mists the foot
		float clear_r = (1.0 - mist) * 1.3;
		float fog = mist * smoothstep(clear_r - 0.25, clear_r + 0.1, length(m - vec2(size.x * 0.5, -0.1))) * (0.75 + 0.25 * noise(m * 5.0));
		vec3 col = mix(vec3(0.8, 0.84, 0.9), vec3(0.64, 0.68, 0.75), thick);   // thin snow lets more light through
		col = mix(glass, col, cover);
		col = mix(col, vec3(0.8, 0.83, 0.86), fog);
		col = mix(col, frost_col, fr);
		ALBEDO = col;
		BACKLIGHT = vec3(0.35) * max(max(cover * (1.0 - thick * 0.6), fog), fr);
		EMISSION = col * 0.22 * max(cover * (1.0 - thick * 0.4), fr);
		ROUGHNESS = mix(0.04, 0.9, max(max(cover, fog), fr));
		SPECULAR = 0.35;
		ALPHA = clamp(0.07 + cover * (0.6 + 0.4 * thick) + fog * 0.22 + fr * 0.3, 0.0, 1.0);
	} else {
		vec3 col = mix(vec3(0.8, 0.85, 0.92), vec3(0.95, 0.96, 0.99), thick);   // thin and wet looks grey-blue
		ALBEDO = mix(mix(glass, col, cover), frost_col, fr);
		NORMAL_MAP = mix(vec3(0.5, 0.5, 1.0), bump * 0.5 + 0.5, cover);
		ROUGHNESS = mix(0.05, mix(0.55, 0.85, thick) - sparkle * 0.5, max(cover, fr));
		SPECULAR = mix(0.6, 0.35 + sparkle, cover);
		ALPHA = mix(0.62, 1.0, max(cover * (0.75 + 0.25 * thick), fr * 0.8));   // the bare glass is as see-through as the model's CarGlass
	}
	METALLIC = 0.0;
}
