class_name LakeSim
extends RefCounted
## The moving water round the keeper on the GPU (shaders/lake_sim.glsl): a square of wave cells that follows `focus`, one step a physics
## tick, two textures taking turns. Lake hands it what touches the water; `heights` are what the hulls asked for, two or three frames
## late. There is none without a rendering device (headless checks): `make` returns null and the lake keeps its wind waves only.

const N := 512
const CELL := 0.09
const SIZE := N * CELL
const PROBES := 64

var n := N                        ## cells a side: the lake's N, fewer for a pool (falls_spray.gd)
var heights := PackedFloat32Array()
var origin := Vector2.ZERO        ## the window's corner, zone space
var tex: Array[Texture2DRD] = [Texture2DRD.new(), Texture2DRD.new()]
var at := 0                       ## which of them holds the last step
var _rd: RenderingDevice
var _rids: Array[RID] = []        ## in the order they are freed
var _pipe: RID
var _sets: Array[RID] = []
var _params: RID
var _out: RID
var _asked := false


static func make(shore: PackedFloat32Array, side: int, cells := N) -> LakeSim:
	var rd := RenderingServer.get_rendering_device()
	if rd == null:
		return null
	var s := LakeSim.new()
	s._rd = rd
	s.n = cells
	s.heights.resize(PROBES)
	RenderingServer.call_on_render_thread(s._build.bind(shore, side))
	return s


func _build(shore: PackedFloat32Array, side: int) -> void:
	var sh := _rd.shader_create_from_spirv((load("res://shaders/lake_sim.glsl") as RDShaderFile).get_spirv())
	_pipe = _rd.compute_pipeline_create(sh)
	var ss := RDSamplerState.new()
	ss.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	ss.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	var smp := _rd.sampler_create(ss)
	var f := RDTextureFormat.new()
	f.format = RenderingDevice.DATA_FORMAT_R32_SFLOAT
	f.width = side
	f.height = side
	f.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT
	var st := _rd.texture_create(f, RDTextureView.new(), [shore.to_byte_array()])
	f.format = RenderingDevice.DATA_FORMAT_R32G32B32A32_SFLOAT
	f.width = n
	f.height = n
	f.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_STORAGE_BIT
	var none := PackedByteArray()
	none.resize(n * n * 16)
	var t: Array[RID] = [_rd.texture_create(f, RDTextureView.new(), [none]), _rd.texture_create(f, RDTextureView.new(), [none])]
	_params = _rd.storage_buffer_create(PARAMS * 16)
	_out = _rd.storage_buffer_create(PROBES * 4)
	for i in 2:   # set i reads texture i and writes the other
		var u: Array[RDUniform] = [_uniform(RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE, 0, [smp, t[i]]),
			_uniform(RenderingDevice.UNIFORM_TYPE_IMAGE, 1, [t[1 - i]]), _uniform(RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE, 2, [smp, st]),
			_uniform(RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, 3, [_params]), _uniform(RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, 4, [_out])]
		_sets.append(_rd.uniform_set_create(u, sh, 0))
		tex[i].texture_rd_rid = t[i]
	_rids = [_sets[0], _sets[1], _pipe, sh, t[0], t[1], st, smp, _params, _out]


func _uniform(type: int, binding: int, ids: Array) -> RDUniform:
	var u := RDUniform.new()
	u.uniform_type = type
	u.binding = binding
	for id in ids:
		u.add_id(id)
	return u


const PARAMS := 3 + 24 + 4 + 16 + 12 + PROBES   ## vec4s in the shader's block P

## One tick. Each array is padded to the room the shader has for it.
func step(focus: Vector2, now: float, shelf: float, grid: Vector4, hulls: PackedVector4Array, wash: PackedVector4Array, drops: PackedVector4Array, posts: PackedVector4Array, probes: PackedVector4Array) -> void:
	var o := ((focus - Vector2.ONE * n * CELL * 0.5) / (CELL * 2.0)).round() * CELL * 2.0   # by twos: the drawn mesh has a point every second cell
	var moved := ((o - origin) / CELL).round()
	origin = o
	var p := PackedVector4Array([Vector4(o.x, o.y, CELL, 1.0 / 60.0), Vector4(moved.x, moved.y, fmod(now, 1000.0), shelf), grid])
	for a in [[hulls, 24], [wash, 4], [drops, 16], [posts, 12], [probes, PROBES]]:
		var v: PackedVector4Array = a[0].duplicate()
		v.resize(a[1])
		p.append_array(v)
	RenderingServer.call_on_render_thread(_dispatch.bind(p.to_byte_array(), at))
	at = 1 - at


func _dispatch(p: PackedByteArray, from: int) -> void:
	_rd.buffer_update(_params, 0, p.size(), p)
	var l := _rd.compute_list_begin()
	_rd.compute_list_bind_compute_pipeline(l, _pipe)
	_rd.compute_list_bind_uniform_set(l, _sets[from], 0)
	_rd.compute_list_dispatch(l, n / 8, n / 8, 1)
	_rd.compute_list_end()
	if not _asked:
		_asked = _rd.buffer_get_data_async(_out, _heard) == OK


func _heard(b: PackedByteArray) -> void:
	_asked = false
	heights = b.to_float32_array()


func free_all() -> void:
	for t in tex:
		t.texture_rd_rid = RID()
	RenderingServer.call_on_render_thread(func():
		for r in _rids:
			if r.is_valid():
				_rd.free_rid(r)
		_rids.clear())
