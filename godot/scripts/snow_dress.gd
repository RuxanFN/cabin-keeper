class_name SnowDress
extends Node3D
## 2.0 snow shapes round the inn, so the snow has hills and the wind's hand in it, not a flat sheet (Kevin, 2026-12-11):
## - Dunes: big wind-shaped hills out past the fence, a long gentle windward slope and a steep lee face under a crest.
## - Tree wells: round every near pine the boughs kept the snow off, so it dips toward the trunk under a soft collar, shaded blue.
## - Banks: snow the wind drove against the fence, the cabin's side and back walls and the boulders, longest on the lee side.
## - Tracks: a fox's trot and a hare's bounds laid across the yard at dawn, a little old (they fill in like any trail).
## Every dune, collar and bank is ground snow (snow.gdshader mode 1, SnowTrails.add_ground) with a collider named DeepSnow_*,
## so feet dent it; dunes, banks and the yard's drift heaps (Drifts, given the same) are super deep (SnowTrails.DEEP): the
## keeper wades through them in post-holes (Player._deep). The wells are not: boot prints there.
## All of it lies deeper as the winter gets on (Winter.amount), as of the night you load in: the ground map is made from it once.
## Wind: snow.gdshader WIND, (0.8, 0.6) in the inn's space. Add under the Inn node after Forest and SnowTrails.

const WIND := Vector2(0.8, 0.6)
const DUNES := 16
const WELL_REACH := 24.0     ## trees this close to the inn get a well (past it nobody walks up to them)

var dunes: Array[MeshInstance3D] = []
var wells: Array[MeshInstance3D] = []
var banks: Array[MeshInstance3D] = []
var tracks := 0              ## prints laid at dawn, for the check
var built := false
var _mat: ShaderMaterial
var _well_mat: ShaderMaterial
const FRAME_US := 6000
var _t0 := 0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	name = "SnowDress"
	_mat = SnowLook.make(SnowLook.SNOW, false, 1)
	_well_mat = SnowLook.make(SnowLook.SNOW, true, 1)
	for f in 2:
		await get_tree().physics_frame   # the yard's colliders are in the space from now on
	_rng.seed = 7311
	await _dunes()
	await LoadingScreen.step(LoadingScreen.build_progress)   # under a loading screen, a pass a frame: all five were one 270 ms frame
	await _wells()
	await LoadingScreen.step(LoadingScreen.build_progress)
	await _banks()
	await LoadingScreen.step(LoadingScreen.build_progress)
	_deepen_drifts()
	await LoadingScreen.step(LoadingScreen.build_progress)
	_tracks(int(GameState.g.get("night", 1)))
	built = true


## `--inn --check`: dunes, wells, banks and tracks are placed, every piece is deep snow you can stand on, none reaches into
## the cabin, and wading ploughs a trench WADE deep with a bank beside it. "" or why.
func check() -> String:
	while not built:
		await get_tree().physics_frame
	if dunes.size() < 8 or wells.size() < 10 or banks.size() < 10 or tracks < 20:
		return "%d dunes, %d wells, %d banks, %d track prints (want 8, 10, 10, 20)" % [dunes.size(), wells.size(), banks.size(), tracks]
	for mi in dunes + wells + banks:
		if not String(mi.name).begins_with("DeepSnow") or mi.get_child_count() == 0:
			return "%s has no collider or is not named DeepSnow" % mi.name
		var box: AABB = mi.transform * mi.get_aabb()
		if box.end.x > -4.05 and box.position.x < 4.05 and box.end.z > -3.05 and box.position.z < 3.05:
			return "%s reaches into the cabin (%s)" % [mi.name, box]
	if SnowTrails.is_deep("Yard_terrain_col") or not SnowTrails.is_deep(String(dunes[0].name) + "_col"):
		return "the yard's open snow wades (it should print boots) or a dune does not"
	var tr := SnowTrails.inst
	for f in 900:   # the ground map is built a surface a frame: wait for the queue
		if tr._gather.is_empty() and tr._jobs.is_empty() and tr._task == -1:
			break
		await get_tree().process_frame
	for p in [Vector3(-5.5, 0, -1.85), Vector3(-6.4, 0, -4.8), Vector3(5.8, 0, 6.5), Vector3(-2.0, 0, 8.5)]:   # all round the cabin
		var g := to_global(p)
		if is_nan(tr.ground_at(g.x, g.z)):
			return "the yard's snow is not in the ground map at %s: no footprints there (was the title's SnowLook's doing)" % p
	var w := to_global(Vector3(-6.0, 0.0, 7.0))
	tr.plough(Vector2(w.x, w.z), Vector2(w.x + 0.6, w.z))
	var bottom := tr.depth_at(w.x + 0.3, w.z)
	tr.posthole(w.x + 1.2, w.z, 0.0)
	var hole := tr.depth_at(w.x + 1.2, w.z + 0.11)   # the heel end, under the boot's sole
	var mouth := 0.0
	for k in 12:   # clods round the mouth
		mouth = maxf(mouth, tr.depth_at(w.x + 1.2 + cos(k * TAU / 12.0) * 0.2, w.z + sin(k * TAU / 12.0) * 0.3))
	tr.clear_rect(w.x - 1.0, w.x + 2.0, w.z - 1.0, w.z + 1.0)
	if bottom > -SnowTrails.WADE_DRAG * 0.9 or hole > -SnowTrails.WADE or mouth <= 0.0:
		return "drag %.3f, post-hole %.3f, clods %.3f" % [bottom, hole, mouth]
	return ""


## Under the loading screen: wait a frame once this one has spent FRAME_US on the dressing.
func _breathe() -> void:
	if LoadingScreen.active and Time.get_ticks_usec() - _t0 > LoadingScreen.budget(FRAME_US):
		await LoadingScreen.step(LoadingScreen.build_progress)
		_t0 = Time.get_ticks_usec()


# ---------------------------------------------------------------- shapes

## A dune on the unit disc, local +x downwind: the crest sits toward the lee, the windward side runs long and low, the lee
## drops steeply, lumps break the outline. Tucked under the ground at the rim.
static func dune_geo(seed_: float) -> ArrayMesh:
	const RN := 14
	const SN := 40
	var crest := 0.38
	var pts: Array[Vector3] = []
	for k in RN + 1:
		for m in SN:
			var r := float(k) / RN
			var a := float(m) / SN * TAU
			var rr := r * (1.0 + (Drifts.g_noise(cos(a) * 1.4 + seed_, sin(a) * 1.4 - seed_) - 0.5) * 0.35 * r)
			var x := cos(a) * rr
			var z := sin(a) * rr
			var dx := x - crest
			var d := Vector2(dx / (1.0 + crest) if dx < 0.0 else dx / (1.0 - crest) * 1.25, z).length()
			var f := pow(clampf(1.0 - d * d, 0.0, 1.0), 1.4)
			var lump := 1.0 + (Drifts.g_noise(x * 2.6 + seed_ * 3.0, z * 2.6 + 9.0) - 0.5) * 0.3
			pts.append(Vector3(x, f * lump - 0.05 * r * r * r, z))
	return _disc(pts, RN, SN)


## A tree well's collar on the unit ring (the trunk at the middle): it dips to the trunk, rises to a soft collar at r .5 and
## falls away to nothing at the rim. Vertex colour: blue shade under the boughs, white out in the open.
static func well_geo() -> ArrayMesh:
	const RN := 10
	const SN := 28
	var pts: Array[Vector3] = []
	var cols: Array[Color] = []
	for k in RN + 1:
		for m in SN:
			var r := 0.14 + 0.86 * float(k) / RN
			var a := float(m) / SN * TAU
			var rr := r * (1.0 + (Drifts.g_noise(cos(a) * 1.6 + 4.0, sin(a) * 1.6) - 0.5) * 0.2 * r)
			var h := 0.0
			if r < 0.5:
				h = lerpf(-0.02, 1.0, smoothstep(0.14, 0.5, r))
			else:
				h = 1.0 - smoothstep(0.5, 1.0, r) - 0.04 * smoothstep(0.85, 1.0, r)
			pts.append(Vector3(cos(a) * rr, h, sin(a) * rr))
			cols.append(Color(0.94, 0.96, 0.99).lerp(Color.WHITE, smoothstep(0.2, 0.75, r)))
	return _disc(pts, RN, SN, cols)


## A bank `length` long along local +z, its ridge on local x 0: `w_in` wide on the -x side, `w_out` on the +x (the lee),
## `height` high, tapering at both ends, lumpy along its length.
static func bank_geo(length: float, w_in: float, w_out: float, height: float, seed_: float) -> ArrayMesh:
	const NU := 12
	var nv := maxi(6, int(length / 0.25))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var grid: Array[Vector3] = []
	for j in nv + 1:
		var v := float(j) / nv
		var z := v * length
		var taper := smoothstep(0.0, 1.0, clampf(minf(z, length - z) / 0.7, 0.0, 1.0))   # ends ramp over 70 cm: the keeper walks up them, never into a wall
		var hh := height * taper * (1.0 + (Drifts.g_noise(z * 0.9 + seed_, seed_) - 0.5) * 0.45)
		var wo := w_out * (0.75 + Drifts.g_noise(z * 0.6 - seed_, 3.0) * 0.5) * (0.4 + 0.6 * taper)
		for i in NU + 1:
			var u := float(i) / NU * 2.0 - 1.0
			var x := u * w_in if u < 0.0 else u * wo
			var f := pow(1.0 - absf(u), 1.5) if u >= 0.0 else pow(1.0 - absf(u), 0.8)
			grid.append(Vector3(x, hh * f - 0.05 * absf(u), z))
	for j in nv:
		for i in NU:
			var a := j * (NU + 1) + i
			for q in [a, a + NU + 2, a + NU + 1, a, a + 1, a + NU + 2]:
				st.set_uv(Vector2(grid[q].x, grid[q].z))
				st.add_vertex(grid[q])
	st.generate_normals()
	return st.commit()


static func _disc(pts: Array[Vector3], rn: int, sn: int, cols: Array[Color] = []) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var put := func(q: int):
		if not cols.is_empty():
			st.set_color(cols[q])
		st.set_uv(Vector2(pts[q].x, pts[q].z))
		st.add_vertex(pts[q])
	for k in rn:
		for m in sn:
			var a := k * sn + m
			var b := k * sn + (m + 1) % sn
			for q in [a, a + sn, b + sn, a, b + sn, b]:
				put.call(q)
	st.generate_normals()
	return st.commit()


# ---------------------------------------------------------------- placing

## The yard's ground height at inn (x, z) (NAN off it): a ray onto the yard terrain or its berms.
func _ground_y(x: float, z: float) -> float:
	var from := to_global(Vector3(x, 6.0, z))
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 12.0)
	var skip: Array[RID] = []
	for i in 6:   # through an eave, a bough or a rail to the snow under it
		q.exclude = skip
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if hit.is_empty():
			return NAN
		var nm := String(hit.collider.name)
		if nm.begins_with("Yard_terrain") or nm.begins_with("Yard_berm"):
			return to_local(hit.position).y
		skip.append(hit.rid)
	return NAN


## Lowest ground under a footprint (centre and a ring of `r`), so no rim floats over a hollow; NAN if any of it is off the snow.
func _seat(x: float, z: float, r: float) -> float:
	var lo := _ground_y(x, z)
	for i in 8:
		var a := i * TAU / 8.0
		lo = minf(lo, _ground_y(x + cos(a) * r, z + sin(a) * r))
	return lo


## Does anything but snow, a tree or the fence stand in a box of half size `half` at inn `c` (turned `ry`)? Banks and wells
## skip a spot where a prop, shed or the pond would poke through them.
func _blocked(c: Vector3, half: Vector3, ry: float, allow: Array) -> bool:
	var box := BoxShape3D.new()
	box.size = half * 2.0
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	q.transform = global_transform * Transform3D(Basis(Vector3.UP, ry), c)
	for h in get_world_3d().direct_space_state.intersect_shape(q, 16):
		var nm := String(h.collider.name)
		if nm.begins_with("Yard_terrain") or nm.begins_with("Yard_berm") or nm.begins_with("DeepSnow"):
			continue
		var ok := false
		for a in allow:
			if nm.contains(a):
				ok = true
		if h.collider.get_parent() is Forest:
			ok = true   # a trunk
		if not ok:
			if OS.get_cmdline_user_args().has("--dress-debug"):
				print("SnowDress: %s blocked by %s" % [c, nm])
			return true
	return false


## The dune turned so local +x runs downwind (with a little spread).
func _wind_yaw(spread: float) -> float:
	return -atan2(WIND.y, WIND.x) + _rng.randf_range(-spread, spread)


func _put(mesh: Mesh, at: Vector3, ry: float, sc: Vector3, kind: String, mat: Material, collide := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "DeepSnow_%s_%d" % [kind, get_child_count()]
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	mi.rotation.y = ry
	mi.scale = sc
	mi.layers = Fire.SNOW_LAYER
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if sc.y > 0.5 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	if collide:
		mi.create_trimesh_collision()
		for c in mi.get_children():
			c.name = mi.name + "_col"
	if SnowTrails.inst:
		SnowTrails.inst.add_ground(mi, 0, SnowLook.SNOW, false)
	return mi


func _clear_ways(x: float, z: float, r: float) -> bool:
	if x + r > -YardFence.FX - 0.4 and x - r < YardFence.FX + 0.4 and z + r > YardFence.FZ0 - 0.4 and z - r < YardFence.FZ1 + 0.4:
		return false   # the fenced yard: its own drifts
	if DriveLane.on_lane(x, z, 6.5 + r) or DriveLane.in_layby(x, z, 1.5 + r):
		return false   # the driveway and the lay-by
	if Vector2(x - 9.8, z - 17.0).length() < 7.0 + r:
		return false   # the wagon's bay
	if z > 11.0 - r and absf(x - 1.0) < 2.2 + r and z < 30.0 + r:
		return false   # the lane
	if z > 3.0 and absf(x) < 7.0 + r and Vector2(x, z).length() < 16.0 + r:
		return false   # the view out the front gate
	if Vector2(x - Zipline.LAND.x, z - Zipline.LAND.z).length() < 3.0 + r:
		return false   # the zipline's landing
	return true


func _dunes() -> void:
	var tries := 0
	while dunes.size() < DUNES and tries < 600:
		tries += 1
		var a := _rng.randf() * TAU
		var d := _rng.randf_range(11.0, 36.0)
		var x := cos(a) * d
		var z := sin(a) * d
		var big := _rng.randf() < 0.4
		var sx := _rng.randf_range(4.5, 8.0) if big else _rng.randf_range(2.2, 4.5)
		var sz := sx * _rng.randf_range(0.55, 0.85)
		var hy := sx * _rng.randf_range(0.22, 0.32) * (1.0 + 0.25 * Winter.amount())
		if not _clear_ways(x, z, sx):
			continue
		var crowd := false
		for o in dunes:
			if Vector2(o.position.x - x, o.position.z - z).length() < (o.scale.x + sx) * 0.75:
				crowd = true
		if crowd:
			continue
		var y := _seat(x, z, sx * 0.9)
		if is_nan(y):
			continue
		await _breathe()
		dunes.append(_put(dune_geo(_rng.randf() * 50.0), Vector3(x, y, z), _wind_yaw(0.35), Vector3(sx, hy, sz), "dune", _mat))


func _wells() -> void:
	var forest := get_parent().get_node_or_null("Forest") as Forest
	if forest == null:
		return
	var geo := well_geo()
	for t in forest.decor:
		if not t.cast or Vector2(t.x, t.z).length() > WELL_REACH:
			continue
		var r := (1.0 if t.kind == "Tree_young" or t.kind.contains("birch") else 1.6) * float(t.s)
		var y := _seat(t.x, t.z, r * 0.8)
		if is_nan(y):
			continue
		await _breathe()
		wells.append(_put(geo, Vector3(t.x, y, t.z), _rng.randf() * TAU, Vector3(r, 0.26 * float(t.s), r), "well", _well_mat))


## A row of banks along the line a..b, broken into lumps with gaps; the long lee side lies on the line's right.
func _bank(a: Vector2, b: Vector2, w_in: float, w_out: float, height: float, allow: Array, lmin := 1.8, lmax := 3.6, gap := Vector2(0.2, 0.9)) -> void:
	var dir := (b - a).normalized()
	var right := Vector2(dir.y, -dir.x)   # local +x of Basis(UP, ry)
	var ry := atan2(dir.x, dir.y)         # local +z along the line
	var total := a.distance_to(b)
	var s := 0.0
	while s < total - 0.8:
		var l := minf(_rng.randf_range(lmin, lmax), total - s)
		if _rng.randf() < 0.18 and gap.x > 0.0:
			s += l
			continue
		var p := a + dir * s
		var mid := p + dir * l * 0.5 + right * w_out * 0.35
		var probe := p + dir * l * 0.5 + right * (0.3 + w_out * 0.4)   # the lee side only, clear of the posts or logs it leans on
		var y := _seat(mid.x, mid.y, minf(l * 0.4, 0.8))
		if not is_nan(y) and not _blocked(Vector3(probe.x, y + 0.25, probe.y), Vector3(w_out * 0.38, 0.15, l * 0.42), ry, allow):
			var mesh := bank_geo(l, w_in, w_out * _rng.randf_range(0.8, 1.25), height * _rng.randf_range(0.75, 1.2) * (1.0 + 0.6 * Winter.amount()), _rng.randf() * 40.0)
			await _breathe()
			banks.append(_put(mesh, Vector3(p.x, y, p.y), ry, Vector3.ONE, "bank", _mat))
			if OS.get_cmdline_user_args().has("--dress-debug"):
				print("SnowDress: bank at %s, %.1f m" % [p, l])
		s += l + _rng.randf_range(gap.x, gap.y)


func _banks() -> void:
	var fx := YardFence.FX
	var z0 := YardFence.FZ0
	var z1 := YardFence.FZ1
	var fence := ["fence", "Fence", "Gate", "gate", "rail", "post"]
	var cabin := ["Inn", "Cabin", "Log", "Wall", "Chimney", "Shell"]
	# the fence: the long side downwind of each run (the wind blows toward +x, +z)
	await _bank(Vector2(-fx, z0 + 0.6), Vector2(-fx, z1 - 0.6), 0.35, 1.3, 0.42, fence)   # left run, lee inside
	await _bank(Vector2(fx, z0 + 0.6), Vector2(fx, z1 - 0.6), 0.35, 1.3, 0.42, fence)     # right run, lee outside
	await _bank(Vector2(fx - 0.6, z0), Vector2(-fx + 0.6, z0), 0.35, 1.1, 0.38, fence)     # back run, lee inside
	await _bank(Vector2(1.3, z1), Vector2(-fx + 0.6, z1), 0.35, 1.1, 0.36, fence)          # front run left of the gate, lee outside
	# the cabin: banked up the side and back walls (never the porch front), the ridge inside the logs, so they cut it clean (off them it showed a torn edge)
	await _bank(Vector2(-4.10, 2.9), Vector2(-4.10, -2.9), 0.03, 1.2, 0.5, cabin, 1.0, 2.0, Vector2(-0.35, 0.0))
	await _bank(Vector2(4.10, -2.9), Vector2(4.10, 2.9), 0.03, 1.0, 0.45, cabin, 1.0, 2.0, Vector2(-0.35, 0.0))
	await _bank(Vector2(-3.9, -3.10), Vector2(3.9, -3.10), 0.03, 1.1, 0.48, cabin, 1.0, 2.0, Vector2(-0.35, 0.0))
	# the boulders: a tail of snow in each one's lee
	var heap := Drifts.make_geo()
	for b in Forest.BOULDERS:
		var c := Vector2(b[0], b[1]) + WIND.normalized() * 1.1
		var y := _seat(c.x, c.y, 0.8)
		if is_nan(y):
			continue
		await _breathe()
		banks.append(_put(heap, Vector3(c.x, y - 0.03, c.y), _wind_yaw(0.15), Vector3(1.5, 0.75, 0.75), "tail", _mat))


## The yard's drift heaps (Drifts) become deep snow too: the ground look, the ground map, a collider to stand on.
func _deepen_drifts() -> void:
	var shore := get_parent().get_node_or_null("Pond/Bank") as MeshInstance3D   # the snow round the pond, or its edge shows on the yard's
	if shore:
		_deepen(shore, "DeepSnow_shore")
	var drifts := get_parent().get_node_or_null("Drifts") as Drifts
	if drifts == null:
		return
	var i := 0
	for mi in drifts.heaps:
		mi.scale.y *= 1.45 * (1.0 + 0.4 * Winter.amount())   # 2.0: rounder hummocks, so the yard rolls
		_deepen(mi, "DeepSnow_heap_%d" % i)
		i += 1


func _deepen(mi: MeshInstance3D, called: String) -> void:
	mi.name = called
	mi.material_override = _mat
	Fire.put_on(mi, Fire.SNOW_LAYER)
	mi.create_trimesh_collision()
	for c in mi.get_children():
		c.name = mi.name + "_col"
	if SnowTrails.inst:
		SnowTrails.inst.add_ground(mi, 0, SnowLook.SNOW, false)


# ---------------------------------------------------------------- tracks

func _no_track(x: float, z: float) -> bool:
	if absf(x) < 5.2 and z > -3.8 and z < 6.0:
		return true   # the cabin and the porch
	if x > 0.8 and x < 3.8 and z > 4.0 and z < 11.8:
		return true   # the path to the gate (the shovel's)
	return false


## NpcPrints' toe-along yaw for a walk along inn direction d.
func _yaw(d: Vector2) -> float:
	var w := global_basis * Vector3(d.x, 0, d.y)
	return atan2(-w.x, -w.z)


## A fox and a hare crossed the yard before dawn: different lines each night (`night` seeds them).
func _tracks(night: int) -> void:
	var tr := SnowTrails.inst
	if tr == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 9001 + night * 31
	tr.ahead = SnowTrails.FILL * 1.5   # old enough to have softened, young enough to last the evening
	# the fox: one neat line, each hind foot in its fore print, a gentle wander
	var p := Vector2(-15.0, rng.randf_range(-8.0, 9.0))
	var head := rng.randf_range(-0.4, 0.4)
	var side := 1.0
	while p.x < 15.0:
		head = clampf(head + rng.randf_range(-0.12, 0.12), -0.7, 0.7)
		var d := Vector2(cos(head), sin(head))
		p += d * 0.36
		side = -side
		var at := p + Vector2(-d.y, d.x) * 0.035 * side
		if not _no_track(at.x, at.y):
			var w := to_global(Vector3(at.x, 0, at.y))
			tr.stamp("paw", NpcPrints.PADS.paw, w.x, w.z, _yaw(d), side, Vector2(0.85, 0.85))
			tracks += 1
	# the hare: bounds a metre apart, the long hind feet side by side ahead of the two small fore feet in line
	p = Vector2(rng.randf_range(-6.0, 6.0), -16.0)
	head = PI * 0.5 + rng.randf_range(-0.3, 0.3)
	while p.y < 16.0:
		head = clampf(head + rng.randf_range(-0.25, 0.25), PI * 0.5 - 0.8, PI * 0.5 + 0.8)
		var d := Vector2(cos(head), sin(head))
		p += d * rng.randf_range(0.8, 1.2)
		var n := Vector2(-d.y, d.x)
		var yaw := _yaw(d)
		for f in [[0.18, 0.09, 1.15], [0.18, -0.09, 1.15], [-0.1, 0.0, 0.6], [-0.26, 0.02, 0.6]]:
			var at: Vector2 = p + d * f[0] + n * f[1]
			if _no_track(at.x, at.y):
				continue
			var w := to_global(Vector3(at.x, 0, at.y))
			tr.stamp("paw", NpcPrints.PADS.paw, w.x, w.z, yaw, 1.0, Vector2.ONE * f[2])
			tracks += 1
	tr.ahead = 0.0
