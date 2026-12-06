class_name PadSplitGpu
extends Node
## The axe pad's split log on the GPU. 1.0 (axHalfDraw) paints each half-log as tens of thousands of coloured points, tipped,
## projected the pad's way and depth-tested, every frame; in GDScript that took ~25 ms a frame and made the swing stutter.
## Here each half is a point mesh drawn by the same maths in a vertex shader, in its own 112x80 SubViewport (back half, front
## half), and PadArt layers the two textures under and over the axe. Same points, same projection, same colours.

const SHADER := """
shader_type spatial;
render_mode unshaded, skip_vertex_transform, cull_disabled, depth_draw_always;
uniform float phi; uniform float d; uniform float dx; uniform float dz; uniform float sg;
uniform vec4 g;                      // grain gx, gy and across it nx, ny
uniform float R; uniform float H; uniform float q; uniform float c;
uniform float parted; uniform vec2 crack;
varying vec3 col;
void vertex() {
	float a = VERTEX.x, s0 = VERTEX.y, z0 = VERTEX.z;
	float cf = cos(phi), sf = sin(phi);
	float s = R + s0 * cf + z0 * sf + d;
	float z = -s0 * sf + z0 * cf;
	float X = a * g.x + s * sg * g.z, Y = a * g.y + s * sg * g.w;
	float px = floor(56.0 + X + dx) + 0.5, py = floor(24.0 + Y * q - (z - H) * c + dz) + 0.5;   // 1.0: Math.round(v - .5)
	float depth = Y * c + z * q;
	POSITION = vec4(px / 56.0 - 1.0, py / 40.0 - 1.0, clamp((depth + 80.0) / 160.0, 0.0, 1.0), 1.0);
	bool alt = parted > 0.5 || (UV2.y > 0.5 && abs(a - crack.x) > crack.y);   // the seam shows until the halves part
	col = alt ? vec3(UV.x, UV.y, UV2.x) : COLOR.rgb;
	POINT_SIZE = 1.0;
}
void fragment() {
	ALBEDO = mix(pow((col + 0.055) / 1.055, vec3(2.4)), col / 12.92, lessThan(col, vec3(0.04045)));
}
"""

var _vp: Array[SubViewport] = []
var _mat: Array[ShaderMaterial] = []
var _mi: Array[MeshInstance3D] = []
var _key := ["", ""]
static var _meshes := {}


func _ready() -> void:
	var sh := Shader.new()
	sh.code = SHADER
	for i in 2:
		var vp := SubViewport.new()
		vp.size = Vector2i(PadArt.W, PadArt.H)
		vp.transparent_bg = true
		vp.own_world_3d = true
		vp.msaa_3d = Viewport.MSAA_DISABLED
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		add_child(vp)
		var cam := Camera3D.new()
		cam.position = Vector3(0, 0, 10)
		vp.add_child(cam)
		var mi := MeshInstance3D.new()
		mi.custom_aabb = AABB(Vector3(-1e4, -1e4, -1e4), Vector3(2e4, 2e4, 2e4))   # the shader places every point itself
		var m := ShaderMaterial.new()
		m.shader = sh
		mi.material_override = m
		vp.add_child(mi)
		_vp.append(vp)
		_mat.append(m)
		_mi.append(mi)


static func _mesh(M: Dictionary, front: bool) -> ArrayMesh:
	var key: String = M.key + ("f" if front else "b")
	if _meshes.has(key):
		return _meshes[key]
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	var G: Array = M.gpu_front if front else M.gpu_back
	arr[Mesh.ARRAY_VERTEX] = G[0]
	arr[Mesh.ARRAY_COLOR] = G[1]
	arr[Mesh.ARRAY_TEX_UV] = G[2]
	arr[Mesh.ARRAY_TEX_UV2] = G[3]
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_POINTS, arr)
	_meshes[key] = am
	return am


## One half this frame, with axHalfDraw's arguments; `shift` is the pad's own vertical offset (translate plus squash).
func half(M: Dictionary, front: bool, ps: Dictionary, parted: bool, shift: int, crack: Vector2) -> void:
	var i := 1 if front else 0
	var key: String = M.key
	if _key[i] != key:
		_key[i] = key
		_mi[i].mesh = _mesh(M, front)
	var m := _mat[i]
	m.set_shader_parameter("phi", ps.phi)
	m.set_shader_parameter("d", ps.d)
	m.set_shader_parameter("dx", ps.dx)
	m.set_shader_parameter("dz", float(ps.dz) + shift)
	m.set_shader_parameter("sg", 1.0 if front else -1.0)
	m.set_shader_parameter("g", Vector4(M.gx, M.gy, M.nx, M.ny))
	m.set_shader_parameter("R", M.R)
	m.set_shader_parameter("H", M.H)
	m.set_shader_parameter("q", PadArt.AXV_Q)
	m.set_shader_parameter("c", PadArt.AXV_C)
	m.set_shader_parameter("parted", 1.0 if parted else 0.0)
	m.set_shader_parameter("crack", crack)
	_vp[i].render_target_update_mode = SubViewport.UPDATE_ONCE


func tex(front: bool) -> Texture2D:
	return _vp[1 if front else 0].get_texture()
