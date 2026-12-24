class_name TownHold
## What the town's people hold while they're busy, and the arms that hold it: the rod off the dock, the knitting in the
## lap, a cup, a shopping bag (town_props.glb, build_town_props.py; the cup is the cabin's Item_mug). Works on any Guest
## with a TownIdle dictionary, standing, sitting or walking, in town or indoors; who holds what is the caller's say
## (TownLife._hold by the timetable, TownCrowd._go_home after a shop). TownIdle.tick calls `pose` last, over the gait, the
## seat's pose and the routines. Props are the body's own children, in its scale, so they stay upright when the arm swings.
## Cups and bags go in the left hand: the right one waves.

const GEAR := preload("res://assets/models/town_props.glb")
const MODEL := {"rod": "Item_icerod", "knit": "Item_knitting", "bag": "Item_paperbag"}
const BROOM := preload("res://assets/models/broom.glb")
const BEND := {"shovel": 0.3, "broom": 0.1}    ## how far they lean into it at work
const EYES_ON := {"knit": 0.42, "rod": 0.3, "shovel": 0.35, "broom": 0.35}   ## how far the head tips down to what they're at
const IN := 0.25                              ## s: a prop comes out and goes away this fast
const BEAT := {"mug": 2.8, "rod": 3.4, "knit": 3.0}   ## s: a sip, a lift of the rod, a look up from the needles
const MUG_AT := Vector3(0.072, 0.05, 0.0)     ## the mitten on the cup's handle, from the cup's foot
const MUG_RIM := Vector3(0.0, 0.094, -0.037)  ## the rim on the drinker's side
const MUG_SCALE := 0.9
const LAP := 0.27                             ## m, the knitting's needles above the hips


## Put `kind` ("rod", "knit", "mug", "bag") in `b`'s hands, or "" to put away what's there. `s` is their TownIdle dictionary;
## A shovel or broom is worked while TownChores sets `s.work`, else leaned on.
## a rod's line reaches `s.water` (world height) while they face `s.out` (the body's yaw), if they're set, and `s.cocoa` puts the marshmallows in a cup.
static func give(b: Guest, s: Dictionary, kind: String) -> void:
	if s.hold == kind:
		return
	if s.prop and is_instance_valid(s.prop):
		var old: Node3D = s.prop
		for n in old.find_children("Line", "Node3D", true, false) + old.find_children("Float", "Node3D", true, false):
			n.hide()
		var tw := old.create_tween()
		tw.tween_property(old, "scale", Vector3.ONE * 0.01, IN)
		tw.tween_callback(old.queue_free)
	s.hold = kind
	s.prop = null
	s.hold_t = 0.0
	s.beat_t = -1.0
	b.carrying = kind == "bag"   # the gait keeps that arm nearly still
	if kind == "":
		return
	s.do = "look"
	s.arm = b.arms.map(func(a): return a.quaternion)
	s.elbow = b.elbows.map(func(e): return e.quaternion)
	var p := Node3D.new()
	p.name = "Holding"
	var item: Node3D
	if kind == "mug":
		item = Hands.clone_item("Item_mug")
		item.scale = Vector3.ONE * MUG_SCALE
		for m in item.find_children("Mallow*", "Node3D", true, false):
			m.visible = s.get("cocoa", false)
	elif kind == "shovel":
		item = Hands.clone_item("Item_shovel")
		var bed := item.find_child("ShovelLoad", true, false) as Node3D
		var lump := Hands.clone_item("Item_snowload")
		lump.name = "Lump"
		lump.transform = Hands._rel(bed, item) if bed else Transform3D.IDENTITY
		lump.hide()
		item.add_child(lump)
		# its shaft leans back from the blade: stood up along Y, through the middle of the grip
		var low := Hands._rel(item.find_child("ShovelFerrule", true, false), item).origin
		var bar := Hands._rel(item.find_child("ShovelGripBar", true, false), item).origin
		item.quaternion = Quaternion((bar - low).normalized(), Vector3.UP)
		item.position = -(item.quaternion * bar) * Vector3(1, 0, 1)
	else:
		var g := (BROOM if kind == "broom" else GEAR).instantiate()
		item = g.get_node("Item_broom" if kind == "broom" else MODEL[kind])
		g.remove_child(item)
		g.free()
		item.transform = Transform3D.IDENTITY
	item.name = "Item"
	p.add_child(item)
	p.scale = Vector3.ONE * 0.01
	b.add_child(p)
	s.prop = p
	if kind == "rod":
		_string(s, item)


## 0-1: how far into a sip, a lift of the rod or a look up they are.
static func beat(s: Dictionary) -> float:
	if s.beat_t < 0.0 or not BEAT.has(s.hold):
		return 0.0
	return smoothstep(0.0, 0.8, s.beat_t) * (1.0 - smoothstep(BEAT[s.hold] - 0.8, BEAT[s.hold], s.beat_t))


static func pose(b: Guest, s: Dictionary, dt: float, mode: String) -> void:
	if s.hold == "" or not is_instance_valid(s.prop):
		return
	s.hold_t += dt
	var t: float = s.hold_t
	var p: Node3D = s.prop
	p.scale = Vector3.ONE * clampf(t / IN, 0.01, 1.0)
	if s.beat_t >= 0.0:
		s.beat_t += dt
		if s.beat_t > BEAT[s.hold]:
			s.beat_t = -1.0
			s.beat = randf_range(6.0, 14.0)
	elif mode != "walk" and s.eye_t <= 0.0 and s.say <= 0.0 and BEAT.has(s.hold):
		s.beat -= dt
		if s.beat <= 0.0:
			s.beat_t = 0.0
	var k := beat(s)
	var sunk := b.torso.position.y   # sitting, everything above the hips is this much lower
	match s.hold:
		"bag":
			if mode != "walk":
				_reach(b, s, 0, Vector3(0.335 if not b.skin else b.arms[0].position.x + b.elbows[0].position.x + b.hand_offs[0].x, 0.69 + sunk, 0.03), dt)
			p.position = _hand(b, 0)
		"mug":
			var tilt := Basis(Vector3.RIGHT, -0.7 * k)
			var rest := Vector3(0.16, 1.02 + sunk + (0.006 * sin(t * 9.0) if mode == "walk" else 0.0), 0.29)
			var lips := b.to_local(b.head.to_global(b.mouth_off))
			_reach(b, s, 0, _front(b, rest).lerp(lips + tilt * (MUG_AT - MUG_RIM), k), dt)
			p.basis = tilt.scaled(p.scale)
			p.position = _hand(b, 0) - tilt * MUG_AT
		"shovel", "broom":
			_pole(b, s, p, dt)
		"rod":
			var aside := smoothstep(0.2, 0.7, _turned(b, s))   # turned to talk: upright, out of everyone's way
			_reach(b, s, 1, _front(b, Vector3(-0.17 - 0.1 * aside, 0.98 + sunk + 0.12 * k, 0.28 - 0.03 * k)), dt)
			p.basis = Basis(Vector3.RIGHT, -lerpf(0.16 + 0.62 * k + 0.02 * sin(t * 1.7), 1.4, aside)).scaled(p.scale)
			p.position = _hand(b, 1)
			_line(b, s, p, t, dt)
		"knit":
			var w := (1.0 - k) * Vector3(0.007 * sin(t * 7.0), 0.009 * sin(t * 7.0 + 1.2), 0.008 * cos(t * 7.0))
			p.position = Vector3(0, 0.64 + sunk + LAP, 0.235)
			p.position.z = maxf(p.position.z, maxf(_front(b, p.position + Vector3(0.112, 0, -0.022)).z, _front(b, p.position - Vector3(0.112, 0, 0.022)).z) + 0.022)
			_reach(b, s, 0, p.position + Vector3(0.112, -0.004, -0.022) + Vector3(0, w.x * 0.4, 0), dt)
			_reach(b, s, 1, p.position + Vector3(-0.112, 0.0, -0.022) + w, dt)
			var n: Node3D = p.get_node("Item/NeedleR")
			if not n.has_meta("at"):
				n.set_meta("at", n.position)
			n.position = n.get_meta("at") + w


## A shovel or a broom: the right hand on its end, the left where the shaft passes, the working end on the ground where the
## stroke has it (`s.work`: u, 0-1 through it, and the lane, m to the left). Not working, it stands before them, both hands on it.
const LENGTH := {"shovel": 1.24, "broom": 1.26}   ## m, from the ground to the top hand on the model
static func _pole(b: Guest, s: Dictionary, p: Node3D, dt: float) -> void:
	var shovel: bool = s.hold == "shovel"
	var long: float = LENGTH[s.hold]
	var w: Dictionary = s.get("work", {})
	s.erase("work")
	var grip := Vector3(-0.06, long - 0.14, 0.27)      # leaned on
	var tip := Vector3(0.0, 0.0, 0.42)
	var low := 0.10                                    # m down the shaft to the left hand, or nearer if that is out of reach
	var face := Vector3.BACK
	var load := false
	if w and shovel:
		var u: float = w.u
		var push := smoothstep(0.0, 0.28, u) * (1.0 - smoothstep(0.34, 0.5, u))
		var lift := smoothstep(0.3, 0.5, u) * (1.0 - smoothstep(0.7, 0.95, u))
		var swing := smoothstep(0.45, 0.64, u) * (1.0 - smoothstep(0.74, 1.0, u))
		grip = Vector3(-0.06 - 0.05 * swing, 0.92 - 0.05 * push + 0.05 * lift, 0.24 + 0.1 * push)
		tip = Vector3(lerpf(w.lane, 0.85, swing), 0.03 + 0.42 * lift + 0.12 * swing, 0.8 + 0.12 * push - 0.2 * swing)
		low = 0.36
		face = Vector3.UP + Vector3.RIGHT * 0.9 * swing * float(u > 0.56)
		load = u > 0.3 and u < TownChores.TOSS
	elif w:
		var u: float = fposmod(w.u * 2.0, 1.0)
		var back := smoothstep(0.55, 1.0, u)
		var over := lerpf(smoothstep(0.0, 0.5, u), 0.0, back)
		grip = Vector3(-0.05, 1.02, 0.25)
		tip = Vector3(lerpf(0.34, -0.38, over), 0.02 + 0.1 * sin(PI * back), 0.62 + 0.08 * over)
		low = 0.34
		face = Vector3.LEFT
	var e := 1.0 - exp(-dt * 14.0)
	s.tip = (s.get("tip", tip) as Vector3).lerp(tip, e)
	s.face = (s.get("face", face) as Vector3).lerp(face, e)
	_reach(b, s, 1, _front(b, grip), dt)
	var top := _hand(b, 1)
	var up: Vector3 = (top - s.tip).normalized()
	if w:
		var sh := b.to_local(b.arms[0].global_position)
		low = clampf((top - sh).dot(up), 0.16, low)   # the shaft's nearest point to the shoulder
	_reach(b, s, 0, top - up * low, dt)
	var x := up.cross(s.face).normalized()
	p.basis = Basis(x, up, x.cross(up)).scaled(p.scale)
	p.position = top - up * long
	if shovel:
		(p.get_node("Item/Lump") as Node3D).visible = load


## Ease arm `i` to put the mitten on `to` (body-local). The angles eased are our own, not the joints', which the gait and the
## seat's pose write every frame.
static func _reach(b: Guest, s: Dictionary, i: int, to: Vector3, dt: float) -> void:
	b.reach_arm(i, b.global_transform * to)
	var e := 1.0 - exp(-dt * 10.0)
	s.arm[i] = (s.arm[i] as Quaternion).slerp(b.arms[i].quaternion, e)
	s.elbow[i] = (s.elbow[i] as Quaternion).slerp(b.elbows[i].quaternion, e)
	b.arms[i].quaternion = s.arm[i]
	b.elbows[i].quaternion = s.elbow[i]


## `p` (body-local) brought out in front of a clay body's belly if a mitten there would sink into it.
static func _front(b: Guest, p: Vector3) -> Vector3:
	return b.to_local(b.torso.to_global(b.skin.clear(b.torso.to_local(b.to_global(p))))) if b.skin else p


static func _hand(b: Guest, i: int) -> Vector3:
	return b.to_local(b.elbows[i].to_global(b.hand_offs[i]))


## How far they've turned from where the line goes out.
static func _turned(b: Guest, s: Dictionary) -> float:
	return absf(angle_difference(b.rotation.y, s.out)) if s.has("out") else 0.0


## The line from the rod's tip to its float: both in world space, gone with the rod.
static func _string(s: Dictionary, item: Node3D) -> void:
	var fl: Node3D = item.get_node("Float")
	fl.visible = false
	fl.top_level = true
	if not s.has("water"):
		return
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.0012
	cyl.bottom_radius = 0.0012
	cyl.height = 1.0
	cyl.radial_segments = 4
	cyl.rings = 1
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("#E6E9EA")
	cyl.material = m
	var line := MeshInstance3D.new()
	line.name = "Line"
	line.mesh = cyl
	line.top_level = true
	line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	item.add_child(line)


## The float rides the water under the rod's tip, and comes up with it when they lift the rod to look.
static func _line(b: Guest, s: Dictionary, p: Node3D, t: float, dt: float) -> void:
	if not s.has("water"):
		return
	var tip: Vector3 = (p.get_node("Item/Tip") as Node3D).global_position
	var fl: Node3D = p.get_node("Item/Float")
	var line: Node3D = p.get_node("Item/Line")
	var out := t > IN + 0.5 and _turned(b, s) < 0.2   # once the arm is up, and never across the dock
	if out and not fl.visible:
		s.let_out = tip.y - s.water + 0.04
		s.float = Vector3(tip.x, s.water, tip.z)
	fl.visible = out
	line.visible = out
	if not out:
		return
	var f: Vector3 = s.float
	var e := 1.0 - exp(-dt * 2.5)
	f.x = lerpf(f.x, tip.x, e)
	f.z = lerpf(f.z, tip.z, e)
	f.y = maxf(s.water + 0.005 * sin(t * 2.1), tip.y - s.let_out)
	s.float = f
	fl.global_transform = Transform3D(Basis(Vector3.FORWARD, 0.12 * sin(t * 1.3)).scaled(Vector3.ONE * 1.5), f)
	var top := f + Vector3(0, 0.045, 0)
	var y := tip - top
	var x := y.cross(Vector3.FORWARD).normalized()
	line.global_transform = Transform3D(Basis(x, y, x.cross(y).normalized()), (tip + top) / 2.0)
