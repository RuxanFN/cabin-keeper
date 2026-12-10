shader_type spatial;
// 1.0's snowShader(): the shared look of every snow surface outdoors, so the yard, the porch and the path read as one
// blanket. World-space colour drifts (cool blue, a little lavender, grey in places) far larger than any texture tile,
// a fine grain, warm window light pooling on the snow (snowSpill: follow the ray from this point to the light in the
// room; if it crosses the wall inside the glass and misses the glazing bars the point is lit, blurring with distance),
// and a cool sky bounce in the shade so a hollow is moonlit blue, never black. Matte, with a faint cold glow of its own.
// 2.0 adds what Godot's per-light pass can do: soft wind ripples in the normal, a wrapped terminator so the light seems
// to sink into the snow a little (a cheap stand-in for subsurface), a cold blue in that wrap, and sparse glints that
// twinkle as the keeper walks (each light makes its own: the moon, the porch lamp, a lantern).

uniform vec4 base_color : source_color = vec4(1.0);
global uniform vec4 snow_lit;                      // x: the windows' glow, y: the open door (SnowLook sets it once a frame)
global uniform mat4 snow_inn_inv;                  // world -> the inn's own coordinates (the windows are in them)
uniform bool use_vertex_color = true;
uniform bool powder = false;                       // the porch and path: 1.0 POWDER_MAP, finer and brighter than the yard's CRUST_MAP
// Trails (SnowTrails, after the 80.lv Frost Kin snow): 0 plain snow, 1 the ground snow anywhere in the world (the yard, the
// road's hillside, banks and lane, the town's ground and drifts: sinks under the ring, trails shaded out to 40 m), 2 the fine
// ring round the keeper (sits on the ground map and really dents), 3 the porch and path snow (the shovelable cells: dents as
// deep as the snow, never through to the boards).
uniform int mode = 0;
uniform bool dense = false;   // mode 1 on a fine mesh (the village lane's): its vertices follow the trails past the ring too
global uniform sampler2DArray snow_trail;   // 16 chunks of 256x256: r = tile id + .5 + depth, g = the snow clock when pressed
global uniform vec4 snow_trail_info;        // tile metres, snow clock now, fill seconds, texels per tile side
global uniform sampler2D snow_ground;       // the window round the camera: r = height * mask, g = mask (snow here, rasterised)
global uniform sampler2D snow_ground_col;   // the same window: rgb = the snow's own colour (linear) * mask, a = mask
global uniform vec4 snow_ground_info;       // the window's origin x, z, 1 / width, 1 / depth in metres
global uniform vec4 snow_ring;              // centre x, z, half size, 1 while the ring is out

varying vec3 v_sw;
varying vec3 v_w;
varying vec3 v_col;   // the ring: the colour of the snow it lies on
varying float v_glint;   // fragment -> light: this spot's crystal and how it faces

// No sin(): the usual sin hash gave a cell's corner a different value from its neighbour's side, so the noise broke into
// hard rectangles that shimmered as the keeper walked.
float s_hash(vec2 p) {
	vec3 q = fract(p.xyx * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
float s_spark(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }   // one value a cell, nothing to seam: the sparkles stay as sparse as they were
float s_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(s_hash(i), s_hash(i + vec2(1.0, 0.0)), u.x), mix(s_hash(i + vec2(0.0, 1.0)), s_hash(i + vec2(1.0, 1.0)), u.x), u.y);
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
	any = 1.0;
	return (v.r - sid - 0.5) * clamp(1.0 - (snow_trail_info.y - v.g) / snow_trail_info.z, 0.0, 1.0);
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

float ring_d(vec2 xz) {
	vec2 d = abs(xz - snow_ring.xy);
	return max(d.x, d.y);
}

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (mode == 1) {
		float dy = 0.0;
		if (dense) {   // fine enough to dent by itself, so the trails keep their shape past the ring
			float any = 0.0;
			dy = trail_at(wp.xz, any);
		}
		// under the ring the ground snow steps down out of the way of the dents; only where every cell round it is snow, so by
		// a bare road, sidewalk or deck it stays put and the ring lies a hair over it instead of leaving a trench
		if (snow_ring.w > 0.5)
			dy -= 0.16 * smoothstep(0.75, 1.0, ground_raw(wp.xz).y) * (1.0 - smoothstep(snow_ring.z - 2.5, snow_ring.z - 0.7, ring_d(wp.xz)));
		VERTEX += inverse(mat3(MODEL_MATRIX)) * vec3(0.0, dy, 0.0);
		wp.y += dy;
	} else if (mode == 2) {   // the ring: ground height, the trail's dents, and an edge that dips under the terrain
		float any = 0.0;
		vec4 gc = ground_col(wp.xz);
		v_col = gc.rgb / max(gc.a, 0.001);
		float lift = 0.012 * (1.0 - smoothstep(0.75, 1.0, ground_raw(wp.xz).y));   // where the snow beside it did not sink
		float y = ground_h(wp.xz) + trail_at(wp.xz, any) + lift - 0.3 * smoothstep(snow_ring.z - 0.8, snow_ring.z - 0.1, ring_d(wp.xz));
		VERTEX.y = y - MODEL_MATRIX[3].y;
		wp.y = y;
		float e = 0.25;
		NORMAL = normalize(vec3(ground_h(wp.xz - vec2(e, 0.0)) - ground_h(wp.xz + vec2(e, 0.0)), 2.0 * e,
			ground_h(wp.xz - vec2(0.0, e)) - ground_h(wp.xz + vec2(0.0, e))));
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
	float grain = s_noise(xz * 3.1 + 7.0) * 0.5 + s_noise(xz * 7.3 - 2.0) * 0.5;
	// 1.0's snow textures (snowTextures): sRGB .9-1 crust tinted (.97, .985, 1), or .93-1 powder; in linear light about .85
	vec3 tex = powder ? vec3(0.93 + grain * 0.07) : (0.9 + grain * 0.1) * vec3(0.97, 0.985, 1.0);
	tex = pow((tex + 0.055) / 1.055, vec3(2.4));
	vec3 tint = mix(vec3(0.95, 0.97, 1.0), vec3(0.99, 0.955, 1.0), smoothstep(0.4, 0.8, n1));   // cool blue into a little lavender
	tint = mix(tint, vec3(0.955, 0.96, 0.965), smoothstep(0.55, 0.85, n2) * 0.55);              // and grey in places
	vec3 bc = mode == 2 ? v_col : base_color.rgb;
	// the porch/path cells' vertex colours are sRGB like base_color; raw, they came out far whiter than the yard beside them
	vec3 vc = use_vertex_color ? pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)) : vec3(1.0);
	vec3 alb = bc * vc * tint * (0.985 + n3 * 0.03) * tex;
	if (mode == 2 && ground_raw(v_w.xz).y < 0.5) discard;   // no ground snow here (bare, or not rasterised yet)
	// not under the cabin (it showed through the floorboards) or the porch deck (z to 5.2): cut here, under them, so the
	// yard round them has no seam; a hole in the ground map left a raised strip and a dark trench along the deck
	if (mode == 2 && abs(v_sw.x) < 4.3 && v_sw.z > -3.3 && v_sw.z < 5.1) discard;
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
			if (any > 0.0) {
				float e = 0.025;
				float tx = trail_at(rx + vec2(e, 0.0), any) - td;
				float tz = trail_at(rx + vec2(0.0, e), any) - td;
				tg = vec3(-tx / e, 0.0, -tz / e) * far;
				pressed = smoothstep(0.0, 0.03, -td) * far;
				alb = mix(alb, alb * vec3(0.8, 0.87, 1.0), pressed * 0.75) * (1.0 + smoothstep(0.0, 0.01, td) * 0.04 * far);
			}
		}
	}
	ALBEDO = alb;
	ROUGHNESS = mix(1.0, 0.5, pressed);
	// soft wind ripples: a long low swell crossed by finer sastrugi, gentle enough that the blanket stays smooth
	float e = 0.06;
	vec2 rp = xz * vec2(0.9, 2.6);
	float h0 = s_noise(rp) + s_noise(xz * 0.35) * 1.5;
	float hx = s_noise(rp + vec2(e * 0.9, 0.0)) + s_noise((xz + vec2(e, 0.0)) * 0.35) * 1.5;
	float hz = s_noise(rp + vec2(0.0, e * 2.6)) + s_noise((xz + vec2(0.0, e)) * 0.35) * 1.5;
	vec3 g = (VIEW_MATRIX * vec4(-(hx - h0) / e, 0.0, -(hz - h0) / e, 0.0)).xyz;
	NORMAL = normalize(NORMAL + g * 0.05 + (VIEW_MATRIX * vec4(tg, 0.0)).xyz);
	// glints: one crystal in a few hundred per 2.5 cm cell, each with its own facet tilt
	vec2 cell = floor(xz * 40.0);
	float pick = step(0.985, s_spark(cell + 3.7));
	v_glint = pick * s_spark(cell * 1.31 - 9.2) * step(pressed, 0.5);   // fewer sparkles in trodden snow
	float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	EMISSION = vec3(0.00334, 0.00605, 0.016) + alb * (snow_spill(v_sw) + vec3(0.012, 0.017, 0.034) * (0.55 + 0.45 * up));   // emissive 0x0B1222, then the spill and sky bounce 1.0 adds to indirectDiffuse
}

void light() {
	float nl = dot(NORMAL, LIGHT);
	float wrap = clamp((nl + 0.3) / 1.3, 0.0, 1.0);   // the terminator sinks into the snow
	float core = clamp(nl, 0.0, 1.0);
	vec3 into = mix(vec3(0.72, 0.84, 1.0), vec3(1.0), core);   // where it only wraps, the light comes back cold blue
	DIFFUSE_LIGHT += wrap * 0.82 * into * ATTENUATION * LIGHT_COLOR / PI;   // the wrap adds light at grazing angles: keep the moonlit yard as dim as 1.0
	if (v_glint > 0.0) {
		vec3 hv = normalize(LIGHT + VIEW);
		float facet = 0.9 + v_glint * 0.1;   // each crystal catches the light at its own angle
		float sp = smoothstep(facet - 0.012, facet, dot(NORMAL, hv)) * core;
		SPECULAR_LIGHT += sp * ATTENUATION * LIGHT_COLOR * 2.2;
	}
}
