shader_type spatial;
render_mode cull_disabled;   // seen from the driver's seat too (car_cockpit.gd)
// The keeper's car glass (Windshield, RearGlass). Snow: `snow_map` is car_parts.gd's simulated depth on the pane (one
// float per 5 mm cell; flakes land, the blades scrape what they sweep and push a little of it ahead to the fans' edges).
// It is drawn as soft, irregular patches: where the snow lies depends on the depth and a few centimetre-scale shapes, so
// a light dusting is scattered clumps that grow and join as it builds, never a glitter of single flakes. Thin snow is
// milky and lets the road through; only the pushed-up edges get near opaque. No sparkle, no water.
// Godot's glTF import puts UV.y = 0 at the top of the pane, as the map's rows run.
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

// The depth map through a cubic B-spline (four bilinear taps): round, soft contours, never the 5 mm cells' steps, so a
// scraped edge is a clean curve along the blade's path.
float depth_smooth(vec2 uv) {
	vec2 ts = vec2(textureSize(snow_map, 0));
	vec2 st = uv * ts - 0.5;
	vec2 i = floor(st);
	vec2 f = st - i;
	vec2 f2 = f * f, f3 = f2 * f;
	vec2 w0 = (-f3 + 3.0 * f2 - 3.0 * f + 1.0) / 6.0;
	vec2 w1 = (3.0 * f3 - 6.0 * f2 + 4.0) / 6.0;
	vec2 w2 = (-3.0 * f3 + 3.0 * f2 + 3.0 * f + 1.0) / 6.0;
	vec2 w3 = f3 / 6.0;
	vec2 s0 = w0 + w1, s1 = w2 + w3;
	vec2 p0 = (i - 0.5 + w1 / s0) / ts, p1 = (i + 1.5 + w3 / s1) / ts;
	return s0.y * (s0.x * texture(snow_map, p0).r + s1.x * texture(snow_map, vec2(p1.x, p0.y)).r)
		+ s1.y * (s0.x * texture(snow_map, vec2(p0.x, p1.y)).r + s1.x * texture(snow_map, p1).r);
}

void fragment() {
	vec2 m = vec2(UV.x, 1.0 - UV.y) * size;
	vec2 px = 1.0 / vec2(textureSize(snow_map, 0));
	float d = depth_smooth(UV);
	// the shapes snow settles in: clumps from a few millimetres to a few centimetres, warped so they never look like a grid
	vec2 w = m + (vec2(noise(m * 18.0), noise(m * 18.0 + 5.2)) - 0.5) * 0.03;
	float s = noise(w * 40.0) * 0.45 + noise(w * 95.0) * 0.3 + noise(w * 230.0) * 0.25;
	// a clump where the depth beats its shape's threshold: 0.1 deep is scattered small clumps, 0.4 most of the glass, 0.6
	// all of it. Each clump has a soft, thin edge and a denser middle, as snow piles on a flake that stuck first
	float k = d * 1.5 - (1.0 - s);
	float cover = smoothstep(-0.07, 0.09, k);
	float body = smoothstep(0.0, 0.4, k);
	// how thick the snow is where it lies: drives how milky or solid it looks
	float thick = clamp(body * 0.6 + (d - 0.2) * 0.6, 0.0, 1.0);
	float ridge = smoothstep(0.75, 1.3, d);              // pushed-up snow at the fans' edges and the foot of the glass

	// lumps for the outside: the slope of the smoothed map, in the pane's tangent space (u right, v up)
	float dxs = depth_smooth(UV + vec2(px.x, 0.0)) - depth_smooth(UV - vec2(px.x, 0.0));
	float dys = depth_smooth(UV - vec2(0.0, px.y)) - depth_smooth(UV + vec2(0.0, px.y));
	vec3 bump = normalize(vec3(-dxs * 2.0 + (s - 0.5) * 0.3 * cover, -dys * 2.0 + (noise(w * 45.0 + 9.1) - 0.5) * 0.3 * cover, 1.0));

	// frost: feathers in from the frame, thickest in the corners, never far into the view
	float edge = min(min(m.x, size.x - m.x), min(m.y, size.y - m.y));
	float corner = length(max(vec2(0.12) - min(m, size - m), vec2(0.0)));
	float fn = noise(m * 31.0) * 0.55 + noise(m * 67.0) * 0.3 + noise(m * 140.0) * 0.15;
	float reach_f = frost * (0.07 + 0.6 * corner) * (0.55 + 0.9 * fn);
	float fr = smoothstep(reach_f, reach_f * 0.35, edge) * frost * (0.55 + 0.45 * fn) * (1.0 - cover);
	vec3 frost_col = vec3(0.86, 0.91, 0.97);

	if (!FRONT_FACING) {
		// the cabin side: snow pressed on the glass with the night behind it, a cool milky white that glows faintly; thin
		// snow lets the road show through, thick snow is greyer where less light gets through; breath mists the foot
		float clear_r = (1.0 - mist) * 1.3;
		float fog = mist * smoothstep(clear_r - 0.25, clear_r + 0.1, length(m - vec2(size.x * 0.5, -0.1))) * (0.75 + 0.25 * noise(m * 5.0));
		vec3 snow = mix(vec3(0.8, 0.85, 0.92), vec3(0.88, 0.9, 0.94), thick) * (1.0 - 0.12 * ridge);
		vec3 col = mix(glass, snow, cover);
		col = mix(col, vec3(0.8, 0.83, 0.86), fog);
		col = mix(col, frost_col, fr);
		ALBEDO = col * mix(1.0, 0.6, cover);   // less of the warm dash light on it, more of its own cool glow
		BACKLIGHT = vec3(0.3) * max(max(cover * (1.0 - thick * 0.5), fog), fr);
		EMISSION = col * 0.42 * max(cover * (1.0 - ridge * 0.25), fr);
		ROUGHNESS = mix(0.04, 0.9, max(max(cover, fog), fr));
		SPECULAR = 0.35;
		float a_snow = cover * mix(0.3, 0.72, thick) + ridge * 0.06;   // never solid: the road shows through even a blizzard's layer
		ALPHA = clamp(0.06 + a_snow + fog * 0.22 + fr * 0.3, 0.0, 1.0);
	} else {
		// outside: soft white snow, lumpy where it is thick; thin it looks grey-blue with the glass behind it
		vec3 snow = mix(vec3(0.8, 0.85, 0.92), vec3(0.95, 0.96, 0.99), thick);
		ALBEDO = mix(mix(glass, snow, cover), frost_col, fr);
		NORMAL_MAP = mix(vec3(0.5, 0.5, 1.0), bump * 0.5 + 0.5, cover);
		ROUGHNESS = mix(0.05, 0.8, max(cover, fr));
		SPECULAR = mix(0.6, 0.3, cover);
		ALPHA = mix(0.62, 1.0, max(cover * (0.6 + 0.4 * thick), fr * 0.8));   // the bare glass is as see-through as the model's CarGlass
	}
	METALLIC = 0.0;
}
