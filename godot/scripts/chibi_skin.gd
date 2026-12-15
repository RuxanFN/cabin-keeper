class_name ChibiSkin
extends Node3D
## Test (`-- --chibi`): a Tripo chibi drawn in place of a guest's procedural body. The guest logic still poses the hidden
## rig; this only watches the guest and picks a clip. Not fitted: bowl, carried bag, loft ladder.

const NAMES := ["scarf", "fisherman", "elf", "hockey", "detective"]
const ANIMS := "res://assets/models/chibi/guest_fisherman_anim.glb"
const HEIGHT := 1.75 / 0.98
const WALK_RATE := 1.8      ## clip speed per m/s walked

static var _libs := {}      ## model name -> its own copy of the clips

var guest: Guest
var anim: AnimationPlayer
var skel: Skeleton3D
var _last := Vector3.ZERO


static func on() -> bool:
	return "--chibi" in OS.get_cmdline_user_args()


static func dress(g: Guest) -> void:
	var costume: String = g.data.look.get("costume", "")
	if costume != "" and not costume in NAMES:
		return   # the snowman, the nutcracker... keep their own bodies
	for mi in g.person.find_children("*", "MeshInstance3D", true, false):
		mi.layers = 0   # not drawn; visibility is left to the guest's own code
	var s := ChibiSkin.new()
	s.guest = g
	var which: String = costume if costume != "" else NAMES[hash(g.data.key) % NAMES.size()]
	var model: Node3D = load("res://assets/models/chibi/guest_%s_rig.glb" % which).instantiate()
	model.scale = Vector3.ONE * HEIGHT
	s.add_child(model)
	s.skel = model.find_children("*", "Skeleton3D", true, false)[0]
	s.anim = AnimationPlayer.new()
	s.skel.get_parent().get_parent().add_child(s.anim)   # the clips' tracks start at "Armature/..."
	s.anim.add_animation_library("", library(which, model))
	g.add_child(s)


## The five exports disagree on axes (and the clips' file on a sixth way), so each key is re-applied as a change from
## the rest pose, as Blender does. Only the hips move; its travel is turned into this model's axes.
static func library(which: String, model: Node3D) -> AnimationLibrary:
	if _libs.has(which):
		return _libs[which]
	var src: Node3D = load(ANIMS).instantiate()
	var from: AnimationPlayer = src.find_children("*", "AnimationPlayer", true, false)[0]
	var a_sk: Skeleton3D = src.find_children("*", "Skeleton3D", true, false)[0]
	var b_sk: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
	var a_up := _above(a_sk, src)
	var b_up := _above(b_sk, model)
	var lib := AnimationLibrary.new()
	for n in from.get_animation_list():
		var short := String(n).trim_suffix("_001")
		var a: Animation = from.get_animation(n).duplicate(true)
		if short in ["idle", "walk", "sit"]:
			a.loop_mode = Animation.LOOP_LINEAR
		for t in range(a.get_track_count() - 1, -1, -1):
			var bone := a.track_get_path(t).get_concatenated_subnames()
			var ia := a_sk.find_bone(bone)
			var ib := b_sk.find_bone(bone)
			var kind := a.track_get_type(t)
			if ib < 0 or (kind == Animation.TYPE_POSITION_3D and not bone.ends_with("Hips")) or kind == Animation.TYPE_SCALE_3D:
				a.remove_track(t)
				continue
			var ra := a_sk.get_bone_rest(ia)
			var rb := b_sk.get_bone_rest(ib)
			for k in a.track_get_key_count(t):
				var v = a.track_get_key_value(t, k)
				if kind == Animation.TYPE_ROTATION_3D:
					a.track_set_key_value(t, k, rb.basis.get_rotation_quaternion() * ra.basis.get_rotation_quaternion().inverse() * v)
				else:   # hips: its parent is the skeleton itself
					var travel: Vector3 = a_up.basis * (v - ra.origin)
					travel *= (b_up * rb.origin).y / (a_up * ra.origin).y
					a.track_set_key_value(t, k, rb.origin + b_up.basis.inverse() * travel)
		lib.add_animation(short, a)
	src.free()
	_libs[which] = lib
	return lib


## The transform from a skeleton's space to its model's.
static func _above(n: Node3D, root: Node3D) -> Transform3D:
	var x := Transform3D.IDENTITY
	while n != root:
		x = n.transform * x
		n = n.get_parent() as Node3D
	return x


func _process(dt: float) -> void:
	var moved := Vector2(guest.position.x - _last.x, guest.position.z - _last.z).length() / maxf(dt, 0.001)
	_last = guest.position
	var sitting: bool = not guest.lying and (guest.sit_a != null and guest.sit_a.k > 0.45 \
		or guest.state in ["sitting", "fed"] or (guest.state == "asleep" and guest.anim == ""))
	var want := "sit" if sitting else ("walk" if moved > 0.1 and moved < 3.0 and not guest.lying else "idle")
	if anim.current_animation != want:
		anim.play(want, 0.35)
	anim.speed_scale = moved * WALK_RATE if want == "walk" else (0.0 if guest.lying else 1.0)
	# seated: hips onto the chair, where the hidden rig has them (seat height + 0.08)
	var at := Vector3.ZERO
	if sitting:
		var hips: Vector3 = _above(skel, self) * skel.get_bone_global_pose(skel.find_bone("mixamorig_Hips")).origin
		at = Vector3(-hips.x, (guest.mgr.seat(guest.seat).h + 0.08) / guest.scale.y - hips.y, -hips.z)
	position = position.lerp(at, 1.0 - exp(-dt * 8.0))
