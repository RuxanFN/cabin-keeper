class_name XmasTree
extends Node
## The Christmas tree's ornaments hang on their threads (Swing): walk past close by, or let Biscuit push through under the boughs, and
## the ones that are brushed swing and tinkle. A child of Item_xmastree.

const BRUSH := 0.62        ## m from a body's middle that its coat still touches a bough
const TALL := {"player": 1.75, "cat": 0.42}
const SHOVE := 24.0        ## m/s2 for every m/s of the walker's

var hung: Array[Swing] = []
var rang := 0              ## tinkles so far (the check)
var _was := {}             ## walker -> where it stood
var _quiet := 0.0


func _ready() -> void:
	var tree := get_parent() as Node3D
	if not tree.is_node_ready():   # behind the loading screen it enters with the whole inn, and no hook can go in until then
		await tree.ready
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/ornament.gdshader")
	for o in tree.find_children("Orn*", "MeshInstance3D", true, false):
		var b: AABB = o.mesh.get_aabb()
		o.mesh = _one(o, mat)
		for i in o.get_surface_override_material_count():
			o.set_surface_override_material(i, null)
		o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var s := Swing.hook(o, o.position + Vector3(b.get_center().x, b.end.y, b.get_center().z), {"length": b.size.y * 1.2, "damp": 1.2, "most": 0.6})
		hung.append(s)


## One surface of all its materials.
static func _one(o: MeshInstance3D, mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in o.mesh.get_surface_count():
		var m := o.get_active_material(i) as BaseMaterial3D
		var a := o.mesh.surface_get_arrays(i)
		var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var ns: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		st.set_color(m.albedo_color.srgb_to_linear())
		st.set_uv2(Vector2(m.roughness, m.metallic))
		for k in (ix if not ix.is_empty() else PackedInt32Array(range(vs.size()))):
			st.set_normal(ns[k])
			st.add_vertex(vs[k])
	st.index()
	st.set_material(mat)
	return st.commit()


func _process(dt: float) -> void:
	_quiet -= dt
	var tree := get_parent() as Node3D
	if dt <= 0.0 or not tree.is_visible_in_tree():
		return
	for g in TALL:
		for w in get_tree().get_nodes_in_group(g):
			if w is Node3D:
				brush(w.global_position, w, TALL[g], dt)


func brush(at: Vector3, who, tall: float, dt: float) -> void:
	var v: Vector3 = (at - _was.get(who, at)) / dt
	_was[who] = at
	v.y = 0.0
	if v.length() < 0.25 or v.length() > 9.0 or at.distance_to((get_parent() as Node3D).global_position) > 2.0:
		return
	var touched := 0
	for s in hung:
		var to: Vector3 = s._node.global_position - at
		if to.y < 0.0 or to.y > tall:
			continue
		var d := Vector2(to.x, to.z).length()
		if d < BRUSH:
			s.push((v + Vector3(randf_range(-0.5, 0.5), 0, randf_range(-0.5, 0.5))) * SHOVE * (1.0 - d / BRUSH) * dt * s.length)
			touched += 1
	if touched > 1 and _quiet <= 0.0:
		_quiet = randf_range(0.9, 1.6)
		rang += 1
		Sfx.play("chime_soft", (get_parent() as Node3D).global_position + Vector3.UP, clampf(0.12 + v.length() * 0.06, 0.12, 0.35), randf_range(1.7, 2.1))
