class_name SnowTrails
extends Node3D
## Snow that really dents, after the Frost Kin snow system (80.lv, "Creating a Snow Deformation System for Large Terrains
## in Godot"). Three parts, all read by shaders/snow.gdshader through shader globals:
## - The trail map: 1024x1024 at 2.5 cm a texel, wrapped over the world like a tiled floor (25.6 m tiles; each texel
##   remembers which tile it was written for, so a trail never shows up again one tile over). A texel holds how deep it
##   was pressed (or how high the rim was pushed) and when, on the snow clock. The shader fades it from that time, so
##   trails fill back in over FILL seconds of snow clock (which runs faster in a storm) without ever being rewritten.
##   Feet stamp it on the CPU (NpcPrints.print_at on the yard terrain): a dent with a soft wall and a raised rim; a dent
##   only ever deepens and a rim never fills a dent. It is 16 chunks of 256x256 (a Texture2DArray): only the chunks that
##   changed are uploaded, at most 30 times a second.
## - The ground map: the yard terrain's height every 25 cm, rasterised from its triangles nearest-first over the first
##   frames, so the fine snow knows where the ground is without raycasts (and without hitting rocks or trees).
## - The ring: a 16 m square of snow at 8 cm a vertex round the camera, a little ahead of where it looks, moved in 40 cm
##   steps so its vertices stay on fixed world points. It sits on the ground map and dents for real; under it the
##   terrain sinks out of the way, and its edge dips under the terrain so the seam does not show. Past the ring the
##   terrain only shades the trails (snow.gdshader mode 1, out to 40 m).

const TILE := 25.6
const RES := 1024
const CHUNK := 256
const FILL := 120.0             ## seconds of snow clock for a trail to fill back in (the article's two minutes)
const CELL := 0.25              ## ground map spacing, metres
const HALF := 8.0               ## the ring reaches this far each way
const STEP := 0.4
const AHEAD := 3.0
const TRIS_PER_FRAME := 800
const DEPTH := {"boot": 0.05, "paw": 0.06, "yeti": 0.07, "hoof": 0.05, "hop": 0.06}
const RIM := 0.012
const SNOW_MATS := {"YardSnow": 0, "DriveSnow": 1, "DriveSlush": 2}   ## inn_yard.glb's snow surfaces the ring lies on
const EMPTY := Color(-1.5, 0, 0)   ## floor(-1.5) is no tile id

static var inst: SnowTrails = null

var clock := 0.0
var chunks: Array[Image] = []
var tex := Texture2DArray.new()
var ground: Image
var ground_tex: ImageTexture
var g_origin := Vector2.ZERO
var g_n := Vector2i.ZERO
var ring: MeshInstance3D
var inn: Node3D
var _tris := PackedVector3Array()
var _tri_at := 0
var _dirty := {}
var _up := 0.0
var _frame := 0
var _stamps := {}   ## kind -> [snow clock of each print], so NpcPrints.count_of still counts them


func _ready() -> void:
	inst = self
	top_level = true
	global_transform = Transform3D.IDENTITY
	for i in 16:
		var img := Image.create_empty(CHUNK, CHUNK, false, Image.FORMAT_RGF)
		img.fill(EMPTY)
		chunks.append(img)
	tex.create_from_images(chunks)
	RenderingServer.global_shader_parameter_set("snow_trail", tex)
	_globals(Vector2.ZERO, false)
	call_deferred("_find_terrain")


func _exit_tree() -> void:
	if inst == self:
		inst = null
		RenderingServer.global_shader_parameter_set("snow_ring", Vector4.ZERO)


func _find_terrain() -> void:
	inn = get_parent().get_node_or_null("Inn") as Node3D
	var meshes := get_tree().root.find_children("Yard_*", "MeshInstance3D", true, false)   # the terrain, berms, drive, bay and tracks
	if meshes.is_empty():
		return
	var box := AABB()
	var albedo := [Color("EEF2F8"), Color("EEF2F8"), Color("EEF2F8")]   # per kind of snow (SNOW_MATS)
	var buckets := []   # 4 m rings out from the camera: the snow nearest the keeper fills in first
	buckets.resize(64)
	for b in buckets.size():
		buckets[b] = PackedVector3Array()
	var from := _eye()
	for k in meshes.size():
		var mi := meshes[k] as MeshInstance3D
		var xf := mi.global_transform
		var b: AABB = xf * mi.get_aabb()
		box = b if k == 0 else box.merge(b)
		for s in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(s)
			if mat == null or not SNOW_MATS.has(mat.resource_name):
				continue
			var kind: int = SNOW_MATS[mat.resource_name]
			if mat is BaseMaterial3D:
				albedo[kind] = (mat as BaseMaterial3D).albedo_color
			var arr := mi.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			var n := idx.size() if idx.size() > 0 else v.size()
			for t in range(0, n - 2, 3):
				var a := xf * v[idx[t] if idx.size() > 0 else t]
				var c := xf * v[idx[t + 1] if idx.size() > 0 else t + 1]
				var d := xf * v[idx[t + 2] if idx.size() > 0 else t + 2]
				var bi := mini(int(Vector2(a.x - from.x, a.z - from.z).length() / 4.0), buckets.size() - 1)
				buckets[bi].append(a)
				buckets[bi].append(c)
				buckets[bi].append(d)
				buckets[bi].append(Vector3(kind, 0, 0))
	for b in buckets:
		_tris.append_array(b)
	g_origin = Vector2(box.position.x, box.position.z)
	g_n = Vector2i(ceili(box.size.x / CELL) + 1, ceili(box.size.z / CELL) + 1)
	ground = Image.create_empty(g_n.x, g_n.y, false, Image.FORMAT_RGBAF)
	ground_tex = ImageTexture.create_from_image(ground)
	RenderingServer.global_shader_parameter_set("snow_ground", ground_tex)
	RenderingServer.global_shader_parameter_set("snow_ground_info", Vector4(g_origin.x, g_origin.y, 1.0 / (g_n.x * CELL), 1.0 / (g_n.y * CELL)))
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/snow.gdshader")
	mat.set_shader_parameter("mode", 2)
	mat.set_shader_parameter("use_vertex_color", false)
	mat.set_shader_parameter("base_color", albedo[0])
	mat.set_shader_parameter("drive_color", albedo[1])
	mat.set_shader_parameter("slush_color", albedo[2])
	var plane := PlaneMesh.new()
	plane.size = Vector2(HALF * 2.0, HALF * 2.0)
	plane.subdivide_width = int(HALF * 2.0 / 0.08) - 1
	plane.subdivide_depth = plane.subdivide_width
	ring = MeshInstance3D.new()
	ring.name = "SnowRing"
	ring.mesh = plane
	ring.material_override = mat
	ring.layers = Fire.SNOW_LAYER
	ring.custom_aabb = AABB(Vector3(-HALF - 1.0, -20.0, -HALF - 1.0), Vector3(HALF * 2.0 + 2.0, 60.0, HALF * 2.0 + 2.0))   # the vertex shader lifts it onto the ground
	ring.visible = false
	add_child(ring)


func _eye() -> Vector3:
	var cam := get_viewport().get_camera_3d()
	return cam.global_position if cam else Vector3.ZERO


## Height of the top snow at the centre of every ground cell the triangles cover (2D barycentric per cell; the highest wins,
## so the tracks lie on the drive), and which snow it is (b: the drive, a: slush; premultiplied by the mask like the height).
func _raster(budget: int) -> void:
	var end := mini(_tri_at + budget * 4, _tris.size())
	var to_inn := inn.global_transform.affine_inverse() if inn else Transform3D.IDENTITY
	while _tri_at < end:
		var a := _tris[_tri_at]
		var b := _tris[_tri_at + 1]
		var c := _tris[_tri_at + 2]
		var kind := int(_tris[_tri_at + 3].x)
		_tri_at += 4
		var den := (b.z - c.z) * (a.x - c.x) + (c.x - b.x) * (a.z - c.z)
		if absf(den) < 1e-9:
			continue
		var i0 := maxi(floori((minf(a.x, minf(b.x, c.x)) - g_origin.x) / CELL - 0.5), 0)
		var i1 := mini(ceili((maxf(a.x, maxf(b.x, c.x)) - g_origin.x) / CELL - 0.5), g_n.x - 1)
		var j0 := maxi(floori((minf(a.z, minf(b.z, c.z)) - g_origin.y) / CELL - 0.5), 0)
		var j1 := mini(ceili((maxf(a.z, maxf(b.z, c.z)) - g_origin.y) / CELL - 0.5), g_n.y - 1)
		for j in range(j0, j1 + 1):
			var pz := g_origin.y + (j + 0.5) * CELL
			for i in range(i0, i1 + 1):
				var px := g_origin.x + (i + 0.5) * CELL
				var w1 := ((b.z - c.z) * (px - c.x) + (c.x - b.x) * (pz - c.z)) / den
				var w2 := ((c.z - a.z) * (px - c.x) + (a.x - c.x) * (pz - c.z)) / den
				var w3 := 1.0 - w1 - w2
				if w1 < -1e-4 or w2 < -1e-4 or w3 < -1e-4:
					continue
				if inn and _under_cabin(to_inn * Vector3(px, 0, pz)):
					continue   # the yard ground runs on under the cabin and porch: the ring there showed through the floorboards
				var h := w1 * a.y + w2 * b.y + w3 * c.y
				var was := ground.get_pixel(i, j)
				if was.g < 0.5 or h > was.r:
					ground.set_pixel(i, j, Color(h, 1.0, 1.0 if kind == 1 else 0.0, 1.0 if kind == 2 else 0.0))


## The cabin and its porch, in inn coordinates (Cabin_shell and Cabin_porch, a little padded).
static func _under_cabin(l: Vector3) -> bool:
	return absf(l.x) < 4.75 and l.z > -4.0 and l.z < 5.6


func _globals(centre: Vector2, live: bool) -> void:
	RenderingServer.global_shader_parameter_set("snow_ring", Vector4(centre.x, centre.y, HALF, 1.0 if live else 0.0))
	RenderingServer.global_shader_parameter_set("snow_trail_info", Vector4(TILE, clock, FILL, RES))


func _process(dt: float) -> void:
	clock += dt * (1.0 + 5.0 * float(GameState.n.get("storm", 0.0)))   # a storm fills the trails in many times faster
	_frame += 1
	if ground != null and _tri_at < _tris.size():
		_raster(TRIS_PER_FRAME)
		if _frame % 4 == 0 or _tri_at >= _tris.size():
			ground_tex.update(ground)
	var live := false
	var centre := Vector2.ZERO
	var cam := get_viewport().get_camera_3d()
	if ring != null and cam != null:
		var f := -cam.global_transform.basis.z
		f.y = 0.0
		var p := cam.global_position + (f.normalized() * AHEAD if f.length() > 0.01 else Vector3.ZERO)
		centre = Vector2(snappedf(p.x, STEP), snappedf(p.z, STEP))
		var g := (centre - g_origin) / CELL
		live = g.x > 0 and g.y > 0 and g.x < g_n.x and g.y < g_n.y and not _indoors(cam.global_position)
		ring.visible = live
		ring.global_position = Vector3(centre.x, 0.0, centre.y)
	_globals(centre, live)
	_up += dt
	if not _dirty.is_empty() and _up >= 1.0 / 30.0:
		for layer in _dirty:
			tex.update_layer(chunks[layer], layer)
		_dirty.clear()
		_up = 0.0


func _indoors(p: Vector3) -> bool:
	if inn == null:
		return false
	var l := inn.to_local(p)
	return absf(l.x) < 4.2 and l.z > -3.3 and l.z < 3.3


# ---------------------------------------------------------------- stamping

## A footprint of `kind` (NpcPrints.PADS) at world (x, z), toe along `yaw`, mirrored by `side`, scaled by `sc`.
func stamp(kind: String, pads: Array, x: float, z: float, yaw: float, side := 1.0, sc := 1.0) -> void:
	var depth: float = DEPTH.get(kind, 0.05)
	var c := cos(yaw)
	var s := sin(yaw)
	for p in pads:
		var dk: float = p[5] if p.size() > 5 else 1.0
		var lx: float = p[0] * side * sc
		var lz: float = p[1] * sc
		_dent(x + lx * c + lz * s, z - lx * s + lz * c, p[2] * sc, p[3] * sc, c, s, depth * dk)
	if not _stamps.has(kind):
		_stamps[kind] = []
	_stamps[kind].append(clock)


## An elliptic dent (half-axes a across, b along, turned by cos/sin c, s) with a soft wall and a pushed-up rim.
func _dent(wx: float, wz: float, a: float, b: float, c: float, s: float, d: float) -> void:
	var tpm := RES / TILE
	var r := maxf(a, b) * 1.5
	var rim := RIM * d / 0.05
	for gz in range(floori((wz - r) * tpm), floori((wz + r) * tpm) + 1):
		var dz := (gz + 0.5) / tpm - wz
		for gx in range(floori((wx - r) * tpm), floori((wx + r) * tpm) + 1):
			var dx := (gx + 0.5) / tpm - wx
			var u := (dx * c - dz * s) / a
			var v := (dx * s + dz * c) / b
			var q := sqrt(u * u + v * v)
			if q >= 1.5:
				continue
			var nd: float
			if q < 0.7:
				nd = -d
			elif q < 1.0:
				nd = -d * (1.0 - smoothstep(0.7, 1.0, q))
			else:
				nd = rim * sin((q - 1.0) / 0.5 * PI)
			_write(gx, gz, nd)


## The texel at global texel (gx, gz): [chunk, x, y, tile id].
func _texel(gx: int, gz: int) -> Array:
	var cx := posmod(gx, RES)
	var cz := posmod(gz, RES)
	return [(cz / CHUNK) * 4 + cx / CHUNK, cx % CHUNK, cz % CHUNK, posmod(floori(float(gx) / RES), 32) + posmod(floori(float(gz) / RES), 32) * 32]


## What the shader shows at that texel now (0 for another tile's texel or a filled-in one).
func _now(t: Array) -> float:
	var col: Color = chunks[t[0]].get_pixel(t[1], t[2])
	var sid := floorf(col.r)
	if absf(sid - t[3]) > 0.5:
		return 0.0
	return (col.r - sid - 0.5) * clampf(1.0 - (clock - col.g) / FILL, 0.0, 1.0)


func _write(gx: int, gz: int, nd: float) -> void:
	var t := _texel(gx, gz)
	var cur := _now(t)
	if nd < 0.0 and nd >= cur:
		return   # a dent only deepens
	if nd >= 0.0 and (cur < -0.0005 or nd <= cur):
		return   # a rim never fills a dent
	chunks[t[0]].set_pixel(t[1], t[2], Color(t[3] + 0.5 + nd, clock, 0.0))
	_dirty[t[0]] = true


## The trail depth at world (x, z), nearest texel.
func depth_at(x: float, z: float) -> float:
	var tpm := RES / TILE
	return _now(_texel(floori(x * tpm), floori(z * tpm)))


## Shovelled: the trails in world x0..x1, z0..z1 are gone.
func clear_rect(x0: float, x1: float, z0: float, z1: float) -> void:
	var tpm := RES / TILE
	for gz in range(floori(z0 * tpm), floori(z1 * tpm) + 1):
		for gx in range(floori(x0 * tpm), floori(x1 * tpm) + 1):
			var t := _texel(gx, gz)
			if _now(t) != 0.0:
				chunks[t[0]].set_pixel(t[1], t[2], EMPTY)
				_dirty[t[0]] = true


## One shovel bite (PorchSnow.carve): the trails go where the blade took all the snow (the inner 70% of its ellipse,
## half-length `l` along `fwd`, half-width `w` across). Where it only thinned the snow, the dent shrinks with it (mode 3).
func clear_bite(at: Vector3, fwd: Vector3, l: float, w: float) -> void:
	var tpm := RES / TILE
	var f := Vector2(fwd.x, fwd.z).normalized()
	for gz in range(floori((at.z - w) * tpm), floori((at.z + w) * tpm) + 1):
		for gx in range(floori((at.x - w) * tpm), floori((at.x + w) * tpm) + 1):
			var d := Vector2((gx + 0.5) / tpm - at.x, (gz + 0.5) / tpm - at.z)
			var a := d.dot(f) / l
			var b := (d.x * -f.y + d.y * f.x) / w
			if a * a + b * b >= 0.7:
				continue
			var t := _texel(gx, gz)
			if _now(t) != 0.0:
				chunks[t[0]].set_pixel(t[1], t[2], EMPTY)
				_dirty[t[0]] = true


## Prints of `kind` not yet filled in.
func live_count(kind: String) -> int:
	var times: Array = _stamps.get(kind, [])
	while not times.is_empty() and clock - float(times[0]) >= FILL:
		times.pop_front()
	return times.size()


## The ground height at world (x, z) from the ground map (NAN where the terrain has not been filled in).
func ground_at(x: float, z: float) -> float:
	var i := floori((x - g_origin.x) / CELL)
	var j := floori((z - g_origin.y) / CELL)
	if ground == null or i < 0 or j < 0 or i >= g_n.x or j >= g_n.y:
		return NAN
	var col := ground.get_pixel(i, j)
	return col.r if col.g > 0.5 else NAN


## --check: the ground map matches the terrain collider, a print dents with a rim, a rim does not fill it, it fills in
## with the snow clock, and a shovel clears it. "" or why it failed.
func check(at: Vector3) -> String:
	if ground == null:
		return "no yard snow found for the ground map"
	while _tri_at < _tris.size():
		_raster(100000)
	ground_tex.update(ground)
	var x := g_origin.x + (floorf((at.x - g_origin.x) / CELL) + 0.5) * CELL   # a ground cell centre
	var z := g_origin.y + (floorf((at.z - g_origin.y) / CELL) + 0.5) * CELL
	var h := ground_at(x, z)
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, 10, z), Vector3(x, -5, z)))
	if is_nan(h) or hit.is_empty() or not String(hit.collider.name).begins_with("Yard_terrain") or absf(hit.position.y - h) > 0.03:
		return "ground map %.3f at (%.2f, %.2f), terrain collider %s" % [h, x, z, "none" if hit.is_empty() else "%s %.3f" % [hit.collider.name, hit.position.y]]
	var saved := clock
	var before := live_count("boot")
	stamp("boot", NpcPrints.PADS.boot, at.x, at.z, 0.0)
	var heel := depth_at(at.x, at.z + 0.115)   # the heel pad sits .115 behind the centre (toe toward -z)
	var rim := depth_at(at.x + 0.058 * 1.25, at.z - 0.055)
	if heel > -0.04 or rim <= 0.0 or live_count("boot") != before + 1:
		return "a boot print pressed %.3f with a rim of %.3f" % [heel, rim]
	_write(floori(at.x * RES / TILE), floori((at.z + 0.115) * RES / TILE), 0.01)
	if depth_at(at.x, at.z + 0.115) > -0.04:
		return "a rim filled a dent"
	clock += FILL * 0.5
	var half := depth_at(at.x, at.z + 0.115)
	clock += FILL
	var gone := depth_at(at.x, at.z + 0.115)
	clock = saved
	if absf(half + 0.025) > 0.004 or gone != 0.0:
		return "a print did not fill in with the snow clock (%.3f at half, %.3f after)" % [half, gone]
	stamp("boot", NpcPrints.PADS.boot, at.x, at.z, 0.0)   # a shovel bite over the heel takes the heel, not the toe
	clear_bite(Vector3(at.x, 0, at.z + 0.115), Vector3.RIGHT, 0.12, 0.12)
	if depth_at(at.x, at.z + 0.115) != 0.0 or depth_at(at.x, at.z - 0.055) > -0.04:
		return "a shovel bite over the heel left %.3f there and %.3f at the toe" % [depth_at(at.x, at.z + 0.115), depth_at(at.x, at.z - 0.055)]
	_stamps["boot"].pop_back()
	clear_rect(at.x - 0.3, at.x + 0.3, at.z - 0.3, at.z + 0.3)
	if depth_at(at.x, at.z + 0.115) != 0.0:
		return "the shovel left the print"
	_stamps["boot"].pop_back()
	print("snow trails ok: ground map %dx%d, ring %d verts, a print %.3f deep, rim %.3f" % [g_n.x, g_n.y, (ring.mesh as PlaneMesh).subdivide_width + 2, heel, rim])
	return ""
