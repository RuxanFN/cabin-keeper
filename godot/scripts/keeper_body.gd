class_name KeeperBody
extends Node3D
## The keeper's own body, seen when you look down: the guests' person model (people.gltf) in a cozy winter outfit (a green
## parka with a cream fleece trim, the red scarf and mittens of the first-person hands, a red beanie, brown cord trousers
## and fur-cuffed boots). The head only throws a shadow (the camera sits in it).
## The arms hang at your sides and swing while the mittens are empty; holding something, Hands draws them on screen
## (held out in front of you) and these only throw the shadow.
## The legs walk the guests' walk (Guest.stride) on the keeper's own step phase (`player.bob`, one footfall every PI): a
## foot comes down on every footfall, the step sound plays then, and KeeperPrints puts the print under that boot (`sole`).
## Hidden while seated and while driving (drive_car.gd).

const LOOK := {"coat": 0x3E6B4A, "coatStyle": "parka", "trim": 0xF4E8D4, "scarf": 0xC0392B, "mitt": 0xC0392B, "hatColor": 0xB8322E,
	"hatTrim": 0xF4E8D4, "pants": 0x5C4636, "boots": 0x6B4530, "hair": 0x5A3720, "skin": 0xE0AC85}
const HIP_X := 0.1         ## each hip's offset from the middle
const BACK := 0.18         ## the body stands this far behind the eye, as your eyes are ahead of your hips: looking down
                           ## the boots show past the knees instead of under the hips
const TURN := 1.2          ## rad: the legs turn toward a sideways walk, at most this far from where you look
const CUT := 0.52          ## person-local height above which nothing is drawn for your own eyes: the coat and the hips go (they
                           ## hid the legs and boots looking down); a full copy of each cut piece still throws the whole shadow
const CLIP := """shader_type spatial;
render_mode cull_disabled;
uniform vec4 albedo : source_color = vec4(1.0);
uniform float roughness = 0.8;
instance uniform float cut_y = 1000.0;
varying float wy;
void vertex() { wy = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y; }
void fragment() {
	if (wy > cut_y) discard;
	ALBEDO = albedo.rgb * (FRONT_FACING ? 1.0 : 0.8);   // past the cut the coat reads as solid, just a touch darker
	ROUGHNESS = roughness;
}
"""

var player: Node3D
var person: Node3D
var legs: Array = []       ## the joints Guest.stride poses, by the same names as a guest's
var knees: Array = []
var arms: Array = []
var elbows: Array = []
var torso: Node3D
var head: Node3D
var carrying := false
var _arm_meshes: Array[MeshInstance3D] = []
var _arms_shown := false
var _w := {"ph": 0.0}
var _v := 0.0              ## walking speed, eased (Guest.stride's v)
var _step := 0.0           ## the current step's length, for `sole`
var _yaw := 0.0            ## the legs' heading, relative to the look
var _dir := 1.0            ## 1 walking forward, -1 backing up
var _clipped: Array[MeshInstance3D] = []
var qa_whole := false      ## tools/qa_ground.gd QA_SELF: shown whole from another camera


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
	arms = [_n("ArmL"), _n("ArmR")]
	elbows = [_n("ElbowL"), _n("ElbowR")]
	for j in [torso, head] + legs + knees + arms + elbows:
		j.rotation_order = EULER_ORDER_XYZ
	arms[0].rotation.z = 0.07   # as a guest's: a little out from the coat
	arms[1].rotation.z = -0.07
	for a in arms:
		_arm_meshes.append_array(a.find_children("*", "MeshInstance3D", true, false))
	_cut_chest()


func _n(n: String) -> Node3D:
	return person.find_child(n, true, false) as Node3D


func _dress() -> void:
	var o := LOOK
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
	_show("Hat_beanie", true)
	_show("Coat_parka", true)
	for k in ["CoatBody", "Button0", "Button1", "Button2", "Backpack", "Pack_peddler", "Coat_cape", "Coat_sweater"]:
		_show(k, false)
	# shadow only: the head, hood and collar (the camera is inside them); the arms too until `_show_arms`
	for part in ["Head", "Neck", "ArmL", "ArmR", "Scarf", "ScarfTail", "Hat_beanie", "ParkaHood", "ParkaRuff"]:
		var p := _n(part)
		if p == null:
			continue
		var ms: Array = p.find_children("*", "MeshInstance3D", true, false)
		if p is MeshInstance3D:
			ms.append(p)
		for mi in ms:
			(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY


## Every visible piece reaching above CUT draws through CLIP (cut at the chest) and leaves its shadow to a full copy.
func _cut_chest() -> void:
	var sh := Shader.new()
	sh.code = CLIP
	var inv := person.global_transform.affine_inverse()
	var mats := {}
	for mi in person.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY or not m.is_visible_in_tree():
			continue
		if ((inv * m.global_transform) * m.get_aabb()).end.y < CUT:
			continue
		var shadow := m.duplicate(0) as MeshInstance3D
		for c in shadow.get_children():
			c.free()
		shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		m.add_sibling(shadow)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in m.mesh.get_surface_count():
			var src := m.get_active_material(i) as BaseMaterial3D
			if src == null:
				continue
			if not mats.has(src):
				var cm := ShaderMaterial.new()
				cm.shader = sh
				cm.set_shader_parameter("albedo", src.albedo_color)
				cm.set_shader_parameter("roughness", src.roughness)
				mats[src] = cm
			m.set_surface_override_material(i, mats[src])
		_clipped.append(m)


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
	return Vector3(hip.x, player.global_position.y, hip.z) + fwd.normalized() * _step * 0.5


## The arms are drawn only while the mittens are empty: holding something, Hands draws them on screen.
func _show_arms(on: bool) -> void:
	if on == _arms_shown:
		return
	_arms_shown = on
	for m in _arm_meshes:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY


## Called every physics frame by the player. `moving` is the walk input in the player's own frame (x right, y back),
## `speed` how fast that walks.
func update(dt: float, moving: Vector2, seated: bool, speed := 0.0) -> void:
	visible = not seated and (player.cam.current or qa_whole)   # not in cinematics or other cameras: the cut chest is only for your eyes
	if not visible:
		return
	var crouch := float(player.crouch)
	position = Vector3(0, -crouch * 0.18, BACK)
	var hands = player.get("hands")
	_show_arms(hands != null and hands.held == null and not GameState.ui_open)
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
	for i in 2:   # crouching: thighs forward, knees bent, the body lowered above
		legs[i].rotation.x -= crouch * 0.9
		knees[i].rotation.x += crouch * 1.5
	torso.rotation.x += crouch * 0.25   # +x leans the model forward
	var cut_y := 1000.0 if qa_whole else (person.global_transform * Vector3(0, CUT, 0)).y
	for m in _clipped:
		m.set_instance_shader_parameter("cut_y", cut_y)
