class_name KeeperBody
extends Node3D
## The keeper's own body, seen when you look down: the grandson or the granddaughter, a clay figure like everyone else in town
## (assets/models/tripo/grandson.glb and granddaughter.glb, sculpted by tools/tripo/sculpt_grandson.py and
## sculpt_granddaughter.py, built as a Guest: the same face, eyes and ankles). FPS legs: your own eyes see only the jeans and
## boots, cut from the model at the coat's hem (`_cut`); the whole keeper throws the shadow, and shows from any other camera.
## Those legs lean back from the boots, so the tops of the thighs stay under the bottom edge of the view (`_slant`) and you
## never see that they are only legs.
## They walk as everyone does (Gait), on the keeper's own step phase (`player.bob`, one footfall every PI): a foot comes down on
## every footfall, the step sound plays then, and KeeperPrints puts the print under that boot (`sole`).
## Hidden while seated and while driving (drive_car.gd).

const MODEL := {"f": "granddaughter", "m": "grandson"}
const LAYER := 1 << 17     ## the body's own render layer; every camera sees it, the wet-print decals (cull_mask 1) don't
const HIP_X := 0.16        ## each hip's offset from the middle
const HEM := 0.675         ## m: just under the coat's hem (keeper_kit.py HEM); below it the model is jeans and boots, all round
const TURN := 0.8          ## rad: the legs turn toward a sideways walk, at most this far from where you look
const BACK := 0.08         ## m: the body stands this far behind the eye
const LOOK_DOWN := 1.3     ## rad: as far down as the player looks (player.gd)
const THIGH_TOP := 0.025   ## how far the legs' top edge may rise over the hem in a step
const THIGH := 0.1          ## and how far a thigh reaches out from it (measured .083 at the hem): kept out of view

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
var _yaw := 0.0            ## the legs' heading, relative to the look
var _dir := 1.0            ## 1 walking forward, -1 backing up
var qa_whole := false      ## tools/qa_ground.gd QA_SELF: shown whole from another camera
var keeper := ""           ## "f" or "m"; empty: the run's (`g.keeper`). The title's portraits set it.
var wear = null            ## what it has on (Wardrobe); null: the run's, or what they came in for the title's portraits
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


## Only the legs for your own eyes, the whole keeper for any other camera.
func _show() -> void:
	var own: bool = player != null and player.cam.current and not qa_whole
	_legs.visible = own
	_whole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if own else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	person.skin.eyes.visible = not own


## The triangles of `mi` below the coat's hem, the mittens hanging beside them left out.
func _cut(mi: MeshInstance3D) -> ArrayMesh:
	var out := ArrayMesh.new()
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
		if not tris.is_empty():
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, TripoSkin._sub_arrays(arr, tris))
			out.surface_set_material(out.get_surface_count() - 1, mi.mesh.surface_get_material(s))
	assert(out.get_surface_count() > 0, "no legs under the keeper's coat")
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
	var going := speed * minf(1.0, moving.length()) if moving.length() > 0.05 and player.is_on_floor() else 0.0
	if moving.length() > 0.05:   # the legs face the way you walk; backing up they step backwards
		var a := atan2(-moving.x, -moving.y)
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
	gait.squat = 0.2 * crouch
	gait.lean = 0.25 * crouch
	gait.st.roll = 1.0 if _dir > 0.0 else 0.3   # backing up there is no heel to land on first
	if going > 0.0:
		var v := maxf(0.05, lerpf(gait.v, going, 1.0 - exp(-dt * 10.0)))
		gait.st.step = v * PI / (2.2 + speed * 3.8) / (0.7 * gait.leg() * sqrt(clampf(v, 0.02, 3.0) / 0.9))
		gait.ph = float(player.bob) / TAU
	gait.walk(dt, going)
	if going > 0.0:
		gait.ph = float(player.bob) / TAU
	gait.plant()   # now, so a print goes under the boot as it stands (KeeperPrints)
	_slant(crouch)


## Your own eyes' legs lean back from the boots, enough that their cut tops stay out of view however far down you look. The
## same wherever you look, so looking up and down never moves them; the boots stay where the whole keeper's (its shadow, its
## prints) are.
func _slant(crouch: float) -> void:
	var eye: float = player.eye_now
	var top := (HEM + THIGH_TOP) * person.scale.y - 0.2 * crouch
	var edge := LOOK_DOWN + deg_to_rad(float(GameState.settings.get("fov", 68.0))) * 0.5 - PI / 2.0   # the view's bottom edge, past straight down
	# turned toward a sideways walk, one hip comes forward (and a thigh swings across): kept behind the edge too
	var hem := (eye - top) * tan(maxf(0.0, edge)) + THIGH + 0.06 * crouch + (HIP_X + THIGH) * absf(sin(_yaw))
	var back := person.basis.inverse() * Vector3(0, 0, maxf(0.0, hem - BACK) / top)
	var slant := Transform3D(Basis(Vector3.RIGHT, Vector3.UP + back, Vector3.BACK), Vector3.ZERO)
	var up: Transform3D = person.skin._rel(_legs.get_parent())
	_legs.transform = up.affine_inverse() * slant * up * _whole.transform
