class_name PadSplitGpu
extends Node
## The axe pad's split log: each half is a solid half-cylinder, tipped about its outer bottom edge and looked at from the pad's
## angle, found pixel by pixel in a shader at the cozy pads' 224 x 160. Its colours come from CozyAxe's own paintings (the log
## as it stood on the block, and the fresh face inside), so nothing changes look when the blow lands. One SubViewport a half;
## CozyAxe layers them under and over the axe.

const SHADER := """
shader_type canvas_item;
render_mode unshaded;
uniform sampler2D log_tex : filter_nearest;   // the board with the whole log on it
uniform sampler2D cut_tex : filter_nearest;   // the face inside: along the grain, down the log
uniform float phi; uniform float d; uniform float dx; uniform float dz; uniform float sg;
uniform vec4 g;                      // grain gx, gy and across it nx, ny
uniform float R; uniform float H; uniform float q; uniform float c; uniform vec2 at;   // at: the log's top centre on the pad
uniform bool parted; uniform vec2 crack;
uniform vec4 ink : source_color;

// Where the view through canvas pixel p meets the half: (along the grain, across it, height) and which face
// (0 nothing, 1 bark, 2 cut face, 3 end grain, 4 underside). whole: as if the other half were still there.
int hit(vec2 p, bool whole, out vec3 at_log) {
	float X = p.x * 0.5 - at.x - dx, v = p.y * 0.5 - at.y - dz;
	float cf = cos(phi), sf = sin(phi);
	// a point on the view ray is start + w * way, w growing toward you
	float Y0 = v * q, z0 = H - v * c;
	float a0 = X * g.x + Y0 * g.y, da = c * g.y;
	float s0 = (X * g.z + Y0 * g.w) * sg - R - d, ds = c * g.w * sg;
	float u0 = R + s0 * cf - z0 * sf, du = ds * cf - q * sf;
	float h0 = s0 * sf + z0 * cf, dh = ds * sf + q * cf;
	float A = da * da + du * du + 1e-6, B = a0 * da + u0 * du, C = a0 * a0 + u0 * u0 - R * R;
	float disc = B * B - A * C;
	if (disc < 0.0) return 0;
	float near = (-B + sqrt(disc)) / A, far = (-B - sqrt(disc)) / A;
	int face = 1;
	if (!whole) {
		float w = -u0 / du;
		if (du > 0.0) far = max(far, w);
		else if (w < near) { near = w; face = 2; }
	}
	float wt = (H - h0) / dh, wb = -h0 / dh;
	if (dh > 0.0) { far = max(far, wb); if (wt < near) { near = wt; face = 3; } }
	else { far = max(far, wt); if (wb < near) { near = wb; face = 4; } }
	if (near < far) return 0;
	at_log = vec3(a0 + da * near, u0 + du * near, h0 + dh * near);
	return face;
}

void fragment() {
	vec2 p = floor(FRAGCOORD.xy) + 0.5;
	vec3 o, n;
	int face = hit(p, false, o);
	if (face == 0) discard;
	bool edge = hit(p + vec2(1.0, 0.0), !parted, n) == 0 || hit(p - vec2(1.0, 0.0), !parted, n) == 0
		|| hit(p + vec2(0.0, 1.0), !parted, n) == 0 || hit(p - vec2(0.0, 1.0), !parted, n) == 0;
	float X = o.x * g.x + o.y * sg * g.z, Y = o.x * g.y + o.y * sg * g.w;   // the spot as it stood on the block
	vec3 col;
	if (face == 2) {
		col = texelFetch(cut_tex, ivec2(vec2(o.x + R, H - o.z) * 2.0), 0).rgb;
	} else if (face == 3) {
		vec2 s = vec2(X, Y) * min(1.0, (R - 0.6) / max(length(vec2(X, Y)), 0.01));   // never the outline
		col = texelFetch(log_tex, ivec2((at + vec2(s.x, s.y * q)) * 2.0), 0).rgb;
		float jag = 0.7 + 0.5 * sin(o.x * 1.9) * sin(o.x * 0.7 + 1.0);
		if (!parted && o.y < jag && abs(o.x - crack.x) < crack.y) col = ink.rgb;   // the crack runs out from the bite
		else if (parted && o.y < 0.7) col = mix(col, vec3(1.0, 0.96, 0.84), 0.75);   // the fresh edge catches the light
	} else if (face == 1) {
		col = texelFetch(log_tex, ivec2((at + vec2(clamp(X, 0.8 - R, R - 0.8), abs(Y) * q + clamp(H - o.z, 1.2, H - 0.8) * c)) * 2.0), 0).rgb;
		if (Y < 0.0) col *= 0.72;   // the side that faced away
	} else {
		col = vec3(0.18, 0.11, 0.08);
	}
	COLOR = vec4(edge ? ink.rgb : col, 1.0);
}
"""

var _vp: Array[SubViewport] = []
var _mat: Array[ShaderMaterial] = []


static var _sh: Shader


static func shader() -> Shader:   # one for all, so it compiles once (LoadingScreen._warm_shaders)
	if _sh == null:
		_sh = Shader.new()
		_sh.code = SHADER
	return _sh


func _ready() -> void:
	for i in 2:
		var vp := SubViewport.new()
		vp.size = Vector2i(CozyPad.W, CozyPad.H)
		vp.transparent_bg = true
		vp.disable_3d = true
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		add_child(vp)
		var m := ShaderMaterial.new()
		m.shader = shader()
		m.set_shader_parameter("sg", 1.0 if i else -1.0)
		m.set_shader_parameter("R", PadArt.AX_RX)
		m.set_shader_parameter("H", (PadArt.AX_BOT - PadArt.AX_TOP) / PadArt.AXV_C)
		m.set_shader_parameter("q", PadArt.AXV_Q)
		m.set_shader_parameter("c", PadArt.AXV_C)
		m.set_shader_parameter("at", Vector2(PadArt.AX_CX, PadArt.AX_TOP + PadArt.AX_DROP))
		m.set_shader_parameter("ink", CozyPad.P.ink)
		var r := ColorRect.new()
		r.size = vp.size
		r.material = m
		vp.add_child(r)
		_vp.append(vp)
		_mat.append(m)


## The paintings the halves wear: the board with the whole log, and the face inside it.
func dress(log_tex: Texture2D, cut_tex: Texture2D) -> void:
	for m in _mat:
		m.set_shader_parameter("log_tex", log_tex)
		m.set_shader_parameter("cut_tex", cut_tex)


## One half this frame: tipped by `phi`, slid out by `d`, nudged by `dx` and dropped by `dz` (PadArt's pad pixels).
func half(g: Vector4, front: bool, ps: Dictionary, parted: bool, crack: Vector2) -> void:
	var i := 1 if front else 0
	for k in ps:
		_mat[i].set_shader_parameter(k, ps[k])
	_mat[i].set_shader_parameter("g", g)
	_mat[i].set_shader_parameter("parted", parted)
	_mat[i].set_shader_parameter("crack", crack)
	_vp[i].render_target_update_mode = SubViewport.UPDATE_ONCE


func tex(front: bool) -> Texture2D:
	return _vp[1 if front else 0].get_texture()
