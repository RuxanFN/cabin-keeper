class_name PorchSnow
extends Node3D
## Snow piles up on the porch and the path through the night; shovel it (port PR 5; 1.0 "Snow piles up on the porch and the
## path", `SNOWCELLS`, `updateSnowCells`, `carveSnow`, `shovelSnowCell`, `saveSnow`/`resetSnow`, `startScoop`/`updateScoop`).
## A child of the inn: positions are the 1.0 cabin coordinates. Each cell is a lumpy heightfield (about 15 vertices a metre)
## and every vertex keeps its own snow level (`lv`, 0..1; a shovelled spot drops to SNOW_BARE below zero and fresh snow has to
## fill that in before any shows again). Everything is worked out from world position, so cells meet without seams.
## Hold left click with the shovel and look down at snow: the blade digs, lifts and tosses (`scoop`), and the bite is carved
## out where the blade went. `G.snow` keeps the levels (one base-36 character a vertex) for the next night; a blizzard buries
## the porch and path again.
## Shortcuts: plain vertex-coloured snow (1.0's `snowShader`, its powder grain and window light pooling come with the outside
## PR), no footprints pressed into it or NPC prints yet, the yard's drift heaps and the door drift are not here, and the
## notebook's progress bar and quest event are left to their PRs (progress shows as notes).

const AREA := {"porch": [-2.4, 4.45, 3.6, 5.1], "path": [1.8, 2.9, 5.375, 11.075]}   ## x0, x1, z0, z1 of each area
const SNOW_CLEAR := 0.15
const ALL_CLEAR := 0.95
const SNOW_BARE := -0.3
const SCOOP_PACE := 1.75
const SNOW_DEEP := Color("ECF1F9")
const SNOW_THIN := Color("C6D0E0")
const SNOW_PACKED := Color("C9D3E5")

var cells: Array[Dictionary] = []
var clear_area := {"porch": 1.0, "path": 1.0}
var clear_frac := 1.0
var _fall_acc := 0.0
var _mat: StandardMaterial3D
var _scoop := {}
var _puff: GPUParticles3D
var bar: ShovelBar
var _last_area := "porch"
var _bite_t := -10.0         ## when the last bite cleared ground (the bar stays up 1.6 s after)
var _rng := RandomNumberGenerator.new()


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
	var n := {"porch": 0, "path": 0}
	var k := {"porch": 0, "path": 0}
	for c in cells:
		for i in (c.lv as PackedFloat32Array).size():
			if c.base[i] < 0.03:
				continue
			n[c.area] += 1
			if vis_h(c, i) < 0.012:
				k[c.area] += 1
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
	_update_scoop(dt)
	_update_bar()
	var moved_any := false
	for c in cells:
		moved_any = _draw_cell(c, dt) or moved_any


## 1.0 updateSnowCells: fresh snow settles. It drifts in unevenly (the hollows fill first) and is slow to stick to boards
## you have just shovelled. Done once a second (1.0 did it four times a second, in smaller steps: the same rate).
func _fall(dt: float) -> void:
	var n: Dictionary = GameState.n
	var ev: String = n.get("event", "")
	var rate := 0.0 if n.get("snowStop", false) else 0.0022 * (2.6 if ev == "blizzard" else (0.25 if ev == "calm" else (1.6 if ev == "drift" else 1.0)))
	if GameState.ui_open:
		return
	_fall_acc += dt
	if _fall_acc < 1.0:
		return
	var span := _fall_acc
	_fall_acc = 0.0
	if rate > 0.0:
		for c in cells:
			var add: float = rate * span * (0.5 if c.area == "path" and GameState.has_up("path") else 1.0) * (0.7 if c.area == "porch" else 1.0)
			var lv: PackedFloat32Array = c.lv
			var pack: PackedFloat32Array = c.pack
			for i in lv.size():
				lv[i] = minf(1.0, lv[i] + add * (1.35 - 0.7 * c.patch[i]))
				if pack[i] > 0.0:
					pack[i] = maxf(0.0, pack[i] - add * 3.0)   # fresh snow covers old footprints
			c.dirty = true
			_cell_level(c)
	var f := measure_clear()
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
		var d := d0 + (lv[i] - d0) * k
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
				continue
			var take := 1.0 if r < 0.7 else (1.0 - r) / 0.3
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
	_last_area = area
	measure_clear()
	var f: float = clear_area[area]
	if f - f0 > 0.001:   # each bite that clears ground rings a little higher as the section comes clear (1.0 comboNote)
		Sfx.combo(roundi(f * 8.0))
		bar.bump(f - f0)
		_bite_t = Time.get_ticks_msec() / 1000.0
	var ms := _milestones()
	var n: Dictionary = GameState.n
	if moved > 0.001:
		n["scoops"] = int(n.get("scoops", 0)) + 1
	var q := 4 if f >= ALL_CLEAR else int(floor(f * 4.0))
	if q > int(ms[area]) and q < 4:
		ms[area] = q   # a quarter, half, three quarters of this section
		_note("%s (%s %d%% clear)" % [["", "A quarter clear", "Halfway there", "Nearly done"][q], area.capitalize(), roundi(f * 100.0)])
		bar.bump(0.0, ["", "A quarter clear", "Halfway there", "Nearly done"][q])
		Sfx.play("quarter%d" % q)   # 1.0 rings 659, 784, 988 Hz, one note more per quarter
	if q == 4 and int(ms[area]) < 4:
		ms[area] = 4   # this section is done
		_coins(2)
		_note("The %s is clear. (100%%)" % area)
		bar.bump(0.0, area.capitalize() + " clear!")
		Sfx.combo(8, true)   # 1.0 comboNote(8, perfect), and the two coins fly up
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
		Sfx.jackpot()
		bar.bump(0.0, "All clear")
		_note("ALL CLEAR! The porch and path are shovelled" + (": guests will rate the inn higher" if first else ". Spotless again"))
		Quests.event("clear")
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


## Hold left click with the shovel: it keeps digging wherever you look (1.0 holdShovel).
func _hold_shovel() -> void:
	var n: Dictionary = GameState.n
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or GameState.ui_open or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if not GameState.g.get("hasShovel", false) or n.get("crate"):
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
	var deep := lvl_at(_scoop.at.x, _scoop.at.z) if _scoop.at != null else 1.0
	Sfx.play("shovel_bite_deep" if deep > 0.6 else "shovel_bite")   # 1.0 startScoop: the blade biting in, the steel edge scraping


## 1.0 updateScoop: dig at .14, toss at .42, done at .8 (scaled by SCOOP_PACE).
func _update_scoop(dt: float) -> void:
	var hands := _hands()
	if _scoop.is_empty():
		_hold_shovel()
		if hands:
			hands.scoop = {}
		return
	_scoop.t += dt * SCOOP_PACE
	if hands:
		hands.scoop = {"t": _scoop.t}
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if not _scoop.dug and _scoop.t > 0.14:
		_scoop.dug = true
		if _scoop.at != null:
			_snow_puff(Vector3(_scoop.at.x, 0.1, _scoop.at.z), 6 + roundi(lvl_at(_scoop.at.x, _scoop.at.z) * 10.0))
	if not _scoop.tossed and _scoop.t > 0.42:
		_scoop.tossed = true
		Sfx.play("shovel_toss")   # 1.0: a short band of white noise as the snow leaves the blade
		if p and _scoop.at != null:
			shovel_at(_scoop.at, p.rotation.y)
		elif p:   # no aim point: an even scoop of the cell the keeper stands in
			var q := to_local(p.global_position)
			var c: Variant = cell_at(q.x, q.z)
			if c != null:
				shovel_at(Vector3(q.x, 0, q.z), p.rotation.y)
	if _scoop.t > 0.8:
		_scoop = {}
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


func _build_puff() -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("eef2fb")
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var box := BoxMesh.new()
	box.size = Vector3(0.03, 0.03, 0.03)
	box.material = mat
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 60.0
	pm.initial_velocity_min = 0.6
	pm.initial_velocity_max = 1.6
	pm.gravity = Vector3(0, -6.0, 0)
	_puff = GPUParticles3D.new()
	_puff.amount = 16
	_puff.lifetime = 0.9
	_puff.one_shot = true
	_puff.explosiveness = 1.0
	_puff.process_material = pm
	_puff.draw_pass_1 = box
	_puff.emitting = false
	add_child(_puff)


func _snow_puff(at: Vector3, n: int) -> void:
	_puff.position = at
	_puff.amount = clampi(n, 6, 16)
	_puff.restart()
	_puff.emitting = true
