shader_type spatial;
// 1.0's snowShader(): the shared look of every snow surface outdoors, so the yard, the porch and the path read as one
// blanket. World-space colour drifts (cool blue, a little lavender, grey in places) far larger than any texture tile,
// a fine grain, warm window light pooling on the snow (snowSpill: follow the ray from this point to the light in the
// room; if it crosses the wall inside the glass and misses the glazing bars the point is lit, blurring with distance),
// and a cool sky bounce in the shade so a hollow is moonlit blue, never black. Matte, with a faint cold glow of its own.
// 2.0 adds what Godot's per-light pass can do: soft wind ripples in the normal, a wrapped terminator so the light seems
// to sink into the snow a little (a cheap stand-in for subsurface) and a cold blue in that wrap. No glints: Kevin wants
// the snow matte, never glittery (2026-12-11).

uniform vec4 base_color : source_color = vec4(1.0);
uniform bool use_vertex_color = true;
// Trails (SnowTrails, after the 80.lv Frost Kin snow): 0 plain snow, 1 the ground snow anywhere in the world (the yard, the
// road's hillside, banks and lane, the town's ground and drifts: cut out under the ring, trails shaded out to 80 m), 2 the fine
// ring round the keeper (sits on the ground map and really dents), 3 the porch and path snow (the shovelable cells: dents as
// deep as the snow, never through to the boards).
uniform int mode = 0;
uniform float ripple = 1.0;    // how strong the wind's ripples are: the sled run's snow is packed
uniform bool dense = false;   // mode 1 on a fine mesh (the village lane's): its vertices follow the trails past the ring too
uniform bool narrow = false;  // mode 1 on a drift the ground map does not hold (SnowTrails.NARROW): never cut out for the ring
uniform float heap = 0.0;      // mode 0: how much of the night's snow has come down on it, 0..1 (Winter); CUSTOM0 is the whole night's rise
uniform bool bank = false;    // the rivers' banks: mode 1 their own mesh, mode 2 the ring over them (they have a finer height map of their own)
uniform bool wear = false;    // the drive's snow running out onto the road (Look_drivejoin): worn away in patches, see fragment

#include "res://shaders/snow_core.gdshaderinc"

varying vec3 v_sw;
varying vec3 v_w;
varying vec3 v_col;   // the ring: the colour of the snow it lies on

// The ring and its apron: ground height, the dents, the bonfire's bowl, and an edge that dips under the terrain
float ring_y(vec2 p) {
	float any = 0.0, mk;
	float lift = 0.012 * (1.0 - smoothstep(0.75, 1.0, ground_raw(p).y));   // where the snow beside it did not sink
	float deep = 1.0 - smoothstep(RING * 1.5, RING * 2.75, ring_d(p));   // flat again by the apron's edge
	return ground_near(p) + trail_at(p, any) * deep + melt_at(p, mk) + lift - 0.55 * smoothstep(snow_ring.z - 0.8, snow_ring.z - 0.1, ring_d(p));
}

void vertex() {
	if (mode == 0) VERTEX += CUSTOM0.xyz * heap;
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (mode == 1) {
		float dy = 0.0;
		if (wear) {   // it starts half a metre back, tucked just under the drive's snow: no step and no gap between the two
			float z = (snow_inn_inv * vec4(wp, 1.0)).z;
			vec3 back = vec3(snow_inn_inv[0].z, 0.0, snow_inn_inv[2].z) * (z < 52.2 ? -0.5 : 0.0);
			dy = z < 52.2 ? -0.02 : -0.014 * (1.0 - smoothstep(52.0, 53.0, z));
			VERTEX += inverse(mat3(MODEL_MATRIX)) * back;
			wp += back;
			NORMAL = normalize(inverse(mat3(MODEL_MATRIX)) * vec3(0.0, 1.0, 0.0));
		}
		if (dense) {   // fine enough to dent by itself, so the trails keep their shape past the ring
			float any = 0.0;
			dy = trail_at(wp.xz, any);
		}
		VERTEX += inverse(mat3(MODEL_MATRIX)) * vec3(0.0, dy, 0.0);
		wp.y += dy;
	} else if (mode == 2 && bank) {
		float any = 0.0;
		v_col = base_color.rgb;
		float y = bank_near(wp.xz) + trail_at(wp.xz, any) - 0.55 * smoothstep(RING - 0.8, RING - 0.1, ring_d(wp.xz));
		VERTEX.y = y - MODEL_MATRIX[3].y;
		wp.y = y;
		float e = 0.125;
		NORMAL = normalize(vec3(bank_near(wp.xz - vec2(e, 0.0)) - bank_near(wp.xz + vec2(e, 0.0)), 2.0 * e,
			bank_near(wp.xz - vec2(0.0, e)) - bank_near(wp.xz + vec2(0.0, e))));
	} else if (mode == 2) {   // the ring: ground height, the trail's dents, and an edge that dips under the terrain
		vec4 gc = ground_col(wp.xz);
		v_col = gc.rgb / max(gc.a, 0.001);
		float y = ring_y(wp.xz);
		vec2 rel = wp.xz - snow_ring.xy;
		if (abs(ring_d(wp.xz) - RING) < 0.01) {   // the ring's edge has a vertex between every two of the apron's: on the line between them, or the sky shows through
			vec2 along = abs(rel.x) > abs(rel.y) ? vec2(0.0, 0.05) : vec2(0.05, 0.0);
			if (abs(mod(rel.x + rel.y + 2.0 * RING + 0.025, 0.1) - 0.075) < 0.02) y = 0.5 * (ring_y(wp.xz - along) + ring_y(wp.xz + along));
		}
		VERTEX.y = y - MODEL_MATRIX[3].y;
		wp.y = y;
		float e = 0.25;
		NORMAL = normalize(vec3(ground_near(wp.xz - vec2(e, 0.0)) - ground_near(wp.xz + vec2(e, 0.0)), 2.0 * e,
			ground_near(wp.xz - vec2(0.0, e)) - ground_near(wp.xz + vec2(0.0, e))));
	} else if (mode == 3 && VERTEX.y > 0.0) {   // VERTEX.y is how deep the snow is on this cell (thin bits are tucked under)
		float any = 0.0;
		float d = max(trail_at(wp.xz, any), -VERTEX.y * 0.85);
		VERTEX.y += d;
		wp.y += d;
	}
	v_w = wp;
	v_sw = (snow_inn_inv * vec4(wp, 1.0)).xyz;
}

void fragment() {
	vec3 bc = mode == 2 ? v_col : base_color.rgb;
	if (wear) {   // the drive's own colour carries on out, easing into this snow's over a few metres
		vec4 dc = ground_col(v_w.xz + vec2(snow_inn_inv[0].z, snow_inn_inv[2].z) * (51.2 - v_sw.z));
		if (dc.a > 0.5) bc = mix(dc.rgb / dc.a, bc, smoothstep(52.0, 56.0, v_sw.z));
	}
	// max: MSAA extrapolates COLOR below 0 on sliver edges, pow() then gives NaN and the glow smears it into a white blob
	// the porch/path cells' vertex colours are sRGB like base_color; raw, they came out far whiter than the yard beside them
	vec3 vc = use_vertex_color ? pow((max(COLOR.rgb, vec3(0.0)) + 0.055) / 1.055, vec3(2.4)) : vec3(1.0);
	bool cabin = abs(v_sw.x) < 4.3 && v_sw.z > -3.3 && v_sw.z < 5.1;
	// the ground snow is cut out under the ring, out of the way of the dents, but only at the pixels the ring covers (its two
	// cuts below), so by a bare road, a deck or the porch it stays. It used to sink there, and one corner of a big triangle
	// going down took the rest below the asphalt: dark holes at the lane's end that came and went (Christian, 2026-12-21)
	// and never where it lies under the ring: that is hidden anyway, but along a road the ring stops in the air over the bank's
	// lip, and looking in under it you saw the valley through the cut
	if (mode == 1 && !narrow && !cabin && under_ring(v_w, 1000.0)) discard;
	if (mode == 1 && bank && snow_ring.w > 0.5 && ring_d(v_w.xz) < RING - 0.9 && bank_in(v_w.xz, 0.3) > 0.99) discard;   // the banks' ring draws it; their rim stays, and overlaps it (pinholes)
	if (mode == 2 && (bank ? bank_in(v_w.xz, 0.17) < 0.9 : ground_raw(v_w.xz).y < 0.5)) discard;   // no ground snow here (bare, or not rasterised yet)
	// not under the cabin (it showed through the floorboards) or the porch deck (z to 5.2): cut here, under them, so the
	// yard round them has no seam; a hole in the ground map left a raised strip and a dark trench along the deck
	if (mode == 2 && cabin) discard;
	float bare = 0.0;   // how near the melted edge round the chimney this is
	if (mode == 0 && snow_lit.z > 0.0 && v_sw.y > 3.0) {   // the roof snow draws back from the warm stack (inn space, ChimneySmoke.CHIMNEY)
		vec2 q = max(abs(v_sw.xz - vec2(0.0, -3.45)) - vec2(0.66, 0.3), 0.0);
		float edge = length(q) + (s_noise(v_sw.xz * 5.0) - 0.5) * 0.16 - 0.24 * snow_lit.z + 0.4 * smoothstep(-3.2, -3.4, v_sw.z);   // not out over the eave: you saw through the snow there
		if (edge < 0.0) discard;
		bare = 1.0 - smoothstep(0.0, 0.14, edge);
	}
	vec3 alb, tilt;
	float pressed, td;
	float expose = clamp(0.5 - (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).x * 1.2, 0.0, 1.0);   // the wind is about +x
	snow_surface(bc * vc, v_w, v_sw, CAMERA_POSITION_WORLD, mode > 0, ripple, expose, alb, tilt, pressed, td);
	if (wear && td + (s_noise(v_w.xz * 11.0) - 0.5) * 0.045 < mix(-0.095, -0.05, smoothstep(52.0, 55.5, v_sw.z))) discard;   // thinner and thinner: a tyre or a heel goes through to the road
	if (wear) {   // the mesh ends in a row of spikes: stop short of them, sooner in the two wheel tracks, along a soft ragged edge
		float lat = abs(v_sw.x - 3.0) - 1.35;   // inn space: the road starts at x 3, z 52
		float past = v_sw.z - 52.0 - (6.2 - 1.6 * exp(-lat * lat / 0.6));
		float edge = s_noise(v_sw.xz * 0.9 + 4.0) * 0.6 + s_noise(v_sw.xz * 2.6) * 0.3 + s_noise(v_sw.xz * 8.0) * 0.1;
		edge -= (past + 2.4) / 2.4;
		if (edge < 0.0) discard;
		alb *= mix(vec3(0.3, 0.33, 0.38), vec3(1.0), smoothstep(0.0, 0.2, edge));   // wet and grey where it thins out to the road
	}
	alb *= mix(vec3(1.0), vec3(0.6, 0.68, 0.8), bare);
	pressed = max(pressed, bare);
	ALBEDO = alb;
	ROUGHNESS = mix(1.0, 0.5, pressed);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(tilt, 0.0)).xyz);
	EMISSION = snow_glow(alb, v_sw, (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y);
}

void light() {
	DIFFUSE_LIGHT += snow_light(dot(NORMAL, LIGHT), ATTENUATION, LIGHT_COLOR);
}
