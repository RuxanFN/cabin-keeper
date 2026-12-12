class_name KeeperBody
extends Node3D
## The keeper's own body, seen when you look down: the guests' person model (people.gltf) in a cozy winter outfit (a green
## parka with a cream fleece trim, the red scarf and mittens of the first-person hands, a red beanie, denim jeans
## and wheat work boots from keeper_legs.glb). FPS legs: your own eyes see only the legs (thighs, shins, boots); everything above throws its
## shadow only, so the whole keeper is in the shadow. The legs stand behind the eye by just enough that the tops of the
## thighs stay under the bottom edge of the view (`_back`), so you never see that they are only legs.
## The legs walk the guests' walk (Guest.stride) on the keeper's own step phase (`player.bob`, one footfall every PI): a
## foot comes down on every footfall, the step sound plays then, and KeeperPrints puts the print under that boot (`sole`).
## Hidden while seated and while driving (drive_car.gd).

const LOOK := {"coat": 0x3E6B4A, "coatStyle": "parka", "trim": 0xF4E8D4, "scarf": 0xC0392B, "mitt": 0xC0392B, "hatColor": 0xB8322E,
	"hatTrim": 0xF4E8D4, "pants": 0x5C4636, "boots": 0x6B4530, "hair": 0x5A3720, "skin": 0xE0AC85}
## The grandson's own outfit (Kevin 2026-12-12: the two wear different clothes), over LOOK: 1.0's grandson arms already
## have a red wool sleeve, dark cuffs and leather mittens, so a red wool coat, leather mitts, a navy scarf and a charcoal
## earflap hat. The granddaughter wears LOOK: the green parka, red scarf, mittens and beanie.
const LOOK_M := {"coat": 0x9E3A2E, "trim": 0x3A2E28, "scarf": 0x2F4058, "mitt": 0x7A4A2A, "hatColor": 0x3E4249, "hatTrim": 0xE8DCC8,
	"pants": 0x3F4452, "hat": "Hat_earflap"}
const HAIR := {"f": "Hair_long", "m": "Hair_short"}   ## Kevin 2026-12-12: the title shows who keeps the inn, face and all
const HAIR_COLOR := {"f": 0xA4522A, "m": 0x4A2E1C}       ## auburn and dark brown, so the two read apart at a glance
const LEGS := "res://assets/models/keeper_legs.glb"
const LAYER := 1 << 17     ## the body's own render layer; every camera sees it, the wet-print decals (cull_mask 1) don't
const HIP_X := 0.1         ## each hip's offset from the middle
const TURN := 0.8          ## rad: the legs turn toward a sideways walk, at most this far from where you look
const BACK_MIN := -0.05    ## the legs come at most this far ahead of the eye (looking ahead or partly down)
const THIGH_TOP := 0.08    ## how far the thigh's top reaches above the hip joint, and its width: kept out of view

var player: Node3D
var person: Node3D
var legs: Array = []       ## the joints Guest.stride poses, by the same names as a guest's
var knees: Array = []
var arms: Array = []
var elbows: Array = []
var torso: Node3D
var head: Node3D
var carrying := false
var _upper: Array[MeshInstance3D] = []   ## what your own eyes don't see (shadow only), all but the legs
var _w := {"ph": 0.0}
var _v := 0.0              ## walking speed, eased (Guest.stride's v)
var _step := 0.0           ## the current step's length, for `sole`
var _lean := 0.0           ## rad the legs lean forward from the hips as you look down, so the boots come into view
var _yaw := 0.0            ## the legs' heading, relative to the look
var _dir := 1.0            ## 1 walking forward, -1 backing up
var qa_whole := false      ## tools/qa_ground.gd QA_SELF: shown whole from another camera
var keeper := ""           ## "f" or "m"; empty: the run's (`g.keeper`). The title's portraits set it.


func _init(p: Node3D) -> void:
	player = p
	name = "KeeperBody"


func _ready() -> void:
	var root: Node3D = load("res://assets/models/people.gltf").instantiate()
	person = root.get_node("Person")
	root.remove_child(person)
	root.free()
	add_child(person)
	person.rotation.y = PI   # the model faces +Z, the keeper -Z
	_dress()
	torso = _n("Torso")
	head = _n("Head")
	legs = [_n("LegL"), _n("LegR")]
	knees = [_n("KneeL"), _n("KneeR")]
	_wear_jeans()
	arms = [_n("ArmL"), _n("ArmR")]
	elbows = [_n("ElbowL"), _n("ElbowR")]
	for j in [torso, head] + legs + knees + arms + elbows:
		j.rotation_order = EULER_ORDER_XYZ
	arms[0].rotation.z = 0.07   # as a guest's: a little out from the coat
	arms[1].rotation.z = -0.07
	var leg_meshes: Array = legs[0].find_children("*", "MeshInstance3D", true, false) + legs[1].find_children("*", "MeshInstance3D", true, false)
	for m in person.find_children("*", "MeshInstance3D", true, false):
		if not m in leg_meshes:   # not is_visible_in_tree(): a scene still behind the loading screen is hidden, so nothing was
			_upper.append(m)
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	for m in person.find_children("*", "MeshInstance3D", true, false):
		m.layers = LAYER   # off layer 1, so the floor's decals (WetPrints) don't paint over your own boots


func _n(n: String) -> Node3D:
	return person.find_child(n, true, false) as Node3D


## What keeper `who` ("f" or "m") wears.
static func look_for(who: String) -> Dictionary:
	var o := LOOK.duplicate()
	o.hat = "Hat_beanie"
	if who == "m":
		o.merge(LOOK_M, true)
	o.hair = HAIR_COLOR["m" if who == "m" else "f"]
	return o


func _dress() -> void:
	var who: String = keeper if keeper != "" else String(GameState.g.get("keeper", "f"))
	if not HAIR.has(who):
		who = "f"
	var o := look_for(who)
	var coat := Guest.c(o.coat)
	var col := {"Skin": Guest.c(o.skin), "Coat": coat, "CoatDark": coat.darkened(0.28), "Trim": Guest.c(o.trim), "Scarf": Guest.c(o.scarf),
		"Hair": Guest.c(o.hair), "Hat": Guest.c(o.hatColor), "HatTrim": Guest.c(o.hatTrim), "Mitt": Guest.c(o.mitt),
		"Pants": Guest.c(o.pants), "Boots": Guest.c(o.boots)}
	var mats := {}
	for mi in person.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var m := mi.get_active_material(i) as BaseMaterial3D
			if m == null:
				continue
			var k := m.resource_name
			if not mats.has(k):
				var cl := m.duplicate() as BaseMaterial3D
				if col.has(k):
					cl.albedo_color = col[k]
				mats[k] = cl
			mi.set_surface_override_material(i, mats[k])
	for n in Guest.VARIANTS + Guest.D.PERSON_HATS.values():
		_show(n, false)
	for n in person.find_children("Armor_*", "Node3D", true, false) + person.find_children("Costume_*", "Node3D", true, false):
		n.visible = false
	_show(o.hat, true)
	_show("Coat_parka", true)
	_show(HAIR[who], true)   # the granddaughter's long hair, the grandson's short cut
	for k in ["CoatBody", "Button0", "Button1", "Button2", "Backpack", "Pack_peddler", "Coat_cape", "Coat_sweater"]:
		_show(k, false)


## The keeper's own jeans and work boots (blender/build_keeper_legs.py) in place of the guests' plain legs. Its meshes are
## in the Person's frame, so they go on at rest and keep where they are under the joint that moves them.
func _wear_jeans() -> void:
	var kit: Node3D = load(LEGS).instantiate()
	person.add_child(kit)
	for i in 2:
		var sd := "L" if i == 0 else "R"
		for j in [legs[i], knees[i]]:   # the guests' own legs, boots, cuffs and laces (the Knee joint is a plain Node3D)
			for c in j.get_children():
				if c is MeshInstance3D:
					c.visible = false
		for pair in [["Leg_" + sd, legs[i]], ["Knee_" + sd, knees[i]]]:
			var grp := kit.find_child(pair[0], true, false)
			for m in grp.get_children():
				m.reparent(pair[1], true)
	kit.queue_free()


func _show(n: String, on: bool) -> void:
	var x := _n(n)
	if x:
		x.visible = on


## Where foot `i` (0 left, 1 right) meets the ground at its footfall, in world space: the hip, reached forward along the
## walking direction by half a step (Guest.stride lands each foot half a step ahead of the hip), or back, backing up.
func sole(i: int) -> Vector3:
	var hip := person.global_transform * Vector3(HIP_X if i == 0 else -HIP_X, 0, 0)
	var fwd := -(global_basis * Basis(Vector3.UP, _yaw)).z * _dir
	fwd.y = 0.0
	var ahead := -global_basis.z
	ahead.y = 0.0
	return Vector3(hip.x, player.global_position.y, hip.z) + fwd.normalized() * _step * 0.5 + ahead.normalized() * 0.64 * sin(_lean)


## Called every physics frame by the player. `moving` is the walk input in the player's own frame (x right, y back),
## `speed` how fast that walks.
func update(dt: float, moving: Vector2, seated: bool, speed := 0.0) -> void:
	visible = not seated and (player.cam.current or qa_whole)   # not in cinematics or other cameras: the cut chest is only for your eyes
	if not visible:
		return
	var crouch := float(player.crouch)
	var sink: Variant = player.get("sink")   # in deep snow the legs stand down the trench (Player._deep); a driver or sitter has none
	position = Vector3(0, -crouch * 0.18 - (float(sink) if sink != null else 0.0), _back())
	var walking: bool = moving.length() > 0.05 and player.is_on_floor()
	_v = move_toward(_v, speed * minf(1.0, moving.length()) if walking else 0.0, dt * 8.0)
	if moving.length() > 0.05:   # the legs face the way you walk; backing up they step backwards
		var a := atan2(-moving.x, -moving.y)
		_dir = 1.0 if absf(a) <= PI * 0.6 else -1.0
		if _dir < 0.0:
			a = wrapf(a + PI, -PI, PI)
		_yaw = lerp_angle(_yaw, clampf(a, -TURN, TURN), 1.0 - exp(-dt * 10.0))
	else:
		_yaw = lerp_angle(_yaw, 0.0, 1.0 - exp(-dt * 6.0))
	person.rotation.y = PI + _yaw
	_step = _v * PI / (2.2 + _v * 3.8)
	# Guest.stride lands foot i at ph + PI*i = -PI/2, so foot 0 lands as player.bob passes an even multiple of PI and
	# foot 1 an odd one, with the step sound; backing up the walk runs in reverse
	_w.ph = float(player.bob) - PI / 2.0 if _dir > 0.0 else PI / 2.0 - float(player.bob)
	Guest.stride(self, _w, dt, _v, false)
	_lean = 0.3 * clampf((-float(player.cam.rotation.x) - 0.5) / 0.6, 0.0, 1.0) if not qa_whole else 0.0
	for i in 2:   # crouching: thighs forward, knees bent, the body lowered above; looking down the legs lean forward
		legs[i].rotation.x -= crouch * 0.9 + _lean
		knees[i].rotation.x += crouch * 1.5 + _lean * 0.4
	torso.rotation.x += crouch * 0.25   # +x leans the model forward
	if qa_whole and _upper.size() and _upper[0].cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
		for m in _upper:
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


## How far behind the eye the legs stand: the view's bottom edge reaches `edge` below the horizon, past straight down
## once you look down far; the tops of the thighs (a drop below the eye) must stay behind that edge.
func _back() -> float:
	if qa_whole:
		return BACK_MIN
	var cam: Camera3D = player.cam
	var edge := -cam.global_rotation.x + deg_to_rad(cam.fov) * 0.5
	if edge < 0.6:
		return BACK_MIN
	var top := person.global_position.y + (0.64 + THIGH_TOP) * person.scale.y
	var drop := cam.global_position.y - top
	# turned toward a sideways walk, one hip comes forward (and a thigh swings across): kept behind the edge too
	return maxf(BACK_MIN, drop * tan(edge - PI / 2.0) + THIGH_TOP + (HIP_X + THIGH_TOP) * absf(sin(_yaw)))
