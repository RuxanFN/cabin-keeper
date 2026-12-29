class_name KeeperBody
extends Node3D
## The keeper's own body, seen when you look down: the grandson or the granddaughter, a clay figure like everyone else in town
## (assets/models/tripo/grandson.glb and granddaughter.glb, sculpted by tools/tripo/sculpt_grandson.py and
## sculpt_granddaughter.py, built as a Guest: the same face, eyes and ankles). FPS legs: your own eyes see only the jeans and
## boots, cut from the model at the coat's hem (`_cut`); the whole keeper throws the shadow, and shows from any other camera.
## Those legs lean back from the boots, so their cut edge stays under the bottom edge of the view (`_slant`) and you never see
## into them.
## They walk as everyone does (Gait), on the keeper's own step phase (`player.bob`, one footfall every PI): a foot comes down on
## every footfall, the step sound plays then, and KeeperPrints puts the print under that boot (`sole`).
## Hidden while seated and while driving (drive_car.gd).

const MODEL := {"f": "granddaughter", "m": "grandson"}
const LAYER := 1 << 17     ## the body's own render layer; every camera sees it, the wet-print decals (cull_mask 1) don't
const HIP_X := 0.16        ## each hip's offset from the middle
const HEM := 0.675         ## m: just under the coat's hem (keeper_kit.py HEM); below it the model is jeans and boots, all round
const TURN := 0.35         ## rad: the legs turn toward a sideways walk, at most this far from where you look: turned further, the lean (`_slant`) goes across the boots and skews them
const WIDE := 0.06        ## m further out each foot goes in a sidestep, so they pass each other
const BACK := 0.08         ## m: the body stands this far behind the eye
const LOOK_DOWN := 1.3     ## rad: as far down as the player looks (player.gd)
const RIM := 12             ## points kept of each leg's cut edge (`_slant` holds them all out of view)
const SPARE := 0.05         ## m further back than that needs
const AIR := 0.1            ## s off the floor before it is a fall, not a bump in the ground

var player: Node3D
var person: Guest
var legs: Array = []       ## the person's joints, by the same names as a guest's
var knees: Array = []
var arms: Array = []
var elbows: Array = []
var feet: Array = []
var torso: Node3D
var head: Node3D
var arm_hang := 0.07
var carrying := false
var _whole: MeshInstance3D   ## all of the keeper
var _legs: MeshInstance3D    ## and what your own eyes see of them
static var _cuts := {}       ## a keeper's mesh -> its legs
var _rim: Array = []       ## the cut edge: [[bone, weight, the point as that bone holds it], ...] per point
static var _rims := {}     ## a keeper's mesh -> that
var _back := 0.0           ## how far the legs lean back, m a metre up
var _off := 0.0            ## s off the floor
var _yaw := 0.0            ## the legs' heading, relative to the look
var _dir := 1.0            ## 1 walking forward, -1 backing up
var _eyes := false         ## `own_eyes`
var qa_whole := false      ## tools/qa_ground.gd QA_SELF: shown whole from another camera
var keeper := ""           ## "f" or "m"; empty: the run's (`g.keeper`). The title's portraits set it.
var wear = null            ## what it has on (Wardrobe); null: the run's, or what they came in for the title's portraits
var _held: Array = []      ## the shadows of what you hold (`_held_shadow`)
var _key := ""             ## the model it is built from


func _init(p: Node3D) -> void:
	player = p
	name = "KeeperBody"


func _ready() -> void:
	add_to_group("keeper_wear")
	_build()


func who() -> String:
	return keeper if keeper != "" else Wardrobe.who()


func outfit() -> Dictionary:
	return wear if wear != null else ({} if keeper != "" else GameState.g.get("wear", {}))


## Something else was put on (Wardrobe.put_on): another hat is another model, a dye only its texture.
func redress() -> void:
	if Wardrobe.model(who(), outfit()) != _key:
		person.free()
		_build()
	else:
		_paint()


func _paint() -> void:
	var tex := Wardrobe.texture(_key, outfit())
	person.face_mat.albedo_texture = tex if tex else load("res://assets/models/tripo/%s_BodyTex.webp" % _key)


func _build() -> void:
	_key = Wardrobe.model(who(), outfit())
	person = Guest.new()
	person.data = {"look": {"tripo": _key, "coat": Wardrobe.OWN[who()].coat}, "key": "keeper", "name": ""}
	add_child(person)
	person.build()
	person.remove_from_group("guests")   # a body, not a guest: no seat, needs or patience
	person.rotation.y = PI   # the model faces +Z, the keeper -Z
	torso = person.torso
	head = person.head
	legs = person.legs
	knees = person.knees
	arms = person.arms
	elbows = person.elbows
	arm_hang = person.arm_hang
	feet = person.skin.foot.nodes
	person.skin.drawn = true   # walked on physics frames
	_whole = person.person.find_children("*", "MeshInstance3D", true, false).filter(func(m): return m.skin != null)[0]
	_whole.layers = LAYER | Guest.FACE_LAYER   # off layer 1, so the floor's decals (WetPrints) don't paint over your own boots
	_legs = MeshInstance3D.new()
	_legs.name = "OwnLegs"
	if not _cuts.has(_whole.mesh):
		_cuts[_whole.mesh] = _cut(_whole)
	_legs.mesh = _cuts[_whole.mesh]
	_rim = _rims[_whole.mesh]
	_back = 0.0
	_whole.add_sibling(_legs)
	_legs.transform = _whole.transform
	_legs.skin = _whole.skin
	_legs.skeleton = _whole.skeleton
	_legs.layers = LAYER
	_legs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # the whole body throws it
	_paint()
	_show()


func _process(_dt: float) -> void:
	_show()
	_held_shadow()


## The keeper's hands (Hands), when they are this body's own to follow: on foot, seen through their own eyes.
func _hands() -> Hands:
	var h: Hands = player.hands if player != null and "hands" in player else null
	return h if h != null and visible and player.cam.current and not qa_whole and h._layer.visible else null


## From the mittens' own little world (Hands draws them over the picture) to the real one, by the eye both look through.
func _from_hands(h: Hands) -> Transform3D:
	return player.cam.global_transform * h._cam.global_transform.affine_inverse()


## The shadow's arms go where your mittens are, so it carries, chops, digs and holds up the lantern as you do; its head tips as you look.
func _reach_as_held() -> void:
	var h := _hands()
	if h == null:
		return
	head.rotation.x = clampf(-player.cam.rotation.x, -0.6, 0.6) * 0.7
	if h.held == null or not h._hand.visible:
		return
	var to := _from_hands(h)
	for arm: Node3D in h._held_arms():
		person.reach_arm(0 if arm.name == &"armL" else 1, to * arm.global_position)


## What you hold throws its shadow too: the same meshes, unseen, where they are held.
func _held_shadow() -> void:
	var h := _hands()
	var shown := []
	if h != null and h.held != null and h._hand.visible:
		var arms_held := h._held_arms()
		for m: MeshInstance3D in h.held.find_children("*", "MeshInstance3D", true, false):
			if m.skin == null and m.mesh != null and m.is_visible_in_tree() and not arms_held.any(func(a): return a.is_ancestor_of(m)):
				shown.append(m)
	while _held.size() < shown.size():
		var c := MeshInstance3D.new()
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		c.layers = LAYER | Guest.FACE_LAYER   # as the body: a held lantern's own light passes it
		c.top_level = true
		c.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # posed every frame
		add_child(c)
		_held.append(c)
	for i in _held.size():
		_held[i].visible = i < shown.size()
		if i < shown.size():
			_held[i].mesh = shown[i].mesh
			_held[i].global_transform = player.cam.get_global_transform_interpolated() * h._cam.global_transform.affine_inverse() * shown[i].global_transform


## Another camera is your own eyes for a while (getting into the car, CarClimb): only the shadow is seen of you.
func own_eyes(on: bool) -> void:
	_eyes = on
	_show()
	_legs.visible = not on


## Only the legs for your own eyes, the whole keeper for any other camera.
func _show() -> void:
	var own: bool = player != null and (player.cam.current or _eyes) and not qa_whole
	_legs.visible = own
	_whole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if own else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	person.skin.eyes.visible = not own


const SCARF := {"f": Color("#C4291F"), "m": Color("#2C4F86")}   ## as on their coats
const BARE := {"f": "granddaughter_bare", "m": "grandson"}   ## the build whose coat is whole with the head off: hers without the long hair

## Your own eyes see the coat and its upper arms too, not only the legs (skiing, ski_run.gd): the head and the forearms, which the
## first-person mittens stand in for, are drawn in to a point inside the scarf and the sleeves, so there is nothing to see into.
func bare() -> void:
	var src: Node = load("res://assets/models/tripo/%s.glb" % BARE[who()]).instantiate()
	var mi: MeshInstance3D = src.find_children("*", "MeshInstance3D", true, false).filter(func(m): return m.skin != null)[0]
	if not _cuts.has(mi.mesh):
		_cuts[mi.mesh] = _stump(mi)
	_legs.mesh = _cuts[mi.mesh]
	_legs.skin = mi.skin
	var mat := mi.mesh.surface_get_material(0).duplicate() as BaseMaterial3D
	var dyed := Wardrobe.texture(BARE[who()], outfit())
	if dyed:
		mat.albedo_texture = dyed
	_legs.set_surface_override_material(0, mat)
	var wool := StandardMaterial3D.new()
	wool.vertex_color_use_as_albedo = true
	wool.albedo_color = SCARF[who()]
	wool.roughness = 0.95
	_legs.set_surface_override_material(1, wool)
	src.free()


static func _stump(mi: MeshInstance3D) -> ArrayMesh:
	var bind := {}
	for b in mi.skin.get_bind_count():
		bind[String(mi.skin.get_bind_name(b)).trim_prefix("b_")] = b
	var into := {bind.Head: bind.Torso}   # bone -> the one that carries its joint
	var at := {bind.Head: mi.skin.get_bind_pose(bind.Head).affine_inverse().origin}
	for side in ["L", "R"]:
		for part in ["Elbow", "Fing"]:
			into[bind[part + side]] = bind["Arm" + side]
			at[bind[part + side]] = mi.skin.get_bind_pose(bind["Elbow" + side]).affine_inverse().origin
	var out := ArrayMesh.new()
	for s in mi.mesh.get_surface_count():
		var arr := mi.mesh.surface_get_arrays(s)
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var bo: PackedInt32Array = arr[Mesh.ARRAY_BONES]
		var we: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
		var per := bo.size() / vs.size()
		for v in vs.size():
			var held := {}
			for k in per:
				var b := bo[v * per + k]
				if into.has(b):
					held[at[b]] = float(held.get(at[b], 0.0)) + we[v * per + k]
					bo[v * per + k] = into[b]
			if Vector2(vs[v].x / 0.27, vs[v].z / 0.24).length() < 1.0 and vs[v].y > 1.19:   # and the coat's own scarf, under the knitted one
				held[at[bind.Head]] = maxf(held.get(at[bind.Head], 0.0), 0.3 * smoothstep(1.19, 1.25, vs[v].y))
			for p: Vector3 in held:
				var way: float = held[p]
				if p == at[bind.Head]:   # the head comes off, and the neck's rim goes down inside the scarf
					way = smoothstep(0.0, 0.3, way)
				vs[v] = vs[v].lerp(p - Vector3(0, 0.12 if p == at[bind.Head] else 0.0, 0), way)
		arr[Mesh.ARRAY_VERTEX] = vs
		arr[Mesh.ARRAY_BONES] = bo
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if per == 8 else 0)
	var own: Node = load("res://assets/models/own_scarf.glb").instantiate()
	var knit: Array = (own.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh.surface_get_arrays(0)
	own.free()
	var bones := PackedInt32Array()
	var hold := PackedFloat32Array()
	for v in (knit[Mesh.ARRAY_VERTEX] as PackedVector3Array).size():
		bones.append_array([bind.Torso, 0, 0, 0])
		hold.append_array([1.0, 0.0, 0.0, 0.0])
	knit[Mesh.ARRAY_BONES] = bones
	knit[Mesh.ARRAY_WEIGHTS] = hold
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, knit)
	return out


## The triangles of `mi` below the coat's hem, the mittens hanging beside them left out.
func _cut(mi: MeshInstance3D) -> ArrayMesh:
	var out := ArrayMesh.new()
	var edge := {}   # [leg, which way round it] -> [how far out, the point's bones]
	var xf: Transform3D = person.skin._rel(mi)
	var arm := {}
	for b in mi.skin.get_bind_count():
		for k in ["Arm", "Elbow", "Fing"]:
			if String(mi.skin.get_bind_name(b)).begins_with("b_" + k):
				arm[b] = true
	for s in mi.mesh.get_surface_count():
		var arr := mi.mesh.surface_get_arrays(s)
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var bo: PackedInt32Array = arr[Mesh.ARRAY_BONES]
		var we: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
		var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var per := bo.size() / maxi(1, vs.size())
		var ok := PackedByteArray()
		ok.resize(vs.size())
		for v in vs.size():
			var on_arm := 0.0
			for k in per:
				if arm.has(bo[v * per + k]):
					on_arm += we[v * per + k]
			ok[v] = 1 if (xf * vs[v]).y < HEM and on_arm < 0.5 else 0
		var tris := PackedInt32Array()
		for t in range(0, ix.size(), 3):
			if ok[ix[t]] and ok[ix[t + 1]] and ok[ix[t + 2]]:
				tris.append_array(PackedInt32Array([ix[t], ix[t + 1], ix[t + 2]]))
			else:
				for v: int in [ix[t], ix[t + 1], ix[t + 2]]:   # a triangle across the cut: its kept corners are the edge
					var at := xf * vs[v]
					if not ok[v] or at.y < HEM - 0.06:
						continue
					var side := signf(at.x)
					var r := Vector2(at.x - side * HIP_X, at.z)
					var key := [side, posmod(roundi(r.angle() / TAU * RIM), RIM)]
					if not edge.has(key) or r.length() > edge[key][0]:
						var held := []
						for k in per:
							if we[v * per + k] > 0.0:
								held.append([mi.skin.get_bind_bone(bo[v * per + k]) if mi.skin.get_bind_name(bo[v * per + k]) == &"" else person.skin.skel.find_bone(mi.skin.get_bind_name(bo[v * per + k])),
									we[v * per + k], mi.skin.get_bind_pose(bo[v * per + k]) * vs[v]])
						edge[key] = [r.length(), held]
		if not tris.is_empty():
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, TripoSkin._sub_arrays(arr, tris))
			out.surface_set_material(out.get_surface_count() - 1, mi.mesh.surface_get_material(s))
	assert(out.get_surface_count() > 0 and edge.size() > RIM, "no legs under the keeper's coat")
	_rims[mi.mesh] = edge.values().map(func(e): return e[1])
	return out


## Where boot `i` (0 left, 1 right) stands on the ground, in world space: its middle.
func sole(i: int) -> Vector3:
	var f: Dictionary = person.skin.foot
	var at: Vector3 = (feet[i] as Node3D).global_transform * Vector3(0, -f.ankle, (f.heel + f.toe) / 2.0)
	return Vector3(at.x, player.global_position.y, at.z)


## How far the lowest heel or toe is over the body's own feet level, as the legs are posed now.
func _low() -> float:
	var f: Dictionary = person.skin.foot
	var low := INF
	for foot: Node3D in feet:
		for z: float in [f.heel, f.toe * Gait.BALL]:
			low = minf(low, (foot.global_transform * Vector3(0, -f.ankle, z)).y)
	return low - global_position.y


## Called every physics frame by the player. `moving` is the walk input in the player's own frame (x right, y back),
## `speed` how fast that walks.
func update(dt: float, moving: Vector2, seated: bool, speed := 0.0) -> void:
	var gait: Gait = person._gaiter()
	visible = not seated and (player.cam.current or qa_whole)   # not in cinematics or other cameras: the cut chest is only for your eyes
	if not visible:
		gait.reset()
		return
	var crouch := float(player.crouch)
	var sink: Variant = player.get("sink")   # in deep snow the legs stand down the trench (Player._deep); a driver or sitter has none
	position = Vector3(0, -(float(sink) if sink != null else 0.0), BACK)
	_off = 0.0 if player.is_on_floor() else _off + dt
	var flying: bool = _off > AIR or _off > 0.0 and player.velocity.y > 1.0
	var going := speed * minf(1.0, moving.length()) if moving.length() > 0.05 and not flying else 0.0
	var side := 0.0
	if moving.length() > 0.05:   # the legs face the way you walk; backing up they step backwards
		var a := atan2(-moving.x, -moving.y)
		side = absf(sin(a))
		_dir = 1.0 if absf(a) <= PI * 0.6 else -1.0
		if _dir < 0.0:
			a = wrapf(a + PI, -PI, PI)
		_yaw = lerp_angle(_yaw, clampf(a, -TURN, TURN), 1.0 - exp(-dt * 10.0))
	else:
		_yaw = lerp_angle(_yaw, 0.0, 1.0 - exp(-dt * 6.0))
	person.rotation.y = PI + _yaw
	# the steps keep time with player.bob (foot 0 lands on its even multiples of PI, foot 1 on the odd ones, with the step
	# sound), so the step is as long as that takes at this speed
	gait.quiet = true
	var fast := clampf((going - 1.2) / 2.4, 0.0, 1.0)
	gait.down = lerpf(Gait.DOWN, 0.42, fast)   # a quick step is less time on the ground, and lands nearer
	gait.ahead = lerpf(Gait.AHEAD, 0.17, fast)
	gait.squat = 0.2 * crouch + float(player.dip)
	gait.lean = 0.25 * crouch
	gait.back = _dir < 0.0
	gait.st.roll = lerpf(1.0, 0.3, side)   # sideways a foot comes down flat
	gait.st.wide = lerpf(gait.st.wide, WIDE * side, 1.0 - exp(-dt * 8.0))
	if flying:
		gait.fly(dt, player.velocity.y, clampf(Vector2(player.velocity.x, player.velocity.z).length() / 3.6, 0.0, 1.0))
		_reach_as_held()
		_slant(dt)
		return
	if gait.air >= 0.0:
		gait.land()
	if going > 0.0:
		var v := maxf(0.05, lerpf(gait.v, going, 1.0 - exp(-dt * 10.0)))
		gait.st.step = v * PI / (2.2 + speed * 3.8) / (0.7 * gait.leg() * sqrt(clampf(v, 0.02, 3.0) / 0.9))
		gait.ph = float(player.bob) / TAU
	gait.walk(dt, going)
	if going > 0.0:
		gait.ph = float(player.bob) / TAU
	_reach_as_held()
	gait.plant()   # now, so a print goes under the boot as it stands (KeeperPrints)
	_slant(dt)


## Where the legs' cut edge is as they are posed now, before they lean back: in this node's space.
func _edge() -> Array:
	var skel: Skeleton3D = person.skin.skel
	var to: Transform3D = person.transform * person.skin._rel(_whole)
	return _rim.map(func(held):
		var at := Vector3.ZERO
		for h in held:
			at += skel.get_bone_global_pose(h[0]) * (h[2] as Vector3) * float(h[1])
		return to * at)


## Your own eyes' legs lean back from the boots, enough that all of their cut edge stays out of view however far down you look.
## The same wherever you look, so looking up and down never moves them; the boots stay where the whole keeper's (its shadow, its
## prints) are. It leans as far as the stride has needed, and eases back only slowly, so a step never rocks it.
func _slant(dt: float) -> void:
	var eye: float = player.eye_now + 0.035 * float(GameState.settings.get("bob", 1.0))   # at the top of its bob
	var view := tan(maxf(0.0, LOOK_DOWN + deg_to_rad(float(GameState.settings.get("fov", 68.0))) * 0.5 - PI / 2.0))   # the view's bottom edge, past straight down
	var need := 0.0
	for at: Vector3 in _edge():
		need = maxf(need, ((eye - at.y) * view + SPARE - BACK - at.z) / maxf(at.y, 0.2))
	_back = maxf(need, lerpf(_back, need, 1.0 - exp(-dt * 0.6)))
	var back := person.basis.inverse() * Vector3(0, 0, _back)
	var slant := Transform3D(Basis(Vector3.RIGHT, Vector3.UP + back, Vector3.BACK), Vector3.ZERO)
	var up: Transform3D = person.skin._rel(_legs.get_parent())
	_legs.transform = up.affine_inverse() * slant * up * _whole.transform
