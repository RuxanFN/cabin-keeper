class_name PorchSnow
extends Node3D
## Snow piles up on the porch and the path through the night; shovel it (port PR 5; 1.0 "Snow piles up on the porch and the
## path", `SNOWCELLS`, `updateSnowCells`, `carveSnow`, `shovelSnowCell`, `saveSnow`/`resetSnow`, `startScoop`/`updateScoop`).
## A child of the inn: positions are the 1.0 cabin coordinates. Each cell is a lumpy heightfield (about 15 vertices a metre)
## and every vertex keeps its own snow level (`lv`, 0..1; a shovelled spot drops to SNOW_BARE below zero and fresh snow has to
## fill that in before any shows again). Everything is worked out from world position, so cells meet without seams.
## Hold E or left click with the shovel and look down at snow: the blade digs, lifts and tosses (`scoop`), and the bite is carved
## out where the blade went. `G.snow` keeps the levels (one base-36 character a vertex) for the next night; a blizzard buries
## the porch and path again.
## Shortcuts: plain vertex-coloured snow (1.0's `snowShader`, its powder grain and window light pooling come with the outside
## PR), no footprints pressed into it or NPC prints yet, the yard's drift heaps and the door drift are not here, and the
## notebook's progress bar and quest event are left to their PRs (progress shows as notes).

const FAR := 150.0   ## m from the camera: the snow is not redrawn (0.3 ms a frame all through town)
const AREA := {"porch": [-2.4, 4.45, 3.6, 5.1], "path": [1.8, 2.9, 5.375, 11.075]}   ## x0, x1, z0, z1 of each area
const SNOW_CLEAR := 0.15
const ALL_CLEAR := 0.95
const SNOW_BARE := -0.3
const SCOOP_PACE := 1.75
const SNOW_DEEP := SnowLook.SNOW
const SNOW_THIN := Color("C6D0E0")
const SNOW_PACKED := Color("C9D3E5")

var cells: Array[Dictionary] = []
var clear_area := {"porch": 1.0, "path": 1.0}
var clear_frac := 1.0
var _fall_acc := 0.0
var _next := 0   ## the cell the snow falls on next (_fall)
var _mat: StandardMaterial3D
var _scoop := {}
var _puff: GPUParticles3D
var _powder: GPUParticles3D
var bar: ShovelBar
var _last_area := "porch"
var _bite_t := -10.0         ## when the last bite cleared ground (the bar stays up 1.6 s after)
var _rng := RandomNumberGenerator.new()

## 2.0 shovelling feel (Kevin, 2026-12-12): the blade's load shows how deep the bite was and weighs the lift, the shovelful
## flies off as a real clump and lands on a bank beside the porch or path, thin bites scrape the bare boards (a damp patch
## shows where), cut edges stand up with a little lip, and at ALL CLEAR the porch roof's last snow slides off.
const BANKS := {"pathW": [1.05, 1.8, 5.2, 10.75], "pathE": [2.9, 3.65, 5.2, 10.75], "porchW": [-2.75, 1.05, 5.1, 5.85], "porchE": [3.65, 4.75, 5.1, 5.85]}
const BANK_STEP := 0.075     ## metres between bank vertices
const BANK_CAP := 0.42       ## how tall a bank gets, softly
const BANK_SIGMA := 0.26     ## how wide one shovelful spreads
const CLUMP_G := 9.0
const LIP_R := 1.35          ## the lip ring around a bite, in blade radii squared
const LIP_MAX := 1.2         ## a lip stands up to 20% over the snow's full height
var banks: Dictionary = {}   ## name: {x0, x1, z0, z1, nx, nz, acc: PackedFloat32Array, mi, dirty}
var _clumps: Array = []      ## [{node, p, v, t, T, vol}]
var _curtain: GPUParticles3D ## ALL CLEAR: the powder off the porch roof's edge, ...
var _cloud: GPUParticles3D   ## ... and where it lands
var slides := 0              ## for the check
var _dip_on := false
var _last_moved := 0.0


func _ready() -> void:
	add_to_group("snow")
	_rng.randomize()
	_mat = StandardMaterial3D.new()
	_mat.vertex_color_use_as_albedo = true
	_mat.roughness = 1.0
	_mat.emission_enabled = true
	_mat.emission = Color("0B1222")
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_build_under()
	for x in [-1.9, -0.9, 0.1, 1.1, 2.1, 3.1, 4.0]:
		_make_cell(x, 4.35, 0.9 if x == 4.0 else 1.0, 1.5, 0.075, "porch")
	var z := 5.85
	while z < 11.0:
		_make_cell(2.35, z, 1.1, 0.95, 0.0, "path")
		z += 0.95
	_build_puff()
	_build_slide()
	for k in BANKS:
		_make_bank(k)
	var home := Control.new()   # the bar's resting place; the HUD borrows it into the HOLD prompt (hud.gd show_prompt)
	home.visible = false
	home.name = "ShovelBarHome"
	add_child(home)
	bar = ShovelBar.new()
	bar.add_to_group("shovel_bar")
	bar.set_meta("home", home)
	home.add_child(bar)
	reset_snow()


## The dark space under the deck, so the gaps between boards read as shadow, not as the yard's snow.
func _build_under() -> void:
	var pm := PlaneMesh.new()
	pm.size = Vector2(6.85, 1.5)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("1E130D")
	m.roughness = 1.0
	pm.material = m
	var mi := MeshInstance3D.new()
	mi.name = "UnderDeck"
	mi.mesh = pm
	mi.position = Vector3(1.025, 0.04, 4.35)
	add_child(mi)


# ---------------------------------------------------------------- the noise 1.0 shapes the snow with

static func _hash(a: float, b: float) -> float:
	var v := sin(a * 127.1 + b * 311.7) * 43758.5453
	return v - floor(v)


static func _vn(a: float, b: float) -> float:
	var i := floorf(a)
	var j := floorf(b)
	var u := a - i
	var v := b - j
	var su := u * u * (3.0 - 2.0 * u)
	var sv := v * v * (3.0 - 2.0 * v)
	return lerpf(lerpf(_hash(i, j), _hash(i + 1, j), su), lerpf(_hash(i, j + 1), _hash(i + 1, j + 1), su), sv)


static func _wob(a: float, b: float) -> float:
	return (_vn(a * 2.1, b * 2.1) * 0.65 + _vn(a * 5.3 + 9.0, b * 5.3) * 0.35) * 2.0 - 1.0


func _make_cell(x: float, z: float, w: float, d: float, y0: float, area: String) -> void:
	var nx := maxi(6, roundi(w * 15.0))
	var nz := maxi(6, roundi(d * 15.0))
	var count := (nx + 1) * (nz + 1)
	var a: Array = AREA[area]
	var c := {"x": x, "z": z, "w": w, "d": d, "area": area, "nx": nx, "nz": nz, "lvl": 0.0, "dirty": true}
	for k in ["base", "patch", "lv", "disp", "pack", "px", "pz"]:
		var arr := PackedFloat32Array()
		arr.resize(count)
		c[k] = arr
	var cbase: PackedFloat32Array = c.base
	var cpatch: PackedFloat32Array = c.patch
	var cpx: PackedFloat32Array = c.px
	var cpz: PackedFloat32Array = c.pz
	for j in nz + 1:
		for i in nx + 1:
			var idx := j * (nx + 1) + i
			var lx := (float(i) / nx - 0.5) * w
			var lz := (float(j) / nz - 0.5) * d
			var wx := snappedf(x + lx, 0.0001)
			var wz := snappedf(z + lz, 0.0001)
			var edge := minf(minf(wx - a[0], a[1] - wx), minf(wz - a[2], a[3] - wz))
			var h := 0.14 + _wob(wx, wz) * 0.04 + (_hash(wx, wz) - 0.5) * 0.03
			if area == "porch":
				h += maxf(0.0, 3.95 - wz) * 0.18   # drifted up against the cabin wall
			cbase[idx] = maxf(0.02, h) * clampf(edge / 0.22 + (_wob(wz + 40.0, wx) - 0.2) * 0.45, 0.0, 1.0)   # a soft, ragged rim
			cpatch[idx] = clampf(0.5 + _wob(wx + 17.0, wz - 5.0) * 0.6, 0.0, 1.0)   # where a light dusting settles first
			var inner := absf(lx) < w / 2.0 - 0.01 and absf(lz) < d / 2.0 - 0.01   # shared edges stay put so cells meet
			cpx[idx] = lx + ((_hash(wx + 3.0, wz) - 0.5) * 0.035 if inner else 0.0)
			cpz[idx] = lz + ((_hash(wx, wz + 3.0) - 0.5) * 0.035 if inner else 0.0)
	var mesh := ArrayMesh.new()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _mat
	mi.position = Vector3(x, y0 + 0.004, z)
	mi.visible = false
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.layers = Fire.SNOW_LAYER   # off layer 1, so the damp-board decal under a bite does not grey the snow around it
	add_child(mi)
	c["mi"] = mi
	var tris := PackedInt32Array()
	for j in nz:
		for i in nx:
			var p0 := j * (nx + 1) + i
			tris.append_array([p0, p0 + 1, p0 + nx + 1, p0 + 1, p0 + nx + 2, p0 + nx + 1])
	c["tris"] = tris
	cells.append(c)


# ---------------------------------------------------------------- levels

static func vis_h(c: Dictionary, i: int, v := NAN) -> float:
	var lv: float = c.lv[i] if is_nan(v) else v
	var t: float = c.patch[i] * 0.4
	return 0.0 if lv <= t else c.base[i] * pow((lv - t) / (1.0 - t), 0.65)


## Fill one of a cell's per-vertex arrays in place (`as PackedFloat32Array` would fill a copy).
func _fill(c: Dictionary, key: String, v: float) -> void:
	var a: PackedFloat32Array = c[key]
	a.fill(v)


func _cell_level(c: Dictionary) -> float:
	var a := 0.0
	for v in c.lv:
		a += maxf(0.0, v)
	c.lvl = a / (c.lv as PackedFloat32Array).size()
	return c.lvl


func set_cell_level(c: Dictionary, v: float) -> void:
	_fill(c, "lv", v)
	_fill(c, "disp", v)
	_fill(c, "pack", 0.0)
	c.lvl = v
	c.dirty = true
	measure_clear()


## 1.0 snowedIn(): 0 (bare) to 1 (buried), the mean over the cells. Slows walkers.
func snowed_in() -> float:
	var a := 0.0
	for c in cells:
		a += c.lvl
	return a / cells.size()


## Where in `area` the most is left to dig.
func deepest(area: String) -> Vector3:
	var here := cells.filter(func(c): return c.area == area)
	var best: Dictionary = here.reduce(func(a, b): return b if b.ground - b.bare > a.ground - a.bare else a)
	return Vector3(best.x, 0.6, best.z)


## The first night's shovelling done for you (Wake.do_for_you).
func clear_all() -> void:
	for c in cells:
		set_cell_level(c, SNOW_BARE)
	GameState.n["snowClear"] = true
	_milestones()


func cell_at(x: float, z: float) -> Variant:
	for c in cells:
		if absf(x - c.x) < c.w / 2.0 and absf(z - c.z) < c.d / 2.0:
			return c
	return null


func _index(c: Dictionary, x: float, z: float) -> int:
	var i := roundi(clampf((x - c.x) / c.w + 0.5, 0.0, 1.0) * c.nx)
	var j := roundi(clampf((z - c.z) / c.d + 0.5, 0.0, 1.0) * c.nz)
	return j * (c.nx + 1) + i


func vis_at(c: Dictionary, x: float, z: float) -> bool:
	return vis_h(c, _index(c, x, z)) >= 0.012


func lvl_at(x: float, z: float) -> float:
	var c: Variant = cell_at(x, z)
	return 0.0 if c == null else c.lv[_index(c, x, z)]


## 1.0 measureClear(): the share of the ground where the snow is down to bare boards and stones.
func measure_clear() -> float:
	for c in cells:
		_count(c)
	return _sum_clear()


func _count(c: Dictionary) -> void:
	c.ground = 0
	c.bare = 0
	for i in (c.lv as PackedFloat32Array).size():
		if c.base[i] < 0.03:
			continue
		c.ground += 1
		if vis_h(c, i) < 0.012:
			c.bare += 1


func _sum_clear() -> float:
	var n := {"porch": 0, "path": 0}
	var k := {"porch": 0, "path": 0}
	for c in cells:
		n[c.area] += c.ground
		k[c.area] += c.bare
	for a in n:
		clear_area[a] = float(k[a]) / n[a] if n[a] > 0 else 1.0
	clear_frac = float(k.porch + k.path) / maxi(1, n.porch + n.path)
	return clear_frac


func _milestones() -> Dictionary:
	var nn: Dictionary = GameState.n
	if not nn.get("snowMs"):
		nn["snowMs"] = {}
	var ms: Dictionary = nn.snowMs
	for a in clear_area:
		var f: float = clear_area[a]
		var q := 4 if f >= ALL_CLEAR else int(floor(f * 4.0))
		if not ms.has(a) or (f < 0.75 and q < int(ms[a])):
			ms[a] = q   # snowed back in: the callouts can come again
	return ms


## 1.0 saveSnow(): the levels, one base-36 character a vertex.
func save_snow() -> void:
	var out := []
	for c in cells:
		var s := ""
		for v in c.lv:
			var k := roundi(clampf(v, 0.0, 1.0) * 35.0)
			s += "0123456789abcdefghijklmnopqrstuvwxyz"[k]
		out.append(s)
	GameState.g["snow"] = out
	var bk := {}
	for k in banks:   # the banks, one base-36 character a vertex, 0..BANK_CAP*2 of piled snow
		var s := ""
		for v in banks[k].acc:
			s += "0123456789abcdefghijklmnopqrstuvwxyz"[roundi(clampf(v / (BANK_CAP * 2.0), 0.0, 1.0) * 35.0)]
		bk[k] = s
	GameState.g["snowBanks"] = bk


## 1.0 resetSnow(): a night starts with the snow left at dawn, or porch .25 and path .45 (.1 with the path upgrade) after a
## blizzard or on a new save.
func reset_snow() -> void:
	var fresh := 0.1 if GameState.has_up("path") else 0.45
	var saved = GameState.g.get("snow")
	var keep: bool = GameState.n.get("event", "") != "blizzard" and saved is Array and (saved as Array).size() == cells.size()
	if keep:
		for i in cells.size():
			keep = keep and str(saved[i]).length() == (cells[i].lv as PackedFloat32Array).size()
	for i in cells.size():
		var c := cells[i]
		if not keep:
			set_cell_level(c, 0.25 if c.area == "porch" else fresh)
			continue
		var s: String = saved[i]
		var clv: PackedFloat32Array = c.lv
		var cdisp: PackedFloat32Array = c.disp
		for k in s.length():
			var v := "0123456789abcdefghijklmnopqrstuvwxyz".find(s[k]) / 35.0
			clv[k] = v
			cdisp[k] = v
		_fill(c, "pack", 0.0)
		_cell_level(c)
		c.dirty = true
	_load_banks(keep)
	measure_clear()
	GameState.n["snowClear"] = clear_frac >= ALL_CLEAR
	GameState.n["snowMs"] = null
	_milestones()


func _exit_tree() -> void:
	if not cells.is_empty() and GameState.g.has("snow"):
		save_snow()


# ---------------------------------------------------------------- the frame

func _process(dt: float) -> void:
	_fall(dt)
	var cam := get_viewport().get_camera_3d()
	if cam and cam.global_position.distance_squared_to(global_position) > FAR * FAR:
		return   # it still piles up; what changed is drawn on the way back
	_update_scoop(dt)
	_update_bar()
	var moved_any := false
	for c in cells:
		if c.dirty or c.get("easing", true):
			c.easing = _draw_cell(c, dt)
			moved_any = c.easing or moved_any
	_update_clumps(dt)
	for k in banks:
		if banks[k].dirty:
			_draw_bank(banks[k])


## 1.0 updateSnowCells: fresh snow settles. It drifts in unevenly (the hollows fill first) and is slow to stick to boards
## you have just shovelled. Each cell once a second, one after the other: all at once made a slow frame every second.
func _fall(dt: float) -> void:
	var n: Dictionary = GameState.n
	var ev: String = n.get("event", "")
	var rate := 0.0 if n.get("snowStop", false) else 0.0022 * (2.6 if ev == "blizzard" else (0.25 if ev == "calm" else (1.6 if ev == "drift" else 1.0)))
	if GameState.ui_open:
		return
	_fall_acc += dt
	var cam := get_viewport().get_camera_3d()
	var slow := 8.0 if cam and cam.global_position.distance_squared_to(global_position) > FAR * FAR else 1.0   # nobody to see it: each cell once in 8 s, eight times as much
	rate *= slow
	var each := slow / cells.size()
	var round_done := false
	while _fall_acc >= each:
		_fall_acc -= each
		var c := cells[_next]
		_next = (_next + 1) % cells.size()
		round_done = round_done or _next == 0
		if rate > 0.0:
			var add: float = rate * (0.5 if c.area == "path" and GameState.has_up("path") else 1.0) * (0.7 if c.area == "porch" else 1.0)
			var lv: PackedFloat32Array = c.lv
			var pack: PackedFloat32Array = c.pack
			for i in lv.size():
				lv[i] = maxf(lv[i], minf(1.0, lv[i] + add * (1.35 - 0.7 * c.patch[i])))   # a cut's lip (over 1) is not pulled down
				if pack[i] > 0.0:
					pack[i] = maxf(0.0, pack[i] - add * 3.0)   # fresh snow covers old footprints
			c.dirty = true
			_cell_level(c)
		_count(c)
	if not round_done:
		return
	var f := _sum_clear()
	if n.get("snowClear", false) and f < 0.75:
		n["snowClear"] = false
	_milestones()


## 1.0 drawSnowCell: ease the shown level toward the real one, lay the heightfield, colour it, light it.
func _draw_cell(c: Dictionary, dt: float) -> bool:
	var k := minf(1.0, dt * 10.0)
	var lv: PackedFloat32Array = c.lv
	var disp: PackedFloat32Array = c.disp
	var moved := false
	for i in lv.size():
		var d0 := disp[i]
		var d := d0 + (lv[i] - d0) * k if absf(lv[i] - d0) > 0.01 else lv[i]   # a second's snowfall is under a millimetre: laid at once, one redraw
		disp[i] = d
		if absf(d - d0) > 1e-4:
			moved = true
	if not (moved or c.dirty):
		return false
	var nx: int = c.nx
	var nz: int = c.nz
	var count := lv.size()
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	verts.resize(count)
	cols.resize(count)
	uvs.resize(count)
	var hs := PackedFloat32Array()
	hs.resize(count)
	var any := false
	for i in count:
		var t: float = c.patch[i] * 0.4
		var dd := disp[i]
		var cover := 0.0 if dd <= t else (dd - t) / (1.0 - t)
		var h: float = c.base[i] * pow(cover, 0.65)
		var y := -0.07 if h < 0.012 else h   # too thin to show: tuck it under the boards, so a patch's edge is ragged
		any = any or h >= 0.012
		hs[i] = y
		verts[i] = Vector3(c.px[i], y, c.pz[i])
		var th := clampf(dd * 2.2, 0.0, 1.0)
		var pk: float = c.pack[i] * 0.8
		cols[i] = SNOW_THIN.lerp(SNOW_DEEP, th).lerp(SNOW_PACKED, pk)
		uvs[i] = Vector2((c.x + c.px[i]) / 1.6, (c.z + c.pz[i]) / 1.6)
	var norms := PackedVector3Array()
	norms.resize(count)
	var sx: float = c.w / nx
	var sz: float = c.d / nz
	for j in nz + 1:
		for i in nx + 1:
			var idx := j * (nx + 1) + i
			var hl := hs[idx - 1] if i > 0 else hs[idx]
			var hr := hs[idx + 1] if i < nx else hs[idx]
			var hu := hs[idx - (nx + 1)] if j > 0 else hs[idx]
			var hd := hs[idx + (nx + 1)] if j < nz else hs[idx]
			norms[idx] = Vector3((hl - hr) / (sx * (2.0 if 0 < i and i < nx else 1.0)), 1.0, (hu - hd) / (sz * (2.0 if 0 < j and j < nz else 1.0))).normalized()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = c.tris
	var mesh: ArrayMesh = c.mi.mesh
	mesh.clear_surfaces()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	c.dirty = false
	c.mi.visible = any
	return true


# ---------------------------------------------------------------- digging

## 1.0 carveSnow: one shovelful, a blade-wide bite deepest in the middle. Thin snow comes up in one pass. Returns how much
## came up. `x`, `z` are inn coordinates, `yaw` the keeper's heading.
func carve(x: float, z: float, yaw: float) -> float:
	var fx := -sin(yaw)
	var fz := -cos(yaw)
	var W := 0.62
	var L := 0.5   # half-width across the blade, half-length along the throw
	var moved := 0.0
	for c in cells:
		if absf(x - c.x) > c.w / 2.0 + W + 0.1 or absf(z - c.z) > c.d / 2.0 + W + 0.1:
			continue
		var hit := false
		var lv: PackedFloat32Array = c.lv
		var cpack: PackedFloat32Array = c.pack
		for i in lv.size():
			var dx: float = c.x + c.px[i] - x
			var dz: float = c.z + c.pz[i] - z
			var a := dx * fx + dz * fz
			var b := dx * -fz + dz * fx
			var r := pow(a / L, 2.0) + pow(b / W, 2.0)
			if r > 1.0:
				if r < LIP_R and lv[i] > SNOW_CLEAR:   # 2.0: the blade shoves a little up into the wall it leaves
					lv[i] = minf(LIP_MAX, lv[i] + 0.1 * (1.0 - (r - 1.0) / (LIP_R - 1.0)))
					hit = true
				continue
			var take := 1.0 if r < 0.88 else (1.0 - r) / 0.12   # 2.0: a crisp wall (1.0 sloped from r .7)
			var after := maxf(0.0, lv[i] - take)
			if after < SNOW_CLEAR:
				after = SNOW_BARE
			moved += (lv[i] - after) * c.base[i]
			lv[i] = after
			cpack[i] = 0.0
			hit = true
		if hit:
			c.dirty = true
			_cell_level(c)
	if moved > 0.0 and SnowTrails.inst:   # the snow the blade lifted takes its part of any footprint with it; the rest of a print stays
		var inn3 := get_parent() as Node3D   # x, z, yaw are inn coordinates
		SnowTrails.inst.clear_bite(inn3.to_global(Vector3(x, 0, z)), inn3.global_basis * Vector3(fx, 0, fz), L, W)
	return moved


## 1.0 shovelSnowCell: a bite, then the progress callouts and the rewards.
func shovel_at(at: Vector3, yaw: float) -> float:
	var c: Variant = cell_at(at.x, at.z)
	var area: String = c.area if c != null else "path"
	var f0: float = clear_area[area]
	var moved := carve(at.x, at.z, yaw)
	_last_moved = moved
	_last_area = area
	measure_clear()
	var f: float = clear_area[area]
	if f - f0 > 0.001:
		bar.bump()
		_bite_t = Time.get_ticks_msec() / 1000.0
	var ms := _milestones()
	var n: Dictionary = GameState.n
	if moved > 0.001:
		n["scoops"] = int(n.get("scoops", 0)) + 1
	var q := 4 if f >= ALL_CLEAR else int(floor(f * 4.0))
	if q > int(ms[area]) and q < 4:
		ms[area] = q   # a quarter, half, three quarters of this section
		bar.bump()
	if q == 4 and int(ms[area]) < 4:
		ms[area] = 4   # this section is done
		_coins(2)
		_note("The %s is clear." % area)
		bar.bump()
		for k in cells:
			if k.area == area:
				_fill(k, "lv", SNOW_BARE)   # the last specks go with it
				_fill(k, "pack", 0.0)
				k.dirty = true
				_cell_level(k)
		measure_clear()
	if not n.get("snowClear", false) and int(ms.porch) == 4 and int(ms.path) == 4:
		n["snowClear"] = true
		var first: bool = not n.get("clearPaid", false)
		n["clearPaid"] = true
		_coins(5 if first else 2)
		bar.bump()
		_note("The porch and path are clear" + (": guests will rate the cabin higher" if first else " again"))
		Quests.event("clear")
		_all_clear_fx()
	return moved + f - f0


func _coins(k: int) -> void:
	GameState.g["coins"] = int(GameState.g.coins) + k
	GameState.g["earned"] = int(GameState.g.get("earned", 0)) + k
	get_tree().call_group("hud", "coin_fly", k)   # 1.0 coinFly


func _note(text: String) -> void:
	get_tree().call_group("hud", "note", text)


## 1.0 scoopAim: where the blade bites, the ground point under the crosshair, or null when you are not looking down at
## something close. In inn coordinates.
func scoop_aim() -> Variant:
	var p := get_tree().get_first_node_in_group("player")
	if p == null:
		return null
	var cam := p.cam as Camera3D
	var o := cam.global_position
	var d := -cam.global_basis.z
	if d.y > -0.05:
		return null
	var t := (o.y - 0.06) / -d.y
	if t > 3.4:
		return null
	return to_local(o + d * t)


## 1.0 snowUnderAim: the cell with visible snow somewhere under the blade (bare boards: no).
func snow_under_aim() -> Variant:
	var p := get_tree().get_first_node_in_group("player") as Node3D
	var a: Variant = scoop_aim()
	if p == null or a == null or not Fire.outside_at(to_local(p.global_position).x, to_local(p.global_position).z):
		return null
	var yaw := p.rotation.y
	var rx := cos(yaw)
	var rz := -sin(yaw)
	var fx := -sin(yaw)
	var fz := -cos(yaw)
	for of in [[0, 0], [-0.35, 0], [0.35, 0], [0, 0.25], [0, -0.25], [-0.35, 0.25], [0.35, 0.25]]:
		var x: float = a.x + rx * of[0] + fx * of[1]
		var z: float = a.z + rz * of[0] + fz * of[1]
		var c: Variant = cell_at(x, z)
		if c != null and vis_at(c, x, z):
			return c
	return null


## Hold E or left click with the shovel: it keeps digging wherever you look (1.0 holdShovel).
func _hold_shovel() -> void:
	var n: Dictionary = GameState.n
	if not Usable.tool_held(get_tree()) or GameState.ui_open:
		return
	if not GameState.g.get("hasShovel", false) or n.get("crate") or Hands.cat_in_arms():
		return
	if snow_under_aim() == null:
		return
	if n.get("sel") != "shovel" or n.get("handsFree", false):
		n["sel"] = "shovel"
		n["handsFree"] = false
	if _scoop.is_empty():
		n["clickUsed"] = true   # this click dug, so letting go does not also use what you look at (1.0 shovelPress)
	start_scoop()


func start_scoop() -> void:
	if not _scoop.is_empty():
		return
	_scoop = {"t": 0.0, "at": scoop_aim(), "dug": false, "tossed": false}
	_scoop["load"] = load_at(_scoop.at) if _scoop.at != null else 0.5


## 2.0: how full the blade comes up, 0 (a dusting) to 1 (a heavy shovelful): the mean snow height under the blade.
func load_at(at: Vector3) -> float:
	var sum := 0.0
	var k := 0
	for of in [[0.0, 0.0], [-0.3, 0.0], [0.3, 0.0], [0.0, 0.25], [0.0, -0.25]]:
		var c: Variant = cell_at(at.x + of[0], at.z + of[1])
		if c != null:
			sum += vis_h(c, _index(c, at.x + of[0], at.z + of[1]))
		k += 1
	return clampf(sum / k / 0.2, 0.0, 1.0)


## 1.0 updateScoop: dig at .14, toss at .42, done at .8 (scaled by SCOOP_PACE).
func _update_scoop(dt: float) -> void:
	var hands := _hands()
	if _scoop.is_empty():
		_hold_shovel()
		if hands:
			hands.scoop = {}
		return
	var heavy: float = _scoop.load
	var lifting: bool = _scoop.t > 0.14 and _scoop.t < 0.46
	_scoop.t += dt * SCOOP_PACE * (lerpf(1.15, 0.72, heavy) if lifting else 1.0)   # 2.0: a full blade comes up slower, a dusting flicks
	if hands:
		hands.scoop = {"t": _scoop.t, "load": heavy}
	_dip(sin(PI * clampf((_scoop.t - 0.14) / 0.36, 0.0, 1.0)) * heavy)
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if not _scoop.dug and _scoop.t > 0.14:
		_scoop.dug = true
		Sfx.play("shovel_dig", null, lerpf(0.7, 1.0, heavy))   # as the blade goes in; the throw has its own
		if _scoop.at != null:
			_snow_puff(Vector3(_scoop.at.x, 0.1, _scoop.at.z), 6 + roundi(lvl_at(_scoop.at.x, _scoop.at.z) * 10.0))
	if not _scoop.tossed and _scoop.t > 0.42:
		_scoop.tossed = true
		_last_moved = 0.0
		var bite = null
		if p and _scoop.at != null:
			bite = _scoop.at
		elif p:   # no aim point: an even scoop of the cell the keeper stands in
			var q := to_local(p.global_position)
			if cell_at(q.x, q.z) != null:
				bite = Vector3(q.x, 0, q.z)
		if bite != null:
			shovel_at(bite, p.rotation.y)
			if _last_moved > 0.001:
				_throw(bite, p, _last_moved)
				Sfx.play("shovel_toss", null, lerpf(0.5, 1.0, heavy))
				_scrape(bite, p.rotation.y, heavy)
	if _scoop.t > 0.8:
		_scoop = {}
		_dip(0.0)
		_hold_shovel()


## 1.0's prompt: with the shovel owned, outside, mid-dig, over snow, or within 1.6 s of a bite (`G.hasShovel && isOutside() &&
## (MG.scoop || snowUnderAim() || snowBarFx...)`), the HUD shows HOLD with this bar when nothing usable is under the crosshair.
func _update_bar() -> void:
	var on := false
	if GameState.g.get("hasShovel", false):
		var c: Variant = snow_under_aim()   # null indoors
		if c != null:
			_last_area = c.area
		on = not _scoop.is_empty() or c != null or Time.get_ticks_msec() / 1000.0 - _bite_t < 1.6
	bar.set_state(_last_area, clear_area[_last_area], on)


func _hands() -> Hands:
	var p := get_tree().get_first_node_in_group("player")
	return p.hands if p and "hands" in p else null


## A shovelful landing: crumbs that hop and fall, in a low breath of powder.
func _build_puff() -> void:
	_puff = Fx.crumbs(34, 0.8, 0.013, Fx.snow_crumb())
	var pm := _puff.process_material as ParticleProcessMaterial
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.1
	pm.spread = 60.0
	pm.initial_velocity_min = 0.5
	pm.initial_velocity_max = 1.7
	pm.gravity = Vector3(0, -6.0, 0)
	add_child(_puff)
	_powder = Fx.powder(12, 1.1, 0.24)
	pm = _powder.process_material as ParticleProcessMaterial
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.12
	pm.spread = 75.0
	pm.initial_velocity_min = 0.2
	pm.initial_velocity_max = 0.7
	pm.damping_min = 0.6
	pm.damping_max = 1.0
	add_child(_powder)


func _snow_puff(at: Vector3, n: int) -> void:
	for p: GPUParticles3D in [_puff, _powder]:
		p.position = at
		p.amount_ratio = clampf(n / 16.0, 0.35, 1.0)
		p.restart()


# ---------------------------------------------------------------- 2.0 shovelling feel

## The view sinks a touch under a full blade (camera v_offset, as chopping's shake: the view itself never turns).
func _dip(k: float) -> void:
	var p := get_tree().get_first_node_in_group("player")
	var cam: Camera3D = p.cam as Camera3D if p and "cam" in p else null
	if cam == null or (k <= 0.0 and not _dip_on):
		return
	_dip_on = k > 0.0
	cam.v_offset = -0.03 * k * GameState.sway()


## Where a shovelful goes: off the side the keeper swings to (the right), onto the nearest bank beside the porch or path.
func bank_target(at: Vector3, yaw: float) -> Vector3:
	var rx := cos(yaw)
	var j := _rng.randf_range(-0.18, 0.18)
	if at.z > AREA.path[2]:   # the path: its west or east bank, whichever the swing faces (or the nearer, side-on)
		var west := Vector3(1.425, 0, clampf(at.z + j, 5.5, 10.5))
		var east := Vector3(3.275, 0, clampf(at.z + j, 5.5, 10.5))
		if absf(rx) > 0.3:
			return east if rx > 0.0 else west
		return west if at.x < 2.35 else east
	var x := clampf(at.x + j, -2.5, 4.5)
	if x > 0.85 and x < 3.85:   # in front of the path mouth: off to whichever side is nearer
		x = 0.8 if x < 2.35 else 3.9
	return Vector3(x, 0, 5.475)


func _clump_proto() -> Node3D:
	if has_meta("clump"):
		return get_meta("clump")
	var src := Hands.clone_item("Item_snowload")   # the shovelful built in Blender for the held shovel
	if src == null:
		return null
	var holder := Node3D.new()
	holder.add_child(src)
	var box := AABB()
	var first := true
	for mi in src.find_children("*", "MeshInstance3D", true, false) + ([src] if src is MeshInstance3D else []):
		var b: AABB = (mi as MeshInstance3D).get_aabb()
		b = _rel_to(mi, src) * b
		box = b if first else box.merge(b)
		first = false
	src.position = -box.get_center()   # spin about its middle
	var sz := maxf(box.size.x, maxf(box.size.y, box.size.z))
	holder.set_meta("size", sz if sz > 0.001 else 0.3)
	set_meta("clump", holder)
	return holder


static func _rel_to(n: Node3D, top: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var o: Node = n
	while o and o != top:
		t = (o as Node3D).transform * t
		o = o.get_parent()
	return t


## The shovelful leaves the blade from just right of the view and arcs onto its bank.
func _throw(bite: Vector3, p: Node3D, moved: float) -> void:
	var proto := _clump_proto()
	var cam: Camera3D = p.cam as Camera3D if "cam" in p else null
	if proto == null or cam == null:
		return
	var from := to_local(cam.global_position + cam.global_basis.x * 0.3 - cam.global_basis.y * 0.25 - cam.global_basis.z * 0.55)
	var to := bank_target(bite, p.rotation.y)
	var T := 0.38 + from.distance_to(to) * 0.06
	var g := Vector3(0, -CLUMP_G, 0)
	var node := proto.duplicate() as Node3D
	var vol := moved * 0.0045   # m^3: each snow vertex stands for about 6.7 cm square
	node.scale = Vector3.ONE * clampf(0.16 + vol * 1.6, 0.14, 0.42) / float(proto.get_meta("size"))
	node.position = from
	add_child(node)
	_clumps.append({"node": node, "p": from, "v": (to - from) / T - 0.5 * g * T, "t": 0.0, "T": T, "vol": vol,
		"spin": Vector3(_rng.randf_range(-6, 6), _rng.randf_range(-4, 4), _rng.randf_range(-6, 6))})


func _update_clumps(dt: float) -> void:
	for i in range(_clumps.size() - 1, -1, -1):
		var c: Dictionary = _clumps[i]
		c.t += dt
		c.v += Vector3(0, -CLUMP_G, 0) * dt
		c.p += c.v * dt
		var node: Node3D = c.node
		node.position = c.p
		node.rotation += c.spin * dt
		if c.t >= c.T:
			var at: Vector3 = c.p
			deposit(at.x, at.z, c.vol)
			if not c.has("slide"):
				_snow_puff(Vector3(at.x, bank_h(at.x, at.z) + 0.05, at.z), 8 + roundi(c.vol * 60.0))
			elif not _cloud.emitting:
				_cloud.restart()
			var inn3 := get_parent() as Node3D
			Sfx.play("snow_thump", inn3.to_global(at) if inn3 else null, clampf(0.55 + c.vol * 3.0, 0.55, 1.0), _rng.randf_range(0.9, 1.1))
			node.queue_free()
			_clumps.remove_at(i)


func _make_bank(k: String) -> void:
	var r: Array = BANKS[k]
	var nx := roundi((r[1] - r[0]) / BANK_STEP)
	var nz := roundi((r[3] - r[2]) / BANK_STEP)
	var acc := PackedFloat32Array()
	acc.resize((nx + 1) * (nz + 1))
	var tris := PackedInt32Array()
	for j in nz:
		for i in nx:
			var p0 := j * (nx + 1) + i
			tris.append_array([p0, p0 + 1, p0 + nx + 1, p0 + 1, p0 + nx + 2, p0 + nx + 1])
	var mi := MeshInstance3D.new()
	mi.name = "Bank_" + k
	mi.mesh = ArrayMesh.new()
	mi.material_override = _mat
	mi.layers = Fire.SNOW_LAYER
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	add_child(mi)
	banks[k] = {"x0": r[0], "x1": r[1], "z0": r[2], "z1": r[3], "nx": nx, "nz": nz, "acc": acc, "tris": tris, "mi": mi, "dirty": true}


## A bank's shown height at a vertex: piled snow eases toward BANK_CAP, and tapers to nothing at the strip's rim.
func _bank_vh(b: Dictionary, i: int, j: int) -> float:
	var a: float = b.acc[j * (b.nx + 1) + i]
	if a <= 0.0005:
		return 0.0
	var wx: float = lerpf(b.x0, b.x1, float(i) / b.nx)
	var wz: float = lerpf(b.z0, b.z1, float(j) / b.nz)
	var edge := minf(minf(wx - b.x0, b.x1 - wx), minf(wz - b.z0, b.z1 - wz))
	var h := BANK_CAP * (1.0 - exp(-a / BANK_CAP)) * (1.0 + _wob(wx * 1.7, wz * 1.7) * 0.18)
	return h * clampf(edge / 0.2, 0.0, 1.0)


func bank_h(x: float, z: float) -> float:
	for k in banks:
		var b: Dictionary = banks[k]
		if x >= b.x0 and x <= b.x1 and z >= b.z0 and z <= b.z1:
			return _bank_vh(b, roundi((x - b.x0) / (b.x1 - b.x0) * b.nx), roundi((z - b.z0) / (b.z1 - b.z0) * b.nz))
	return 0.0


## A shovelful lands: its snow spreads in a soft heap, longer along the bank than across it.
func deposit(x: float, z: float, vol: float) -> void:
	for k in banks:
		var b: Dictionary = banks[k]
		if x < b.x0 - 0.6 or x > b.x1 + 0.6 or z < b.z0 - 0.6 or z > b.z1 + 0.6:
			continue
		var along_x: bool = (b.x1 - b.x0) > (b.z1 - b.z0)
		var sa := BANK_SIGMA * 1.5
		var sc := BANK_SIGMA
		var amp := vol / (PI * sa * sc) * 2.4   # thrown snow lands loose and fluffed up, two to three times the room it took packed
		var acc: PackedFloat32Array = b.acc
		for j in b.nz + 1:
			for i in b.nx + 1:
				var dx: float = lerpf(b.x0, b.x1, float(i) / b.nx) - x
				var dz: float = lerpf(b.z0, b.z1, float(j) / b.nz) - z
				var r := pow(dx / (sa if along_x else sc), 2.0) + pow(dz / (sc if along_x else sa), 2.0)
				if r < 9.0:
					var idx: int = j * (b.nx + 1) + i
					if _blocked(x + dx, z + dz):   # the chopping block, the telescope, the sign, a crate: no snow inside them
						acc[idx] = 0.0
					else:
						acc[idx] = minf(BANK_CAP * 2.0, acc[idx] + amp * exp(-r))
		b.dirty = true


## Something solid stands here above the yard snow (props, posts, the deck's edge): a ray down from head height hits it.
## Bodies that move (the keeper, guests) do not count.
func _blocked(x: float, z: float) -> bool:
	var inn3 := get_parent() as Node3D
	if inn3 == null or not is_inside_tree():
		return false
	var space := get_world_3d().direct_space_state
	var top := inn3.to_global(Vector3(x, 2.0, z))
	var q := PhysicsRayQueryParameters3D.create(top, inn3.to_global(Vector3(x, -0.3, z)))
	for i in 4:
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			return false
		if hit.collider is CharacterBody3D or hit.collider is RigidBody3D:
			q.exclude = q.exclude + [hit.rid]
			continue
		return inn3.to_local(hit.position).y > 0.02
	return false


func _draw_bank(b: Dictionary) -> void:
	b.dirty = false
	var nx: int = b.nx
	var nz: int = b.nz
	var count := (nx + 1) * (nz + 1)
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var hs := PackedFloat32Array()
	verts.resize(count)
	cols.resize(count)
	hs.resize(count)
	var any := false
	for j in nz + 1:
		for i in nx + 1:
			var idx := j * (nx + 1) + i
			var h := _bank_vh(b, i, j)
			any = any or h > 0.02
			var wx: float = lerpf(b.x0, b.x1, float(i) / nx)
			var wz: float = lerpf(b.z0, b.z1, float(j) / nz)
			hs[idx] = h
			verts[idx] = Vector3(wx, h - 0.09, wz)   # the foot sinks into the yard snow (its surface is about y -0.06 here)
			cols[idx] = SNOW_THIN.lerp(SNOW_DEEP, clampf(h * 6.0, 0.0, 1.0))
	var norms := PackedVector3Array()
	norms.resize(count)
	for j in nz + 1:
		for i in nx + 1:
			var idx := j * (nx + 1) + i
			var hl := hs[idx - 1] if i > 0 else hs[idx]
			var hr := hs[idx + 1] if i < nx else hs[idx]
			var hu := hs[idx - (nx + 1)] if j > 0 else hs[idx]
			var hd := hs[idx + (nx + 1)] if j < nz else hs[idx]
			norms[idx] = Vector3((hl - hr) / (BANK_STEP * 2.0), 1.0, (hu - hd) / (BANK_STEP * 2.0)).normalized()
	var mesh: ArrayMesh = b.mi.mesh
	mesh.clear_surfaces()
	b.mi.visible = any
	if not any:
		return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = b.tris
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)


## The banks stay from night to night (G.snowBanks); a blizzard buries them into the yard.
func _load_banks(keep: bool) -> void:
	var saved = GameState.g.get("snowBanks")
	for k in banks:
		var b: Dictionary = banks[k]
		var acc: PackedFloat32Array = b.acc
		acc.fill(0.0)
		if keep and saved is Dictionary and str(saved.get(k, "")).length() == acc.size():
			var s: String = saved[k]
			for i in s.length():
				acc[i] = "0123456789abcdefghijklmnopqrstuvwxyz".find(s[i]) / 35.0 * BANK_CAP * 2.0
		b.dirty = true


## A thin bite drags the blade over the bare boards (or path stones): a rasp, and a damp patch that fades.
func _scrape(at: Vector3, yaw: float, heavy: float) -> void:
	var inn3 := get_parent() as Node3D
	var porch: bool = at.z < AREA.path[2]
	if heavy < 0.55:
		Sfx.play("shovel_scrape", inn3.to_global(at) if inn3 else null, lerpf(0.9, 0.5, heavy), (1.0 if porch else 1.25) * _rng.randf_range(0.94, 1.06))
	var d := Decal.new()
	d.texture_albedo = _damp_tex()
	d.size = Vector3(1.15, 0.3, 0.85)
	d.cull_mask = 1   # the boards and stones, not the snow around the bite (Fire.SNOW_LAYER)
	d.upper_fade = 0.2
	d.lower_fade = 0.2
	d.position = Vector3(at.x, 0.075 if porch else 0.0, at.z)
	d.rotation.y = yaw
	d.modulate = Color(1, 1, 1, 0.75)
	add_child(d)
	var tw := d.create_tween()
	tw.tween_interval(0.6)
	tw.tween_property(d, "modulate:a", 0.0, 2.6)
	tw.tween_callback(d.queue_free)


func _damp_tex() -> Texture2D:
	if has_meta("damp"):
		return get_meta("damp")
	var g := Gradient.new()
	g.set_color(0, Color(0.13, 0.08, 0.05, 0.55))
	g.set_color(1, Color(0.13, 0.08, 0.05, 0.0))
	g.add_point(0.6, Color(0.13, 0.08, 0.05, 0.4))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 64
	t.height = 64
	set_meta("damp", t)
	return t


# ---------------------------------------------------------------- ALL CLEAR

const EAVE := [-2.55, -0.75, 5.45, 2.50]   ## the porch roof's open edge, left of the gable: x0, x1, z and height. Its snow falls on the bank below, never on the path
const SLOPE := 0.182                       ## m the porch roof drops for each one out
const LOADS := 7

## The fine snow that comes down with the lumps: a sheet of loose grains off the eave, and a thin haze where it lands. Grains, not puffs: puffs were cotton wool.
func _build_slide() -> void:
	_curtain = Fx.crumbs(600, 1.0, 0.014, Fx.snow_crumb())
	_cloud = Fx.powder(22, 2.4, 0.75, 0.1)   # big, faint and run together, so no one puff shows
	Fx.vapor_mat(_cloud).set_shader_parameter("lumps", 0.1)
	var mid := (EAVE[0] + EAVE[1]) / 2.0
	for a in [[_curtain, Vector3(mid, EAVE[3], EAVE[2]), Vector3(0, -1, 0.3), 12.0, 0.1, 0.9, -4.5, 0.06, 0.25],
			[_cloud, Vector3(mid, 0.3, EAVE[2] + 0.1), Vector3.UP, 80.0, 0.1, 0.5, -0.05, 0.2, 0.3]]:
		var p: GPUParticles3D = a[0]
		p.position = a[1]
		p.explosiveness = a[8]
		p.local_coords = false
		p.visibility_aabb = AABB(Vector3(-2.5, -3, -1.5), Vector3(5, 5, 4))
		var pm := p.process_material as ParticleProcessMaterial
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.emission_box_extents = Vector3((EAVE[1] - EAVE[0]) / 2.0 + 0.05, a[7], 0.1)
		pm.direction = a[2]
		pm.spread = a[3]
		pm.initial_velocity_min = a[4]
		pm.initial_velocity_max = a[5]
		pm.gravity = Vector3(0, a[6], 0)
		add_child(p)


## ALL CLEAR: the last snow on the porch roof lets go, slides over its edge and lands beside the path in soft powder. Biscuit goes to sit by the door, and the
## porch lamp warms (sky.gd).
func _all_clear_fx() -> void:
	var cat := get_tree().get_first_node_in_group("cat")
	if cat and cat.has_method("admire_porch"):
		cat.admire_porch()
	var proto := _clump_proto()
	if proto == null:
		return
	var inn3 := get_parent() as Node3D
	Sfx.play("roof_slide", inn3.to_global(Vector3(-1.6, EAVE[3], EAVE[2])) if inn3 else null, 0.9, 1.0, "SFX", 5.0)
	for i in 40:   # you hear it give; it comes down once you look, or after 4 s
		var cam := get_viewport().get_camera_3d()
		if cam and cam.is_position_in_frustum(to_global(Vector3(EAVE[1], EAVE[3] - 0.6, EAVE[2]))):
			break
		await get_tree().create_timer(0.1).timeout
	slides += 1
	for i in LOADS:
		var node := proto.duplicate() as Node3D
		var x := lerpf(EAVE[0], EAVE[1], (i + 0.5) / LOADS)
		var size := _rng.randf_range(0.34, 0.5)
		var up := _rng.randf_range(0.5, 0.75)   # m up the roof it lay
		var from := Vector3(x, EAVE[3] + up * SLOPE, EAVE[2] - up)
		node.scale = Vector3.ZERO
		node.position = from
		node.rotation.y = _rng.randf() * TAU
		add_child(node)
		var tw := node.create_tween()
		tw.tween_interval(0.35 + 0.08 * absf(i - 2.0) + _rng.randf_range(0.0, 0.08))   # it gives in the middle first
		tw.tween_property(node, "scale", Vector3(1.0, 0.7, 1.0) * size / float(proto.get_meta("size")), 0.2)
		tw.parallel().tween_property(node, "position", Vector3(x, EAVE[3], EAVE[2]), 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(func():
			if not _curtain.emitting:
				_curtain.restart()
			var v := Vector3(0, -0.35, _rng.randf_range(0.2, 0.5))
			_clumps.append({"node": node, "p": node.position, "v": v, "t": 0.0, "T": (v.y + sqrt(v.y * v.y + 2.0 * CLUMP_G * (EAVE[3] - 0.15))) / CLUMP_G, "vol": 0.02, "slide": true,
				"spin": Vector3(_rng.randf_range(1, 3), 0, _rng.randf_range(-1, 1))}))
