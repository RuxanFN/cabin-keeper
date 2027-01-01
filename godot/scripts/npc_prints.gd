class_name NpcPrints
extends Node3D
## NPC footprints and footsteps (1.0 NPC_PRINT_PADS, buildPrintGeo, npcPrint, npcFoot, plantedNow, npcStep, npcPrintsClear,
## updateNpcPrints). Everyone who walks outside leaves a print where each foot lands: boots for people, a five-toed bare foot
## for the Yeti, a broad paw for the polar bear, a cloven hoof for a reindeer, a round dent where the snowman lands. One
## MultiMesh per kind; a print holds for a while, then falling snow fills it in. Porch and path snow comes from PorchSnow's
## cells (no print on bare boards or stones, it rides up as the snow deepens), the rest from the yard's ground collision.
## Footsteps: `stepped(world_pos, volume)` is emitted as each foot lands near the keeper; the audio PR plays it.

signal stepped(at: Vector3, vol: float)

const N := 110
const PADS := {   ## [centre x, centre z, half-width, half-length, sides, depth scale], toe toward -z
	"boot": [[0, -.085, .11, .112, 12, .75], [0, .01, .105, .11, 12, .72], [0, .098, .101, .099, 12, .75],   ## the clay people's boot: a broad round slab of a sole...
		[0, -.15, .06, .014, 8], [0, -.108, .078, .014, 8], [0, -.066, .08, .014, 8], [0, .075, .07, .014, 8], [0, .115, .07, .014, 8], [0, .152, .052, .014, 8]],   ## ...on chunky treads
	"paw": [[0, .04, .085, .07, 9], [-.085, -.06, .024, .028, 6], [-.045, -.088, .025, .03, 6], [0, -.098, .026, .031, 6],
		[.045, -.088, .025, .03, 6], [.085, -.06, .024, .028, 6], [-.05, -.135, .008, .014, 5, .7], [0, -.148, .008, .014, 5, .7],
		[.05, -.135, .008, .014, 5, .7]],
	"cat": [[0, .022, .037, .032, 9], [-.044, -.014, .017, .021, 6], [-.016, -.042, .017, .022, 6], [.016, -.042, .017, .022, 6], [.044, -.014, .017, .021, 6]],   ## Biscuit's (lost_cat.gd): twice hers, so its toes show in the snow map (2.5 cm a texel)
	"yeti": [[0, .085, .1, .125, 12], [0, -.06, .112, .09, 12, .85], [-.085, -.16, .027, .036, 7], [-.044, -.182, .025, .034, 7],
		[0, -.186, .026, .034, 7], [.044, -.18, .026, .035, 7], [.088, -.158, .028, .038, 7]],
	"hoof": [[-.024, -.01, .02, .05, 7], [.024, -.01, .02, .05, 7], [-.034, .07, .009, .011, 5, .6], [.034, .07, .009, .011, 5, .6]],
	"hop": [[0, 0, .17, .16, 12, 1.4]],
	"keeper": [[0, -.085, .11, .112, 12, .6], [0, .01, .105, .11, 12, .55], [0, .098, .101, .099, 12, .6],   ## the keeper's: the same clay sole, its lugs in rows, a round one under the ball
		[0, -.088, .03, .03, 9], [-.036, -.16, .021, .016, 7], [.036, -.16, .021, .016, 7], [-.072, -.12, .019, .018, 7], [.072, -.12, .019, .018, 7],
		[-.076, -.065, .019, .02, 7], [.076, -.065, .019, .02, 7], [-.04, -.03, .021, .015, 7], [.04, -.03, .021, .015, 7],
		[-.06, .07, .02, .018, 7], [0, .07, .021, .018, 7], [.06, .07, .02, .018, 7], [-.056, .118, .02, .018, 7], [0, .118, .021, .018, 7], [.056, .118, .02, .018, 7], [0, .16, .032, .014, 7]],
}
## Half the width and length of the sole each of these is drawn for: TripoSkin measures everyone's own, and theirs is stretched to it.
const FOOT := {"boot": Vector2(.112, .197), "yeti": Vector2(.117, .214)}
const SOLE := {"at": Vector2(0, .02), "turn": 0.0, "half": Vector2(.112, .197)}   ## a foot nobody measured
const HOLD := 18.0          ## seconds a print stays crisp
const MIN_SNOW := 0.12      ## 1.0: thinner porch/path snow than this keeps no print
const SHADER := """
shader_type spatial;
render_mode cull_disabled, depth_draw_never;   // 1.0 prints receive shadows: unshadowed they glowed in the shade of trees and the cabin
varying float fade;
varying flat float mirrored;
void vertex() { fade = INSTANCE_CUSTOM.x; mirrored = dot(cross(MODEL_MATRIX[0].xyz, MODEL_MATRIX[1].xyz), MODEL_MATRIX[2].xyz) < 0.0 ? 1.0 : 0.0; VERTEX.y *= 1.0 - fade * 0.85; }
void fragment() {
	if (mirrored > 0.5) NORMAL = -NORMAL;   // a mirrored print (scale.x -1) has reversed winding, so the engine flips its normal and it shaded black
	ALBEDO = COLOR.rgb;
	EMISSION = COLOR.rgb * (vec3(0.0043, 0.0071, 0.0178) * 3.5 + vec3(0.012, 0.017, 0.034));   // the yard snow's own night floor (snow.gdshader), so a print is never black
	ROUGHNESS = 1.0;
	ALPHA = COLOR.a * (1.0 - smoothstep(0.3, 1.0, fade));
}
"""

static var _inst: NpcPrints = null

var inn: Node3D
var kinds := {}   ## kind -> {mm, fade, age, at, cell, idx, node}
var steps := 0    ## footsteps counted, for --check
var _recent: Array = []
var _lift := 0.0
var _mat: ShaderMaterial
var _wind := 0.4
var wet: WetPrints   ## 2.0: indoor footfalls leave wet marks near the door instead


func _init(the_inn: Node3D = null) -> void:
	inn = the_inn
	name = "NpcPrints"


func _ready() -> void:
	_inst = self
	top_level = true
	global_transform = Transform3D.IDENTITY
	var sh := shader()
	_mat = ShaderMaterial.new()
	_mat.shader = sh
	if inn:
		wet = WetPrints.new()
		wet.name = "WetPrints"
		inn.add_child.call_deferred(wet)
	var i := 0
	for k in PADS:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = _geo(PADS[k], 11 + i * 17)
		mm.instance_count = N
		var node := MultiMeshInstance3D.new()
		node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # MultiMesh: see PERF.md, the render thread
		node.multimesh = mm
		node.material_override = _mat
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.extra_cull_margin = 200.0
		add_child(node)
		var d := {"mm": mm, "fade": PackedFloat32Array(), "age": PackedFloat32Array(), "at": PackedVector2Array(), "cell": [], "y": PackedFloat32Array(), "idx": 0, "node": node}
		node.visible = false   # hidden prints were still 245,000 triangles a frame
		d.fade.resize(N)
		d.fade.fill(1.0)
		d.age.resize(N)
		d.at.resize(N)
		d.y.resize(N)
		d.cell.resize(N)
		for j in N:
			_hide(d, j)
		kinds[k] = d
		i += 1


func _exit_tree() -> void:
	if _inst == self:
		_inst = null


static var _shader: Shader


static func shader() -> Shader:   # one for all, so it compiles once (LoadingScreen._warm_shaders)
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	return _shader


## 1.0 buildPrintGeo(): each pad is a hand-cut faceted hollow (floor, wall, a chunky rim of pushed-up snow, a foot that
## fades into the ground), flat-shaded so the facets read like the rest of the low-poly scene.
static func _geo(pads: Array, seed_: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var snow := SnowLook.SNOW
	var rim := Color.WHITE
	var wall := Color("D6DEF0")
	var floor_c := Color("BAC6E4")
	var s := seed_
	for p in pads:
		var cx: float = p[0]
		var cz: float = p[1]
		var a: float = p[2]
		var b: float = p[3]
		var n: int = p[4]
		var dk: float = p[5] if p.size() > 5 else 1.0
		var rings := [[0.0, 0.003 * dk, floor_c, 1.0], [0.62, 0.005 * dk, floor_c, 1.0], [1.0, 0.02 * dk, rim, 1.0], [1.5, 0.002, snow, 0.0]]
		var pts := []
		for r in rings:
			var out := []
			for i in n:
				var t := float(i) / n * TAU + 0.3
				var j := 1.0
				var rd := 0.0
				if r[0] != 0.0:
					s = (s * 16807) % 2147483647
					j = 0.9 + float(s) / 2147483647.0 * 0.2
				if r[0] == 1.0:
					s = (s * 16807) % 2147483647
					rd = (float(s) / 2147483647.0 - 0.5) * 0.008
				out.append([Vector3(cx + cos(t) * a * r[0] * j, r[1] + rd, cz + sin(t) * b * r[0] * j), r[2], r[3]])
			pts.append(out)
		for i in n:
			var k := (i + 1) % n
			_tri(st, pts[0][0], pts[1][k], pts[1][i], floor_c)
		for r in range(1, 3):
			for i in n:
				var k := (i + 1) % n
				var col = wall if r == 1 else null
				_tri(st, pts[r][i], pts[r][k], pts[r + 1][i], col)
				_tri(st, pts[r][k], pts[r + 1][k], pts[r + 1][i], col)
	return st.commit()


static func _tri(st: SurfaceTool, p: Array, q: Array, w: Array, col) -> void:
	var v := [p, q, w]
	if ((q[0] - p[0]).cross(w[0] - p[0])).y > 0.0:   # Godot's front face is clockwise: wind it so the normal points up
		v = [p, w, q]
	var nrm: Vector3 = ((v[2][0] - v[0][0]).cross(v[1][0] - v[0][0])).normalized()
	for e in v:
		var c: Color = (col if col != null else e[1]).srgb_to_linear()   # Three converts hex colours to linear; raw sRGB washed every print out nearly white
		st.set_color(Color(c.r, c.g, c.b, e[2]))
		st.set_normal(nrm)
		st.add_vertex(e[0])


func _hide(d: Dictionary, i: int) -> void:
	d.mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))


# ---------------------------------------------------------------- feet

## 1.0 plantedNow(): true the moment foot `i` crosses into the planted half of its cycle (phase `w`, -pi..pi).
static func planted(W: Dictionary, i: int, w: float) -> bool:
	var down := absf(w) <= PI / 2.0
	if not W.has("plant"):
		W["plant"] = [null, null, null, null]
	var was = W.plant[i]
	W.plant[i] = down
	return down and was == false


## A paw, a hoof or the snowman came down under `leg` (pivot of `owner`, which faces +Z); `fwd` reaches a little ahead of the pivot.
static func foot_down(owner: Node3D, leg: Node3D, fwd: float, i: int, amp: float, kind: String) -> void:
	var f := owner.global_transform.basis.z
	f.y = 0.0
	f = f.normalized()
	_down(owner, kind, leg.global_position + f * fwd, atan2(-f.x, -f.z), i, amp, Vector2.ONE * owner.scale.x)


## Someone's foot came down (Gait._land): its ankle over `at`, pointing along `yaw` (0 is +Z), `sole` its shape (TripoSkin.foot), so the print is
## the size and shape of that very foot: a big clay boot, a skate's blade, Jack Frost's icicle. Foot 0 is the left one, on +X.
static func sole_down(owner: Node3D, at: Vector3, yaw: float, sole: Dictionary, i: int, amp: float) -> void:
	var kind := "boot"
	if owner is Guest and owner.data.get("look", {}).get("costume", "") == "yeti":
		kind = "yeti"
	var out := -1.0 if i % 2 else 1.0
	var sc := owner.scale.x
	at += Basis(Vector3.UP, yaw) * Vector3(sole.at.x * out, 0, sole.at.y) * sc
	_down(owner, kind, at, yaw + sole.turn * out + PI, i, amp, sole.half / FOOT[kind] * sc)


static func _down(owner: Node3D, kind: String, at: Vector3, yaw: float, i: int, amp: float, sc: Vector2) -> void:
	if _inst == null or not is_instance_valid(_inst):
		return
	_inst.print_at(kind, at.x, at.z, yaw, -1.0 if i % 2 else 1.0, sc)
	if owner.is_visible_in_tree():
		if owner is Guest and owner.mgr != null:
			amp *= 1.19   # about 1.5 dB for inn guests, before distance and crowd attenuation
		_inst.step(at, amp * maxf(owner.scale.y, 0.5))


func _outside(x: float, z: float) -> bool:
	return not (absf(x) < 4.0 and z > -3.1 and z < 3.1)


func _snow() -> Node:
	return inn.get_node_or_null("PorchSnow") if inn else null


## True under a shop's ceiling mesh (any mesh named *Ceiling*). Hanging lamps and buckets on the way up are passed through.
func _under_ceiling(x: float, z: float, base: float, skip: Array[RID]) -> bool:
	return under_ceiling(get_world_3d(), Vector3(x, base + 0.3, z), skip)


const SHOP := "res://scripts/shop.gd"
static var deep := Callable()   ## is a point down in the mine? CrystalMine sets it while there is one


static func _on_shop(n: Node) -> bool:
	while n:
		if n.get_script() and n.get_script().resource_path == SHOP:
			return true
		n = n.get_parent()
	return false


## Is `from` under a building's ceiling (a shop, the post office, the diner)? `porch` false: a porch roof does not count.
static func under_ceiling(w: World3D, from: Vector3, skip: Array[RID] = [], porch := true) -> bool:
	if deep.is_valid() and deep.call(from) or TunnelWay.deep(from):   # 27 m of mountain, or the cellar's tunnel
		return true
	for i in 4:
		var up := PhysicsRayQueryParameters3D.create(from, from + Vector3.UP * 9.5)   # the church's vault crowns 9.8 m over its floor
		up.exclude = skip
		var hit := w.direct_space_state.intersect_ray(up)
		if hit.is_empty():
			return false
		var p: Node = (hit.collider as Node).get_parent()
		if p and String(p.name).contains("Ceiling"):
			return porch or not String(p.name).contains("Porch")
		skip.append(hit.rid)
	return false


## A print at world (x, z): none inside, on bare boards or stones, or where the snow is too thin to hold one.
func print_at(kind: String, x: float, z: float, yaw: float, side := 1.0, sc := Vector2.ONE) -> bool:
	var d: Variant = kinds.get(kind)
	if d == null:
		return false
	var loc: Vector3 = inn.to_local(Vector3(x, 0, z)) if inn else Vector3(x, 0, z)
	if not _outside(loc.x, loc.z):
		var ly: float = yaw - (inn.global_rotation.y if inn else 0.0)
		if wet:
			wet.mark(kind, loc.x, loc.z, ly, side, sc)
		return false   # no snow print indoors (the wet mark is a decal of its own)
	var y := 0.0
	var cell: Variant = null
	var ps := _snow()
	if ps:
		cell = ps.cell_at(loc.x, loc.z)
	if cell != null:
		if cell.lvl < MIN_SNOW or not ps.vis_at(cell, loc.x, loc.z):
			return false
		if SnowTrails.inst:   # the shovelable snow dents like the yard's (snow.gdshader mode 3)
			SnowTrails.inst.stamp(kind, PADS[kind], x, z, yaw, side, sc)
			return true
		y = _cell_y(ps, cell, loc.x, loc.z)
	elif loc.x > -4.6 and loc.x < 4.6 and loc.z > 3.1 and loc.z < 5.35:
		return false   # bare deck boards
	else:
		var base := _base_y(x, z)
		var q := PhysicsRayQueryParameters3D.create(Vector3(x, base + 1.2, z), Vector3(x, base - 1.0, z))
		var skip: Array[RID] = []
		for b in get_tree().get_nodes_in_group("player"):   # the keeper's own capsule stood over the sole and caught the ray: no yard prints
			if b is CollisionObject3D:
				skip.append((b as CollisionObject3D).get_rid())
		q.exclude = skip
		q.collision_mask = ~SnowTrails.DRIFT_BLOCK
		if _under_ceiling(x, z, base, skip.duplicate()):
			return false   # inside a shop (the hardware store, the post office, the diner): no snow indoors
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if hit.is_empty() or _on_shop(hit.collider):
			return false   # a shop's step, front slab or floor is swept stone and tile, not snow
		if SnowTrails.inst and SnowTrails.inst.is_snow(hit.position):   # ground snow anywhere (the yard, the road, the town): a real dent
			var under := SnowTrails.inst.over(hit.position)
			if under > SnowTrails.SUNK and kind in ["boot", "keeper", "yeti"]:   # they stand on what is under a drift: a hole down to it
				SnowTrails.inst.posthole(x, z, yaw, side, under, kind, sc)
			else:
				SnowTrails.inst.stamp(kind, PADS[kind], x, z, yaw, side, sc, under)
			return true
		if SnowTrails.inst:   # not snow (asphalt, a slab, a rail, a rock): no print at all, the old flat stamps are gone (Christian)
			return false
		y = hit.position.y
	var i: int = d.idx % N
	d.idx += 1
	var basis := Basis(Vector3.UP, yaw + randf_range(-0.05, 0.05)) * Basis.from_scale(Vector3(side * sc.x, sc.y * randf_range(0.85, 1.0), sc.y * randf_range(0.96, 1.04)))
	d.mm.set_instance_transform(i, Transform3D(basis, Vector3(x, y + 0.004, z)))
	d.mm.set_instance_custom_data(i, Color(0, 0, 0, 0))
	d.fade[i] = 0.0
	d.node.visible = true
	d.age[i] = 0.0
	d.at[i] = Vector2(x, z)
	d.cell[i] = cell
	d.y[i] = y + 0.004
	return true


## The snow's top surface at world (x, z): the porch/path snow cell, else the yard's ground (0 when nothing is hit).
func top_at(x: float, z: float) -> float:
	var loc: Vector3 = inn.to_local(Vector3(x, 0, z)) if inn else Vector3(x, 0, z)
	var ps := _snow()
	var cell: Variant = ps.cell_at(loc.x, loc.z) if ps else null
	if cell != null:
		return _cell_y(ps, cell, loc.x, loc.z)
	var base := _base_y(x, z)
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, base + 1.2, z), Vector3(x, base - 1.0, z)))
	return 0.0 if hit.is_empty() else hit.position.y


## Where to look for the ground at (x, z): the ground snow's top where the ground map knows it (the road climbs and the
## valley drops far from the yard's level), else the yard's level.
func _base_y(x: float, z: float) -> float:
	var g := SnowTrails.inst.ground_at(x, z) if SnowTrails.inst else NAN
	return 0.0 if is_nan(g) else g


func _cell_y(ps: Node, c: Dictionary, lx: float, lz: float) -> float:
	var top: float = c.mi.position.y + PorchSnow.vis_h(c, ps._index(c, lx, lz))
	return inn.to_global(Vector3(lx, top, lz)).y if inn else top


## 1.0 npcStep(): someone else's footstep, as loud as the distance allows (quieter the more feet land in the same moment,
## so a crowd patters rather than thunders). Counted in `steps`; `stepped` carries the volume for the audio.
func step(at: Vector3, k: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var d := cam.global_position.distance_to(at)
	if d > 13.0:
		return
	var now := Time.get_ticks_msec()
	while not _recent.is_empty() and now - _recent[0] > 300:
		_recent.pop_front()
	_recent.append(now)
	var vol := k * 0.75 / (1.0 + d * d * 0.18) / sqrt(_recent.size())
	if vol < 0.015:
		return
	steps += 1
	stepped.emit(at, vol)
	Sfx.step(at, false, false, vol)


## Shovelled: the snow, and any prints in it, are gone (world x0..x1, z0..z1).
func clear_rect(x0: float, x1: float, z0: float, z1: float) -> void:
	if SnowTrails.inst:
		SnowTrails.inst.clear_rect(x0, x1, z0, z1)
	for k in kinds:
		var d: Dictionary = kinds[k]
		for i in N:
			if d.fade[i] >= 1.0:
				continue
			var p: Vector2 = d.at[i]
			if p.x > x0 and p.x < x1 and p.y > z0 and p.y < z1:
				d.fade[i] = 1.0
				_hide(d, i)


func live() -> int:
	var n := 0
	if SnowTrails.inst:
		for k in kinds:
			n += SnowTrails.inst.live_count(k)
	for k in kinds:
		for i in N:
			if kinds[k].fade[i] < 1.0:
				n += 1
	return n


func count_of(kind: String) -> int:
	var n: int = SnowTrails.inst.live_count(kind) if SnowTrails.inst else 0
	for i in N:
		if kinds[kind].fade[i] < 1.0:
			n += 1
	return n


func _process(dt: float) -> void:
	_wind = lerpf(_wind, 0.4 + float(GameState.n.get("storm", 0.0)), 1.0 - exp(-dt))
	var rate := (0.35 + _wind) / 75.0
	_lift += dt
	var lift := _lift > 0.5
	if lift:
		_lift = 0.0
	var ps := _snow()
	for k in kinds:
		var d: Dictionary = kinds[k]
		var left := false
		for i in N:
			if d.fade[i] >= 1.0:
				continue
			if lift and d.cell[i] != null and ps:   # porch and path snow: prints ride up as it deepens, vanish when swept
				var c: Dictionary = d.cell[i]
				var p: Vector2 = d.at[i]
				var loc: Vector3 = inn.to_local(Vector3(p.x, 0, p.y)) if inn else Vector3(p.x, 0, p.y)
				if c.lvl < MIN_SNOW or not ps.vis_at(c, loc.x, loc.z):
					d.fade[i] = 1.0
					_hide(d, i)
					continue
				var y := _cell_y(ps, c, loc.x, loc.z) + 0.004
				if absf(y - d.y[i]) > 0.0005:
					var t: Transform3D = d.mm.get_instance_transform(i)
					t.origin.y = y
					d.mm.set_instance_transform(i, t)
					d.y[i] = y
			d.age[i] += dt
			left = true
			if d.age[i] < HOLD:
				continue
			d.fade[i] = minf(1.0, d.fade[i] + rate * dt)
			d.mm.set_instance_custom_data(i, Color(d.fade[i], 0, 0, 0))
			if d.fade[i] >= 1.0:
				_hide(d, i)
		if d.node.visible and not left:
			d.node.visible = false
