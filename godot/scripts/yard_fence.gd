class_name YardFence
extends Node3D
## 1.0's yard fence (cabin-keeper.html, the block after `updateGate`): posts every ~1.7 m, two rails between them, a rectangle
## x +-8.2, z -13..11.2 with the gate at x 1.64..3.28 between the posts of the roofed arch (Prop_gatearch). The parts are clay models in clay_fence.glb
## (`Prop_fencepost`, `Prop_fencerail`, `Prop_fencegarland` along the front, `Prop_gateleaf`, build_clay_outside.py): every post and rail is merged into one mesh per
## material, each post standing on the yard terrain under it. The gate leaf swings open as the keeper, a guest, the mail
## carrier or a porch visitor comes near and shuts behind them with a soft wooden clack (1.0 updateGate). It stops the keeper everywhere but at the
## gate (`_walls`, on a physics layer of their own, so guests' paths, the cat, the cars and the navmesh are untouched). The stretch at the back that Biscuit goes through on night 7 is whole, broken or let down (LostTrail.fence). The fence is always there; the arch and the garland come with the cabin's fifth name (Rank), and two
## plain posts hold the gate till then.

const FX := 8.2
const FZ0 := -13.0
const FZ1 := 11.2
const HINGE := Vector3(1.71, 0, FZ1)
const LIB := preload("res://assets/models/clay_fence.glb")
const BLOCK := 128   ## the physics layer of its walls: only the keeper's mask has it (`_process`)
const GATE := Vector2(1.58, 3.34)   ## between its two posts
const RAIL := 1.8   ## how long the rail's model is

var gate: Node3D                ## the leaf; rotation.y = open * 1.45
var open := 0.0
const ARCH_RANK := 5
var stretch := ""               ## what LostTrail.fence() said last
var _stretch := {"whole": [], "down": [], "snap": []}   ## the nodes that show for each
var _sts := {}                  ## [material, "" (always there), "garland", "post", "whole" or "down"] -> SurfaceTool
var _todo: Array = []   ## [prop, transform] to merge
var _parts := {}                ## prop name -> [[mesh, transform], ...]
var _gap_wall: CollisionShape3D   ## across the stretch that breaks; off while it is open
var _task := -1                 ## the worker merging them


func _exit_tree() -> void:
	if _task != -1:   # it fills this node's own lists
		Job.finish(_task)
		_task = -1


func _ready() -> void:
	name = "YardFence"
	var threaded := LoadingScreen.active or Boot.showing()
	var src := LIB.instantiate()
	for prop in ["Prop_fencepost", "Prop_fencerail", "Prop_fencegarland"]:
		var root := src.get_node(prop) as Node3D
		var list := []
		for m in root.find_children("*", "MeshInstance3D", true, false):
			list.append([(m as MeshInstance3D).mesh, Hands._rel(m, root)])
		_parts[prop] = list
	gate = src.get_node("Prop_gateleaf") as Node3D
	src.remove_child(gate)
	src.free()
	gate.name = "GateLeaf"
	add_child(gate)
	_walls()
	await get_tree().physics_frame   # the terrain's collider is in by now: posts stand on the ground under them
	if not is_inside_tree():
		return
	_line(Vector2(-FX, FZ1), Vector2(FX, FZ1), true)
	_line(Vector2(-FX, FZ0), Vector2(FX, FZ0), false)
	_line(Vector2(-FX, FZ0), Vector2(-FX, FZ1), false)
	_line(Vector2(FX, FZ0), Vector2(FX, FZ1), false)
	for x in [1.58, 3.34]:   # where the arch's own posts will stand
		_add("Prop_fencepost", Transform3D(Basis.from_scale(Vector3.ONE * 1.15), Vector3(x, _ground(x, FZ1), FZ1)), "post")
	gate.position = HINGE + Vector3(0, _ground(HINGE.x + 0.75, FZ1), 0)
	var snap := Hands.clone_item("Prop_fencesnap")
	snap.position = Vector3(LostTrail.FENCE_GAP.x, _ground(LostTrail.FENCE_GAP.x, FZ0), FZ0)
	add_child(snap)
	_stretch.snap.append(snap)
	if threaded:   # reading the part meshes back is slow: off the main thread under a loading screen or the splash
		_task = Job.start(_merge)
		while not Job.done(_task):
			await get_tree().process_frame
		Job.finish(_task)
		_task = -1
		if not is_inside_tree():
			return
	else:
		_merge()
	for key in _sts:
		var mat: Material = key[0]
		var mi := MeshInstance3D.new()
		mi.mesh = (_sts[key] as SurfaceTool).commit()
		if mat.resource_name == "FenceSnow":
			mi.material_override = mat   # winter.gd heaps it by this
		else:
			mi.mesh.surface_set_material(0, mat)   # ClayLook dresses it
		add_child(mi)
		if _stretch.has(key[1]):
			_stretch[key[1]].append(mi)
		elif key[1] != "":
			Rank.own(mi, ARCH_RANK, key[1] == "post")
	_sts.clear()
	_show_stretch()
	add_child(FenceMend.new())   # the day after night 7


## As high as a jump off the bank of snow beside it gets, and a step up from there. No deeper than this: the cellar's tunnel runs under it.
func _walls() -> void:
	var body := StaticBody3D.new()
	body.name = "FenceWall"
	body.collision_layer = BLOCK
	body.collision_mask = 0
	add_child(body)
	var half := (2.0 * FX / roundi(2.0 * FX / 1.7)) / 2.0   # of one stretch, post to post
	var x := LostTrail.FENCE_GAP.x
	for w in [[Vector2(-FX, FZ0), Vector2(-FX, FZ1)], [Vector2(FX, FZ0), Vector2(FX, FZ1)], [Vector2(-FX, FZ1), Vector2(GATE.x, FZ1)], [Vector2(GATE.y, FZ1), Vector2(FX, FZ1)],
			[Vector2(-FX, FZ0), Vector2(x - half, FZ0)], [Vector2(x + half, FZ0), Vector2(FX, FZ0)], [Vector2(x - half, FZ0), Vector2(x + half, FZ0)]]:
		var d: Vector2 = w[1] - w[0]
		var c := CollisionShape3D.new()
		c.shape = BoxShape3D.new()
		c.shape.size = Vector3(d.x + 0.12, 2.75, d.y + 0.12)
		c.position = Vector3((w[0].x + w[1].x) / 2.0, 1.025, (w[0].y + w[1].y) / 2.0)
		body.add_child(c)
		_gap_wall = c   # the last one


func _show_stretch() -> void:
	stretch = LostTrail.fence()
	_gap_wall.disabled = stretch != "whole"
	for k in _stretch:
		for n in _stretch[k]:
			n.visible = k == stretch


func _gate_gap(p: Vector2) -> bool:
	return absf(p.x - 2.46) < 0.5 and absf(p.y - FZ1) < 0.1


func _line(a: Vector2, b: Vector2, gate_side: bool) -> void:
	var n := maxi(1, roundi(a.distance_to(b) / 1.7))
	var tops := []
	for k in n + 1:
		var p := a.lerp(b, float(k) / n)
		var gy := _ground(p.x, p.y)
		tops.append(gy)
		if gate_side and absf(p.x - 2.46) < 0.9:   # the arch's own two posts stand here (OutsideProps, Prop_gatearch)
			continue
		var h := 0.95 + sin(p.x * 3.1 + p.y * 1.7) * 0.05   # 1.0: each post a little taller or shorter, leaning a touch
		var lean := Basis(Vector3.BACK, sin(p.x * 5.0 + p.y) * 0.03) * Basis(Vector3.UP, p.x * 1.7 + p.y)
		_add("Prop_fencepost", Transform3D(lean * Basis.from_scale(Vector3(1, h, 1)), Vector3(p.x, gy, p.y)))
	for k in n:
		var pa := a.lerp(b, float(k) / n)
		var pb := a.lerp(b, float(k + 1) / n)
		if gate_side and _gate_gap((pa + pb) / 2.0):
			continue
		var gap := ((pa + pb) / 2.0).distance_to(LostTrail.FENCE_GAP) < 0.1
		if gap:   # the way to the shed: one rail out in the snow, the other at the foot of the next stretch
			_add("Prop_fencerail", Transform3D(Basis(Vector3.UP, -0.12) * Basis.from_scale(Vector3(0.9, 1, 1)), Vector3(pb.x + 0.95, _ground(pb.x + 0.95, FZ0 - 0.3) + 0.05, FZ0 - 0.3)), "down")
			_add("Prop_fencerail", Transform3D(Basis(Vector3.UP, 1.25) * Basis(Vector3.BACK, 0.05) * Basis.from_scale(Vector3(1.7, 1, 1)), Vector3(pa.x - 0.15, _ground(pa.x - 0.15, FZ0 - 1.0) + 0.05, FZ0 - 1.0)), "down")
		var d := pb - pa
		var ya: float = tops[k]
		var yb: float = tops[k + 1]
		var yaw := atan2(-d.y, d.x)   # the rail model runs along +x
		var slope := atan2(yb - ya, d.length())
		for r in [[0.38, k], [0.74, k + 7]]:
			var y: float = r[0] + sin(r[1] * 2.3) * 0.02
			var mid := Vector3((pa.x + pb.x) / 2.0, (ya + yb) / 2.0 + y, (pa.y + pb.y) / 2.0)
			var bas := Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, slope) * Basis(Vector3.RIGHT, sin(r[1] * 1.7) * 0.6) * Basis.from_scale(Vector3((d.length() + 0.1) / RAIL, 1, 1))
			_add("Prop_fencerail", Transform3D(bas, mid), "whole" if gap else "")
			if gate_side and r[0] > 0.5:
				var off := mid.x - 2.46   # the two beside the gate stop short of the arch's posts
				var by_gate := absf(off) < 2.0
				_add("Prop_fencegarland", Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, slope) * Basis.from_scale(Vector3(0.82 if by_gate else 1.0, 1, 1)), mid + Vector3(signf(off) * 0.1 if by_gate else 0.0, 0, 0)), "garland")


func _add(prop: String, t: Transform3D, kind := "") -> void:
	_todo.append([prop, t, kind])


func _merge() -> void:
	for a in _todo:
		_append(a[0], a[1], a[2])


func _append(prop: String, t: Transform3D, kind: String) -> void:
	for part in _parts[prop]:
		var mesh: Mesh = part[0]
		for i in mesh.get_surface_count():
			var mat := mesh.surface_get_material(i)
			var key := [mat, kind]
			if not _sts.has(key):
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				_sts[key] = st
			(_sts[key] as SurfaceTool).append_from(mesh, i, t * (part[1] as Transform3D))


## The yard terrain's height under (x, z) in the inn's space; 0 where there is none.
func _ground(x: float, z: float) -> float:
	var at := to_global(Vector3(x, 0, z))
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 3.0, at + Vector3.DOWN * 3.0)
	var space := get_world_3d().direct_space_state
	for i in 8:
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			return 0.0
		if String(hit.collider.name).begins_with("Yard_terrain"):
			return to_local(hit.position).y - 0.02
		q.exclude = q.exclude + [hit.rid]
	return 0.0


## 1.0 updateGate: open while anyone is within ~1.1 m across and 1.7 m along the way through, shut behind them.
static func near_gate(p: Vector3) -> bool:
	return absf(p.x - 2.46) < 1.1 and absf(p.z - FZ1) < 1.7


func _process(dt: float) -> void:
	if stretch != "" and stretch != LostTrail.fence():
		_show_stretch()
	for p in get_tree().get_nodes_in_group("player"):
		if p is CharacterBody3D:
			p.collision_mask |= BLOCK
	if gate == null:
		return
	var want := 0.0
	var who: Array = get_tree().get_nodes_in_group("player") + get_tree().get_nodes_in_group("guests")
	for v in get_tree().get_nodes_in_group("visitors"):
		var pv = v.get("porch")
		if pv and pv.v and pv.v.p is Node3D:
			who.append(pv.v.p)
	for n in who:
		var nd := n as Node3D
		if nd and nd.is_visible_in_tree() and near_gate(to_local(nd.global_position)):
			want = 1.0
			break
	var was := open
	open += (want - open) * minf(1.0, dt * (4.0 if want > 0.0 else 2.2))
	gate.rotation.y = open * 1.45
	if was > 0.06 and open <= 0.06 and want == 0.0:
		Sfx.play("thock", to_global(HINGE), 0.6)   # a soft wooden clack as it swings shut

## `--inn --check`: the stretch at the back is whole, broken on night 7, till you mend it on the day of night 8 (FenceMend) and whole from night 9 on, whichever night comes after which (a save loaded,
## a cheat); let down while a traveler is lost behind the cabin. "" or why.
func check() -> String:
	while stretch == "":
		await get_tree().process_frame
	var g := int(GameState.g.get("night", 1))
	var n := GameState.n
	var bad := ""
	var mended: bool = GameState.g.get("fenceMended", false)
	GameState.g["fenceMended"] = false
	for w in [[6, 0, "whole"], [7, 0, "snap"], [8, 0, "snap"], [9, 0, "whole"], [5, 2, "down"], [5, 4, "whole"], [12, 0, "whole"], [7, 0, "snap"], [2, 0, "whole"]]:
		GameState.g["night"] = w[0]
		GameState.n = {"stormBack": w[1] > 0, "stormLost": w[1]}
		_process(0.0)
		for k in _stretch:
			if _stretch[k].is_empty() or _stretch[k].any(func(m): return m.visible != (k == w[2])):
				bad = "on night %d the back fence's '%s' pieces are wrong (%d of them; it should be %s)" % [w[0], k, _stretch[k].size(), w[2]]
	GameState.g["night"] = 8
	GameState.g["fenceMended"] = true
	if LostTrail.fence() != "whole":
		bad = "the back fence is mended and still has a hole in it"
	GameState.g["fenceMended"] = mended
	GameState.g["night"] = g
	GameState.n = n
	_process(0.0)
	return bad
