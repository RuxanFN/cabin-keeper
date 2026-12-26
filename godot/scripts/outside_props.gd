class_name OutsideProps
extends Node3D
## 1.0's "The outside of the cabin" (OUT, placeProp): free scenery from props.gltf (build_props.py). The porch rocker, boot mat,
## porch icicles and wind chimes, shrubs hugging the cabin walls, boulders at the feet of trees, the signpost, dry grass tufts
## and fallen branches. Spots are the 1.0 ones; `half` is the collider half size (0: out past the fence, nothing to bump).
## Add under the Inn node. The chimes swing in `Snowfall.wind` (Swing) and ring.

const LIB := preload("res://assets/models/props.gltf")
## [prop, x, z, turn, scale, collider half-size]
const SPOTS := [
	["Prop_shrub", 5.15, 2.55, 2, .9, .4], ["Prop_shrub", 5.15, -2.55, .6, .95, .4], ["Prop_shrub", -5.15, -2.55, 1.3, .95, .4],
	["Prop_shrub", -3.3, -4.7, 2.6, .8, .35], ["Prop_shrub", 3.3, -4.7, 4.1, .8, .35],
	["Prop_boulder1", 6.0, 10.25, 4, 1, .5], ["Prop_boulder2", -2.1, 10.5, 1.2, 1.1, .4], ["Prop_boulder3", -6.5, -10.2, 2.1, .85, .65],
	["Prop_boulder2", 7.6, -5.0, .4, .9, .35], ["Prop_boulder1", -11.5, 3.5, 2.2, 1.4, 0], ["Prop_boulder3", 11.8, -2.5, .4, 1.3, 0],
	["Prop_boulder1", 10.2, 9.5, 5, 1.1, 0], ["Prop_boulder2", -10.5, -6.5, 1, 1.5, 0], ["Prop_boulder1", 9.8, -9, 3, 1.5, 0],
	["Prop_shrub", -9.5, 6, 2.5, 1.2, 0], ["Prop_shrub", 9.4, 4.5, 4, 1.2, 0], ["Prop_signpost", -7.7, -3.4, .15, 1, .15]]
## [prop, x, z, turn]: scaled .9 + a per-spot jitter, as 1.0 does
const TUFTS := [
	["Prop_grassA", 6.8, 9.8, .3], ["Prop_grassB", 6.6, 6.2, 1.1], ["Prop_grassA", -6.6, 5.8, 2.2], ["Prop_grassB", 7.2, 1.5, .7], ["Prop_grassA", -7.2, 1.0, 1.9],
	["Prop_grassB", 6.7, -3.2, 2.8], ["Prop_grassA", -6.8, -4.6, .4], ["Prop_grassB", 5.6, -11.6, 1.5], ["Prop_grassA", 4.4, 9.9, 2.6], ["Prop_grassB", -4.2, 10.1, .2],
	["Prop_grassB", .9, 9.1, 1.3], ["Prop_grassA", -1.0, 7.4, 3.0], ["Prop_grassB", -3.4, 8.6, 2.0], ["Prop_grassA", 5.8, 4.0, .9], ["Prop_grassB", -5.9, 3.2, 1.7], ["Prop_grassA", -7.3, -2.0, 2.4],
	["Prop_grassA", -10.8, 3.0, 1], ["Prop_grassB", 11.2, -1.8, 2], ["Prop_grassA", 9.6, 8.8, .5], ["Prop_grassB", -9.9, -5.8, 2.9], ["Prop_grassA", 10.4, -8.4, 1.4],
	["Prop_branch", 6.9, 7.8, 1.2], ["Prop_branch", -6.2, -6.2, 2.6], ["Prop_branch", -9.6, 6.8, .4], ["Prop_branch", 9.9, 3.2, 2.1]]

var rocker: Node3D
var chimes: Node3D
var _ring := 8.0   ## s of a 1 m/s wind till the chimes sound again
var placed := {}   ## every prop by name for the check
var _under_sauna: Array[Node3D] = []   ## 1.0 SAUNA.clutter: grass and branches under its floor, hidden once it is built


func _ready() -> void:
	name = "OutsideProps"
	rocker = put("Prop_rocker", -.85, 4.15, .1, 1.0, .07)
	_box(-1.2, -.5, 3.85, 4.5)   # it blocks, still, while the chair rocks in it
	Rocking.on(rocker, 0.02)
	add_child(Icicles.new(_icy))
	add_child(IcicleDrips.new())   # slow drips off the icicles by the chimney and over the lit windows
	put("Prop_bootmat", 2.0, 3.55, 0.0, 1.0, .07)
	chimes = put("Prop_chimes", 3.5, 4.55, 0.0, 1.0, 2.507)
	Swing.hang(chimes, {"length": 0.3, "damp": 0.7, "air": 0.22, "most": 0.35, "free": 0.4})
	for i in 5:   # and every tube on its own cord, so they knock about
		Swing.hang(chimes.get_node("Chime%d" % i), {"length": 0.16 + i * 0.012, "damp": 0.5, "air": 0.3, "most": 0.3})
	put("Prop_doghouse", 6.3, 0.6, -0.35)   # 2.0 only: a doghouse by the east wall, its door turned toward the front yard
	_box(5.8, 6.8, 0.1, 1.1)
	put("Prop_pathstones", 2.35, 8.225)   # 1.0 placeProp: the flagstones under the path snow, tops under 3.5 cm so the snow covers them
	for s in SPOTS:
		if Vector2(s[1] - 7.5, s[2] - 10.0).length() < 3.6:
			continue   # 2.0 only: the wagon's bay at the front
		put(s[0], s[1], s[2], s[3], s[4])
		if s[5] > 0:
			_box(s[1] - s[5], s[1] + s[5], s[2] - s[5], s[2] + s[5])
	for s in TUFTS:
		put(s[0], s[1], s[2], s[3], .9 + fposmod(fposmod(s[1] * 7 + s[2] * 3, 1.0) + 1.0, 1.0) * .3)


## For Icicles: every surface of the cabin with icicles in it, the winter's longer ones too.
func _icy() -> Array:
	var inn := get_parent()
	var from := []
	for part in ["Cabin_shell", "Cabin_porch"]:   # the inn on its own has no porch
		var n := inn.find_child(part, true, false)
		if n:
			from.append_array(InnDress.meshes(n))
	for w in get_tree().get_nodes_in_group("winter"):
		from.append_array(w.ice())
	var out := []
	for mi: MeshInstance3D in from:
		for s in mi.mesh.get_surface_count():
			if InnDress.mat_name(mi, s) == "Ice":
				out.append([mi, s])
	return out


var _src: Node


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _src:
		_src.free()


func put(prop: String, x: float, z: float, ry := 0.0, sc := 1.0, y := 0.0) -> Node3D:
	if _src == null:
		_src = LIB.instantiate()   # once: the whole library for every prop was ~100 ms of a frame
	var src_n := _src.get_node_or_null(prop) as Node3D
	var n: Node3D = Hands.clone_item(prop) if Hands.clay_file(prop) != "" else src_n.duplicate() if src_n else null
	if n == null:
		push_error("OutsideProps: no model " + prop)
		return null
	n.transform = Transform3D(Basis(Vector3.UP, ry).scaled(Vector3.ONE * sc), Vector3(x, y, z))
	add_child(n)
	placed[prop + "@%.2f,%.2f" % [x, z]] = n
	if y == 0.0:
		settle(n)
	if prop.begins_with("Prop_grass") or prop.begins_with("Prop_branch"):
		if absf(x - Sauna.AT.x) < 1.6 and absf(z - Sauna.AT.z) < 2.2:
			_under_sauna.append(n)
	return n


func _box(x0: float, x1: float, z0: float, z1: float) -> void:
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(x1 - x0, 1.2, z1 - z0)
	c.shape = s
	b.add_child(c)
	b.position = Vector3((x0 + x1) / 2, 0.6, (z0 + z1) / 2)
	add_child(b)


## The yard is Blender terrain (inn_yard.glb) a few cm under y 0, where 1.0's snow blanket rose a few cm over it, so a prop
## set at 0 hovered over the snow. Sink a ground prop onto the terrain under it, `sink` deep, as 1.0's sat in its blanket.
static func settle(n: Node3D, sink := 0.02) -> void:
	await n.get_tree().physics_frame
	if not n.is_inside_tree():
		return
	var p := n.global_position
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 3.0, p + Vector3.DOWN * 3.0)
	var space := n.get_world_3d().direct_space_state
	for i in 8:
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			return
		if String(hit.collider.name).begins_with("Yard_terrain"):
			n.global_position.y = hit.position.y - sink
			return
		q.exclude = q.exclude + [hit.rid]


func _process(dt: float) -> void:
	if not _under_sauna.is_empty():
		var hide := GameState.has_up("sauna")
		for n in _under_sauna:
			n.visible = not hide
	if chimes:
		var w := Snowfall.wind.length()
		_ring -= dt * w   # the harder it blows, the sooner they ring again
		if _ring <= 0.0:
			_ring = randf_range(9.0, 22.0)
			if GameState.n.get("live", false):
				Sfx.play("chime_gust" if w > 2.2 else "chime_soft", chimes.global_position, clampf(0.4 + w * 0.2, 0.4, 1.0))
