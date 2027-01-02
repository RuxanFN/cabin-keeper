class_name DriveSnow
extends MeshInstance3D
## 2.0: fresh snow filling in the driveway (Kevin, 2026-12-11). The lane is cut into SEG-metre lengths, each with its own
## level (0 bare, 1 a deep fill of DEPTH metres), kept in `G.driveSnow` from night to night. It piles up while it snows,
## fast in a blizzard or a drifting wind, slowly on an ordinary night, not at all when it is calm. The wagon plows it as it
## drives through (and is held back by it: deep snow drags), and the shovel digs it out a scoop at a time (hold left click
## looking at the snow, as on the porch). A lane dug clear after a real fall pays a few coins.
## A child of Driveway (world coordinates); the mesh is rebuilt when the levels move, at most four times a second.

const SEG := 2.0
const DEPTH := 0.24           ## m of snow at level 1
const ACROSS := 9             ## vertices across the lane
const RATE := {"blizzard": 0.0028, "drift": 0.0011, "": 0.00022, "calm": 0.0}   ## level a second while it snows
const PLOW := 0.9             ## level a second the wagon pushes off a length it drives over at 4 m/s
const SCOOP := 0.14           ## level one shovel scoop takes off the length under it (half that off its neighbours)
const DRAG := 3.2             ## the wagon's drag at level 1, in g's share of its weight per (m/s): deep snow holds it back
const SNOW_COL := Color("ECF1F9")
const SNOW_EDGE := Color("D2DAE8")

var lv: PackedFloat32Array = PackedFloat32Array()
var dirty := true
var _drawn := PackedFloat32Array()   ## the levels the mesh shows
var cleared_paid := false
var _rebuild_t := 0.0
var _fall_t := 0.0
var _dig_t := 0.0
var _mat: StandardMaterial3D


func _ready() -> void:
	name = "DriveSnow"   # not in group "snow": story.gd takes that group's first node as the porch's PorchSnow
	var n := int(ceil((Driveway.Z1 - Driveway.Z0) / SEG))
	var saved: Array = GameState.g.get("driveSnow", [])
	lv.resize(n)
	for i in n:
		lv[i] = clampf(float(saved[i]), 0.0, 1.0) if i < saved.size() else 0.0
	_mat = StandardMaterial3D.new()
	_mat.vertex_color_use_as_albedo = true
	_mat.roughness = 1.0
	_mat.emission_enabled = true
	_mat.emission = Color("0B1222")   # the porch snow's lift in the dark (porch_snow.gd)
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rebuild()


func seg_at(z: float) -> int:
	if z < Driveway.Z0 or z > Driveway.Z1:
		return -1
	return clampi(int((z - Driveway.Z0) / SEG), 0, lv.size() - 1)


## The level at z, eased between the lengths' centres so the fill has no steps.
func level_at(z: float) -> float:
	var f := (z - Driveway.Z0) / SEG - 0.5
	var i := clampi(int(floor(f)), 0, lv.size() - 1)
	var j := clampi(i + 1, 0, lv.size() - 1)
	return lerpf(lv[i], lv[j], smoothstep(0.0, 1.0, clampf(f - floor(f), 0.0, 1.0)))


func _save() -> void:
	var a: Array = []
	for v in lv:
		a.append(snappedf(v, 0.01))
	GameState.g["driveSnow"] = a


func _rebuild() -> void:
	dirty = false
	_drawn = lv.duplicate()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := Driveway.DW / 2.0 - 0.12
	var zs: Array[float] = []
	var z := Driveway.Z0 + 0.2
	while z < Driveway.Z1 - 0.2:
		zs.append(z)
		z += 0.5
	var rows: Array = []
	for zz in zs:
		var row: Array = []
		var l := level_at(zz)
		var c := Driveway.cx(zz)
		for k in ACROSS:
			var u := float(k) / (ACROSS - 1) * 2.0 - 1.0   # -1 west edge .. 1 east edge
			var lump := 0.82 + 0.18 * sin(zz * 2.3 + u * 4.1) * cos(zz * 0.9 - u * 2.7)
			var h := l * DEPTH * lump * (1.0 - 0.35 * u * u)   # crowned in the middle, thinner where the plow left the edges
			for tx in [-0.95, 0.95]:   # the wagon's tracks stay a little lower
				h *= 1.0 - 0.3 * exp(-pow((u * half - tx) / 0.3, 2.0))
			var y := h + 0.012 if l > 0.03 else -0.05   # bare: under the lane, out of sight
			row.append([Vector3(c + u * half, y, zz), SNOW_COL.lerp(SNOW_EDGE, absf(u) * 0.6 + (1.0 - minf(l * 3.0, 1.0)) * 0.4)])
		rows.append(row)
	for r in rows.size() - 1:
		for k in ACROSS - 1:
			var a: Array = rows[r][k]
			var b: Array = rows[r][k + 1]
			var c2: Array = rows[r + 1][k + 1]
			var d: Array = rows[r + 1][k]
			for v in [a, d, c2, a, c2, b]:   # facing up (+Z rows, +X across)
				st.set_color(v[1])
				st.add_vertex(v[0])
	st.generate_normals()
	mesh = st.commit()


# ---------------------------------------------------------------- piling up and clearing

## A force holds until the next physics step: added every frame it was four times as strong at 240 fps, and the wagon stuck fast.
func _physics_process(dt: float) -> void:
	_plow(dt)


func _process(dt: float) -> void:
	_fall(dt)
	_dig(dt)
	_rebuild_t += dt
	if dirty and _rebuild_t > 0.25:
		_rebuild_t = 0.0
		_rebuild()


func _fall(dt: float) -> void:
	var n: Dictionary = GameState.n
	if GameState.ui_open or n.get("snowStop", false):
		return
	_fall_t += dt
	if _fall_t < 1.0:
		return
	var rate: float = RATE.get(String(n.get("event", "")), RATE[""]) * _fall_t
	_fall_t = 0.0
	if rate <= 0.0:
		return
	for i in lv.size():
		lv[i] = minf(1.0, lv[i] + rate * (0.8 + 0.4 * absf(sin(i * 1.9))))   # some lengths drift deeper than others
	for i in lv.size():
		if absf(lv[i] - (_drawn[i] if i < _drawn.size() else -1.0)) > 0.004:   # a millimetre: under that nobody sees it, and the mesh takes 3 ms
			dirty = true
	_save()
	var top := 0.0
	for v in lv:
		top = maxf(top, v)
	if top > 0.35:
		GameState.g["driveDeep"] = true   # a real fall: digging it out pays
		cleared_paid = false
		if not n.get("driveNote", false):
			n["driveNote"] = true
			get_tree().call_group("hud", "note", "Snowed-in lane: plow or shovel it.")


## Take `amount` off the length at z (and half off its neighbours when `spread`).
func clear_at(z: float, amount: float, spread := false) -> float:
	var i := seg_at(z)
	if i < 0:
		return 0.0
	var took := minf(lv[i], amount)
	lv[i] -= took
	if spread:
		for j in [i - 1, i + 1]:
			if j >= 0 and j < lv.size():
				lv[j] = maxf(0.0, lv[j] - amount * 0.5)
	if took > 0.0:
		dirty = true
	return took


## The wagon: plows the length under it and drags in deep snow.
func _plow(dt: float) -> void:
	var car := get_tree().get_first_node_in_group("player_car") as VehicleBody3D
	if car == null:
		return
	var p := car.global_position
	if not Driveway.on_lane(p.x, p.z, Driveway.DW / 2.0) or seg_at(p.z) < 0:
		return
	var v := car.linear_velocity
	var spd := Vector2(v.x, v.z).length()
	var l := level_at(p.z)
	if l < 0.02 or spd < 0.3:
		return
	plow_pass(p.z, spd, dt)
	car.apply_central_force(-v.normalized() * car.mass * 9.8 * minf(1.0, l * DRAG * spd * 0.1))


func plow_pass(z: float, spd: float, dt: float) -> float:
	var took := clear_at(z, PLOW * dt * clampf(spd / 4.0, 0.3, 1.5))
	if took > 0.0:
		_save()
		_paid_check()
	return took


## The shovel: hold E or left click with the shovel looking down at the lane's snow, a scoop every half second (the porch's own
## scoop plays the arms and the sound: PorchSnow.start_scoop).
func _dig(dt: float) -> void:
	_dig_t -= dt
	if _dig_t > 0.0 or GameState.ui_open or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if not Usable.tool_held(get_tree()) or not GameState.g.get("hasShovel", false):
		return
	var at: Variant = aim()
	if at == null or level_at(at.z) < 0.04:
		return
	var n: Dictionary = GameState.n
	n["sel"] = "shovel"
	n["handsFree"] = false
	n["clickUsed"] = true
	_dig_t = 0.55
	dig_at(at)
	var ps := get_tree().get_first_node_in_group("snow")
	if ps is PorchSnow:
		(ps as PorchSnow).start_scoop()


func dig_at(at: Vector3) -> float:
	var took := clear_at(at.z, SCOOP, true)
	if took > 0.0:
		_save()
		_paid_check()
	return took


## Where the shovel would bite: the lane's snow under the crosshair, within reach. Null otherwise.
func aim() -> Variant:
	var p := get_tree().get_first_node_in_group("player")
	if p == null or not p.is_inside_tree() or not (p as Node3D).visible:
		return null
	var cam := p.get("cam") as Camera3D
	if cam == null or not cam.current:
		return null
	var o := cam.global_position
	var d := -cam.global_basis.z
	if d.y > -0.05:
		return null
	var t := (o.y - 0.1) / -d.y
	if t > 3.4:
		return null
	var at := o + d * t
	if not Driveway.on_lane(at.x, at.z, Driveway.DW / 2.0 - 0.1) or seg_at(at.z) < 0:
		return null
	return at


func _paid_check() -> void:
	if cleared_paid or not GameState.g.get("driveDeep", false):
		return
	for v in lv:
		if v > 0.05:
			return
	cleared_paid = true
	GameState.g["driveDeep"] = false
	GameState.g["coins"] = int(GameState.g.coins) + 3
	GameState.g["earned"] = int(GameState.g.get("earned", 0)) + 3
	get_tree().call_group("hud", "coin_fly", 3)
	get_tree().call_group("hud", "note", "Lane clear. Cars can get up. (+3)")


## Driveway.check: snow piles up, the wagon's pass and a shovel scoop each take some off, and the mesh follows.
func check() -> String:
	var keep := lv.duplicate()
	var keep_deep: bool = GameState.g.get("driveDeep", false)
	var z := Driveway.Z0 + SEG * 5.5
	var i := seg_at(z)
	lv[i] = 0.9
	_rebuild()
	var top := -1.0
	for v in (mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		if absf(v.z - z) < 0.3:
			top = maxf(top, v.y)
	var bad := ""
	if top < DEPTH * 0.5:
		bad = "the lane's snow mesh does not rise where it is deep (%.2f m)" % top
	if bad == "" and plow_pass(z, 4.0, 0.25) <= 0.0:
		bad = "driving through the lane's snow did not plow it"
	if bad == "" and dig_at(Vector3(Driveway.cx(z), 0, z)) <= 0.0:
		bad = "a shovel scoop did not dig the lane's snow"
	lv = keep
	GameState.g["driveDeep"] = keep_deep
	_save()
	_rebuild()
	return bad
