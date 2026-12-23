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
global uniform vec4 snow_lit;                      // x: the windows' glow, y: the open door (SnowLook sets it once a frame)
global uniform mat4 snow_inn_inv;                  // world -> the inn's own coordinates (the windows are in them)
uniform bool use_vertex_color = true;
uniform bool powder = false;                       // the porch and path: 1.0 POWDER_MAP, finer and brighter than the yard's CRUST_MAP
// Trails (SnowTrails, after the 80.lv Frost Kin snow): 0 plain snow, 1 the ground snow anywhere in the world (the yard, the
// road's hillside, banks and lane, the town's ground and drifts: cut out under the ring, trails shaded out to 40 m), 2 the fine
// ring round the keeper (sits on the ground map and really dents), 3 the porch and path snow (the shovelable cells: dents as
// deep as the snow, never through to the boards).
uniform int mode = 0;
uniform float ripple = 1.0;    // how strong the wind's ripples are: the sled run's snow is packed
uniform bool dense = false;   // mode 1 on a fine mesh (the village lane's): its vertices follow the trails past the ring too
uniform bool wear = false;    // the drive's snow running out onto the road (Look_drivejoin): worn away in patches, see fragment
global uniform sampler2DArray snow_trail;   // 16 chunks of 256x256: r = tile id + .5 + depth, g = the snow clock when pressed
global uniform vec4 snow_trail_info;        // tile metres, snow clock now, fill seconds, texels per tile side
global uniform sampler2D snow_ground;       // the window round the camera: r = height * mask, g = mask (snow here, rasterised)
global uniform sampler2D snow_ground_col;   // the same window: rgb = the snow's own colour (linear) * mask, a = mask
global uniform vec4 snow_ground_info;       // the window's origin x, z, 1 / width, 1 / depth in metres
global uniform sampler2D snow_noise : filter_nearest, repeat_enable;
global uniform vec4 snow_ring;              // centre x, z, half size, 1 while the ring is out

varying vec3 v_sw;
varying vec3 v_w;
varying vec3 v_col;   // the ring: the colour of the snow it lies on

// The prevailing wind (blowing toward +x a little toward +z, like Snowfall.wind's default): ripples run across it, scoured
// streaks along it, and SnowDress banks the drifts on its lee side.
const vec2 WIND = vec2(0.8, 0.6);

// The noise's random numbers come from a small picture (snow_noise.png, tools/bake_snow_noise.py), one read for a cell's four
// corners: worked out per pixel they were a sixth of the whole frame in fullscreen. It repeats every 256 cells.
// x: the noise, yz: its slope along p, so a bump needs no second and third look beside it
vec3 s_noise_d(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	vec2 u = f * f * (3.0 - 2.0 * f);
	vec2 du = 6.0 * f * (1.0 - f);
	vec4 c = textureGather(snow_noise, (i + 1.0) / 256.0);   // w z the cell's near corners, x y its far ones
	float near = mix(c.w, c.z, u.x);
	float far = mix(c.x, c.y, u.x);
	return vec3(mix(near, far, u.y), du.x * mix(c.z - c.w, c.y - c.x, u.y), du.y * (far - near));
}
float s_noise(vec2 p) {
	return s_noise_d(p).x;
}

// The snow's own relief, in metres-ish: a long low swell, wind ripples across the wind (sharp crests, soft troughs, wavy
// with a domain warp) and, where the wind scoured it (`scour`), sastrugi streaks along it. `fine` fades the small ripples
// out where a pixel is too big to show them, so they never shimmer in the distance.
// Gives its slope along x and z; `rip` is how near a ripple's crest this is.
vec2 s_relief(vec2 xz, float scour, float fine, out float rip) {
	vec2 across = vec2(-WIND.y, WIND.x);
	vec2 wr = vec2(dot(xz, WIND), dot(xz, across));
	vec2 slope = s_noise_d(xz * 0.35).yz * 0.525 + s_noise_d(xz * 0.11 + 3.0).yz * 0.22;
	rip = 0.0;
	if (fine > 0.0) {
		vec3 w = s_noise_d(xz * 0.21 + 5.0) * 2.2;
		vec2 dw = w.yz * 0.21;
		vec3 r = s_noise_d(vec2(wr.x * 1.7 + w.x, wr.y * 0.32));
		vec2 dr = 2.0 * (r.y * (1.7 * WIND + dw) + r.z * 0.32 * across);
		float t = 2.0 * r.x - 1.0;
		rip = 1.0 - abs(t);
		dr *= -clamp(t / max(length(dr) * 0.025, 0.0001), -1.0, 1.0);   // the crest is a crease: rounded over 5 cm
		vec3 st = s_noise_d(vec2(wr.x * 0.22, wr.y * 1.9 + w.x * 0.5));
		vec2 ds = st.y * 0.22 * WIND + st.z * (1.9 * across + 0.5 * dw);
		slope += (2.0 * rip * dr * (0.35 + 0.9 * scour) + ds * 0.8 * scour) * fine;
	}
	return slope;
}

float win_lit(vec3 p, vec3 L, float wall, float c, float hw, float y0, float y1, float along_x, float bars) {
	float pa = along_x > 0.5 ? p.z : p.x;
	float la = along_x > 0.5 ? L.z : L.x;
	float s = (pa - wall) / (pa - la);
	if (s <= 0.0 || s >= 1.0) return 0.0;
	vec3 q = p + (L - p) * s;
	float u = (along_x > 0.5 ? q.x : q.z) - c;
	float d = distance(p, q);
	float soft = 0.08 + d * 0.11;
	float m = smoothstep(hw + soft, hw - soft, abs(u)) * smoothstep(y0 - soft, y0 + soft, q.y) * smoothstep(y1 + soft, y1 - soft, q.y);
	float bw = 0.03 + soft * 0.5;
	m *= mix(1.0, mix(0.3, 1.0, smoothstep(bw * 0.35, bw, abs(u))) * mix(0.3, 1.0, smoothstep(bw * 0.35, bw, abs(q.y - (y0 + y1) * 0.5))), bars);
	vec3 to_l = normalize(L - p);
	return m * to_l.y / (1.0 + d * d * 0.16);
}

vec3 snow_spill(vec3 p) {
	float w = win_lit(p, vec3(-1.7, 2.3, 1.6), 3.1, -1.7, 0.65, 1.0, 2.05, 1.0, 1.0)
		+ win_lit(p, vec3(-2.6, 2.3, 0.3), -4.1, 0.3, 0.65, 1.0, 2.05, 0.0, 1.0)
		+ win_lit(p, vec3(2.6, 2.2, -1.9), 4.1, -1.9, 0.5, 1.1, 1.95, 0.0, 1.0);
	float dr = win_lit(p, vec3(2.0, 1.8, 1.55), 3.08, 2.0, 0.55, 0.0, 2.15, 1.0, 0.0);
	return vec3(1.0, 0.5, 0.2) * (w * snow_lit.x + dr * snow_lit.y * 1.3) * 0.55;   // was 1.9: in Godot's light the pools read as pale patches on the snow
}

// one texel of the trail map, faded by its age: 0 if it was written for another tile (the map wraps over the world)
float trail_texel(vec2 cell, inout float any) {
	float n = snow_trail_info.w;
	vec2 tile = floor(cell / n);
	float id = mod(tile.x, 32.0) + mod(tile.y, 32.0) * 32.0;
	ivec2 c = ivec2(mod(cell, n));
	vec2 v = texelFetch(snow_trail, ivec3(c.x % 256, c.y % 256, c.y / 256 * 4 + c.x / 256), 0).rg;
	float sid = floor(v.r);
	if (abs(sid - id) > 0.5) return 0.0;
	float f = clamp(1.0 - (snow_trail_info.y - v.g) / snow_trail_info.z, 0.0, 1.0);
	any = max(any, max(f, 0.0001));   // how fresh the freshest texel round here is: new snow drifts over the packed look as it fills
	return (v.r - sid - 0.5) * f;
}

// the trail depth at world xz (negative: pressed, positive: the rim), bilinear by hand (the r channel also holds the tile)
float trail_at(vec2 xz, inout float any) {
	vec2 p = xz / snow_trail_info.x * snow_trail_info.w - 0.5;
	vec2 b = floor(p);
	vec2 f = p - b;
	float a = trail_texel(b, any);
	float c = trail_texel(b + vec2(1.0, 0.0), any);
	float d = trail_texel(b + vec2(0.0, 1.0), any);
	float e = trail_texel(b + vec2(1.0), any);
	return mix(mix(a, c, f.x), mix(d, e, f.x), f.y);
}

vec4 ground_raw(vec2 xz) {
	vec2 uv = (xz - snow_ground_info.xy) * snow_ground_info.zw;
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) return vec4(0.0);
	return texture(snow_ground, uv);
}

vec4 ground_col(vec2 xz) {
	vec2 uv = (xz - snow_ground_info.xy) * snow_ground_info.zw;
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) return vec4(0.0);
	return texture(snow_ground_col, uv);
}

float ground_h(vec2 xz) {
	vec4 g = ground_raw(xz);
	return g.x / max(g.y, 0.001);
}

// the same for the ring's vertices, which reach a little past the snow: there, the height of the nearest snow. They read
// 0 and hung down to it, so along a road that climbs the edge tore open and showed the valley under the world
float ground_near(vec2 xz) {
	vec4 g = ground_raw(xz);
	if (g.y > 0.1) return g.x / g.y;
	vec2 sum = vec2(0.0);
	for (int i = 0; i < 8; i++) {
		float a = float(i) * 0.7853982;
		sum += ground_raw(xz + vec2(cos(a), sin(a)) * 0.3).xy;
	}
	return sum.y > 0.05 ? sum.x / sum.y : 0.0;
}

float ring_d(vec2 xz) {
	vec2 d = abs(xz - snow_ring.xy);
	return max(d.x, d.y);
}

void vertex() {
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
	} else if (mode == 2) {   // the ring: ground height, the trail's dents, and an edge that dips under the terrain
		float any = 0.0;
		vec4 gc = ground_col(wp.xz);
		v_col = gc.rgb / max(gc.a, 0.001);
		float lift = 0.012 * (1.0 - smoothstep(0.75, 1.0, ground_raw(wp.xz).y));   // where the snow beside it did not sink
		float y = ground_near(wp.xz) + trail_at(wp.xz, any) + lift - 0.55 * smoothstep(snow_ring.z - 0.8, snow_ring.z - 0.1, ring_d(wp.xz));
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
	vec2 xz = v_sw.xz;
	float n1 = s_noise(xz * 0.06 + 11.0);
	float n2 = s_noise(xz * 0.15 - 4.0);
	float n3 = s_noise(xz * 0.42 + 2.0);
	vec3 gn = s_noise_d(xz * 3.1 + 7.0) * vec3(0.5, 1.55, 1.55) + s_noise_d(xz * 7.3 - 2.0) * vec3(0.5, 3.65, 3.65);   // and its slope
	float grain = gn.x;
	// 1.0's snow textures (snowTextures): sRGB .9-1 crust tinted (.97, .985, 1), or .93-1 powder; in linear light about .85
	vec3 tex = powder ? vec3(0.93 + grain * 0.07) : (0.9 + grain * 0.1) * vec3(0.97, 0.985, 1.0);
	tex = pow((tex + 0.055) / 1.055, vec3(2.4));
	vec3 tint = mix(vec3(0.95, 0.97, 1.0), vec3(0.99, 0.955, 1.0), smoothstep(0.4, 0.8, n1));   // cool blue into a little lavender
	tint = mix(tint, vec3(0.955, 0.96, 0.965), smoothstep(0.55, 0.85, n2) * 0.55);              // and grey in places
	vec3 bc = mode == 2 ? v_col : base_color.rgb;
	if (wear) {   // the drive's own colour carries on out, easing into this snow's over a few metres
		vec4 dc = ground_col(v_w.xz + vec2(snow_inn_inv[0].z, snow_inn_inv[2].z) * (51.2 - v_sw.z));
		if (dc.a > 0.5) bc = mix(dc.rgb / dc.a, bc, smoothstep(52.0, 56.0, v_sw.z));
	}
	// max: MSAA extrapolates COLOR below 0 on sliver edges, pow() then gives NaN and the glow smears it into a white blob
	// the porch/path cells' vertex colours are sRGB like base_color; raw, they came out far whiter than the yard beside them
	vec3 vc = use_vertex_color ? pow((max(COLOR.rgb, vec3(0.0)) + 0.055) / 1.055, vec3(2.4)) : vec3(1.0);
	vec3 alb = bc * vc * tint * (0.985 + n3 * 0.03) * tex;
	if (wear) {   // the mesh ends in a row of spikes: stop short of them, sooner in the two wheel tracks, along a soft ragged edge
		float lat = abs(v_sw.x - 3.0) - 1.35;   // inn space: the road starts at x 3, z 52
		float past = v_sw.z - 52.0 - (6.2 - 1.6 * exp(-lat * lat / 0.6));
		float edge = s_noise(v_sw.xz * 0.9 + 4.0) * 0.6 + s_noise(v_sw.xz * 2.6) * 0.3 + s_noise(v_sw.xz * 8.0) * 0.1;
		edge -= (past + 2.4) / 2.4;
		if (edge < 0.0) discard;
		alb *= mix(vec3(0.3, 0.33, 0.38), vec3(1.0), smoothstep(0.0, 0.2, edge));   // wet and grey where it thins out to the road
	}
	bool cabin = abs(v_sw.x) < 4.3 && v_sw.z > -3.3 && v_sw.z < 5.1;
	// the ground snow is cut out under the ring, out of the way of the dents, but only at the pixels the ring covers (its two
	// cuts below), so by a bare road, a deck or the porch it stays. It used to sink there, and one corner of a big triangle
	// going down took the rest below the asphalt: dark holes at the lane's end that came and went (Christian, 2026-12-21)
	// and never where it lies under the ring: that is hidden anyway, but along a road the ring stops in the air over the bank's
	// lip, and looking in under it you saw the valley through the cut
	if (mode == 1 && snow_ring.w > 0.5 && !cabin && ring_d(v_w.xz) < snow_ring.z - 0.9 && ground_raw(v_w.xz).y > 0.75) {
		float a0 = 0.0;
		if (v_w.y > ground_h(v_w.xz) + trail_at(v_w.xz, a0) - 0.01) discard;
	}
	if (mode == 2 && ground_raw(v_w.xz).y < 0.5) discard;   // no ground snow here (bare, or not rasterised yet)
	// not under the cabin (it showed through the floorboards) or the porch deck (z to 5.2): cut here, under them, so the
	// yard round them has no seam; a hole in the ground map left a raised strip and a dark trench along the deck
	if (mode == 2 && cabin) discard;
	// trails: pressed snow a little darker and bluer and smoother, the rim a touch brighter, the normal bent along the
	// dent; two layers of noise shift the read so the edges look ragged, not like a stamp
	float pressed = 0.0;
	vec3 tg = vec3(0.0);
	if (mode > 0) {
		float far = 1.0 - smoothstep(30.0, 40.0, distance(v_w, CAMERA_POSITION_WORLD));
		if (far > 0.0) {
			vec2 rx = v_w.xz + (vec2(s_noise(v_w.xz * 7.0), s_noise(v_w.xz * 7.0 + 19.0)) - 0.5) * 0.035
				+ (vec2(s_noise(v_w.xz * 23.0 + 3.0), s_noise(v_w.xz * 23.0 - 8.0)) - 0.5) * 0.012;
			float any = 0.0;
			float td = trail_at(rx, any);
			if (wear && td * far + (s_noise(v_w.xz * 11.0) - 0.5) * 0.045 < mix(-0.095, -0.05, smoothstep(52.0, 55.5, v_sw.z))) discard;   // thinner and thinner: a tyre or a heel goes through to the road
			if (any > 0.0) {
				float e = 0.025;
				float tx = trail_at(rx + vec2(e, 0.0), any) - td;
				float tz = trail_at(rx + vec2(0.0, e), any) - td;
				tg = vec3(-tx / e, 0.0, -tz / e) * far;
				pressed = smoothstep(0.0, 0.03, -td) * far * smoothstep(0.0, 0.3, any);   // filling in: fresh snow over the packed bottom, only near the end
				// a deep hole's steep walls are broken powder, not packed: only its floor is
				pressed *= 1.0 - smoothstep(0.6, 2.0, length(tg)) * smoothstep(0.06, 0.12, -td);
				alb = mix(alb, alb * vec3(0.8, 0.87, 1.0), pressed * 0.75) * (1.0 + smoothstep(0.0, 0.01, td) * 0.04 * far);
				// contact shade: the dent's steep side walls (a big slope tg) sit in their own shadow, a little darker and bluer; matte, no specular
				float wall = smoothstep(0.2, 1.0, length(tg)) * smoothstep(-0.002, -0.012, td);
				alb *= mix(vec3(1.0), vec3(0.8, 0.86, 0.97), wall * 0.7);
			}
		}
	}
	// wind: scoured fields (bigger relief, a little greyer-blue, crests whiter) next to soft deep powder
	float fw = length(fwidth(v_w.xz));
	float fine = 1.0 - smoothstep(0.04, 0.16, fw);
	float scour = smoothstep(0.42, 0.72, s_noise(xz * 0.045 + vec2(31.0, -7.0)));
	float crest;
	vec2 relief = s_relief(xz, scour, fine, crest) * ripple;
	alb *= mix(vec3(1.0), vec3(0.93, 0.95, 0.99), scour * 0.8);
	alb *= 1.0 + (crest * crest - 0.35) * (0.04 + 0.08 * scour) * fine * (1.0 - pressed);
	// grain as a bump too: crusty powder, not paint (fades sooner than the ripples, it is finer)
	float gfine = 1.0 - smoothstep(0.012, 0.05, fw);
	ALBEDO = alb;
	ROUGHNESS = mix(1.0, 0.5, pressed);
	// the relief into the normal: the trails' own slope, the wind's ripples and the grain (packed trails are smooth)
	float smooth_t = 1.0 - pressed * 0.8;
	vec2 sl = -(relief * 0.12 + gn.yz * 0.022 * gfine) * smooth_t;
	vec3 g = vec3(sl.x, 0.0, sl.y);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(g + tg, 0.0)).xyz);
	float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	EMISSION = vec3(0.00334, 0.00605, 0.016) + alb * (snow_spill(v_sw) + vec3(0.012, 0.017, 0.034) * (0.55 + 0.45 * up));   // emissive 0x0B1222, then the spill and sky bounce 1.0 adds to indirectDiffuse
}

void light() {
	float nl = dot(NORMAL, LIGHT);
	float wrap = clamp((nl + 0.3) / 1.3, 0.0, 1.0);   // the terminator sinks into the snow
	float core = clamp(nl, 0.0, 1.0);
	vec3 into = mix(vec3(0.6, 0.76, 1.0), vec3(1.02, 1.0, 0.97), core);   // where it only wraps, the light comes back cold blue; full on, a hair warm
	DIFFUSE_LIGHT += wrap * 0.82 * into * ATTENUATION * LIGHT_COLOR / PI;   // the wrap adds light at grazing angles: keep the moonlit yard as dim as 1.0
}
