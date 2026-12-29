class_name LostCat
extends Node3D
## Night 7 (Christian, 2026-12-29): Biscuit is missing. She slips out past a guest's boots; you take Ada's lantern and follow small paw prints round the cabin, past the pond and through a gap in the back
## fence to an old shed in the woods, where she lies curled round a lost kitten to keep it warm. Both go inside your coat, and you walk them home.
## A child of the inn, so every position is in the cabin's coordinates. The shed stands there every night.
## `n.lost` is how far it is (Lost); the night's clock waits meanwhile. `n` is never saved: a night loaded partway starts again with Biscuit at home, and `g.learned.kitten` says it is all done.
## She is the inn's own Biscuit (cat.gd) with her brain switched off, moved about and animated from here.

enum Lost { NO, OUT, HOME, DONE }

const NIGHT := 7
const SHED := Vector3(1.5, 0.50, -23.2)     ## in the dip behind the pond (build_inn_yard.py ground_h: .40 to .56 under it)
const SHED_YAW := 0.12
const NEST := Vector3(-0.62, 0.235, -0.50)  ## in the shed: HayNest (build_clay_props.py `old_shed`)
const HINGE_AJAR := 0.22
const HINGE_OPEN := 1.9
const FENCE_GAP := Vector2(4.1, -13.0)      ## yard_fence.gd leaves this stretch's rails off
const TRAIL := [Vector3(2.1, 0, 5.9), Vector3(4.6, 0, 6.1), Vector3(5.5, 0, 3.0), Vector3(5.2, 0, -1.5), Vector3(4.5, 0, -4.4), Vector3(4.7, 0, -8.0), Vector3(4.9, 0, -10.6),
	Vector3(4.1, 0, -13.0), Vector3(3.5, 0, -16.0), Vector3(2.0, 0, -18.6), Vector3(1.5, 0, -21.4)]
const COAT_AT := Vector3(0.0, -0.40, -0.27)   ## the coat's opening, from your eyes
const IN_COAT := Vector3(-0.045, -0.46, 0.035)    ## Biscuit in it, on her haunches
const KIT_IN_COAT := Vector3(0.125, -0.145, -0.015)
const HOLD_ARM := {"at": Vector3(0.05, -0.20, -0.265), "fingers": Vector3(1, 0.12, 0.1), "back": Vector3(0, 0.1, -1), "elbow": Vector3(-1, -0.5, 0)}   ## your left arm across the front, in the coat's space
const KITTEN := 0.48   ## as Kittens has them
const LIFT := 1.1      ## s from the hay into the coat, and out of it again

static var inst: LostCat

var inn: Node3D
var mgr: Guests
var flow: NightFlow
var door := false              ## the shed's is open
var _night := {}
var _wait := 0.0
var _lamp: Node3D
var _shed: Node3D
var _hinge: Node3D
var _shut: CollisionShape3D
var _kit: Node3D
var _kit_rig: CatRig
var _kit_pose := {}
var _coat: Node3D
var _arm: Array = []           ## [the arm, its FpArm]
var _k := 0.0                  ## 0 in the hay (or by the fire), 1 in the coat
var _down := false             ## on the way out of it
var _prints: Array = []        ## [x, z, yaw, side] still to be pressed
var _print_t := 0.0
var _mew_t := 3.0
var _ran_t := 0.0
var _t := 0.0


func _init(the_inn: Node3D = null) -> void:
	inn = the_inn
	name = "LostCat"


func _enter_tree() -> void:
	inst = self


func _exit_tree() -> void:
	if inst == self:
		inst = null


static func stage() -> int:
	return int(GameState.n.get("lost", Lost.NO))


static func out() -> bool:
	return stage() in [Lost.OUT, Lost.HOME]


## Both of them in your coat: no running.
static func tucked() -> bool:
	return stage() == Lost.HOME


static func is_lost_night() -> bool:
	return int(GameState.g.get("night", 1)) == NIGHT and (stage() == Lost.DONE or not GameState.g.learned.get("kitten", false)) and GameState.n.get("event", "") != "outage"


## Nothing grows on the way there, nor round the shed (forest.gd).
static func clear(x: float, z: float) -> bool:
	var p := Vector2(x, z)
	if p.distance_to(Vector2(SHED.x, SHED.z)) < 3.4:
		return false
	for i in range(5, TRAIL.size() - 1):
		if Geometry2D.get_closest_point_to_segment(p, Vector2(TRAIL[i].x, TRAIL[i].z), Vector2(TRAIL[i + 1].x, TRAIL[i + 1].z)).distance_to(p) < 1.3:
			return false
	return true


# ---------------------------------------------------------------- the shed

func _ready() -> void:
	var src := (load("res://assets/models/clay_shed.glb") as PackedScene).instantiate()
	_shed = src.get_node("Shed_hut")
	src.remove_child(_shed)
	src.free()
	_shed.position = SHED
	_shed.rotation.y = SHED_YAW
	add_child(_shed)
	for m: MeshInstance3D in _shed.find_children("*", "MeshInstance3D", true, false):
		m.visibility_range_end = 80.0
	_hinge = _shed.get_node("DoorHinge")
	_hinge.rotation.y = HINGE_AJAR
	_box("ShedFloor", Vector3(0, -0.17, 0), Vector3(2.6, 0.46, 2.3))
	_box("ShedCeiling", Vector3(0, 2.25, 0), Vector3(3.0, 0.1, 2.8))   # the name: no prints under it (npc_prints.gd under_ceiling)
	for w in [[Vector3(0, 1.1, -1.18), Vector3(2.7, 2.2, 0.07)], [Vector3(-1.33, 1.1, 0), Vector3(0.07, 2.2, 2.4)], [Vector3(1.33, 1.1, 0), Vector3(0.07, 2.2, 2.4)],
			[Vector3(-0.995, 1.1, 1.18), Vector3(0.71, 2.2, 0.09)], [Vector3(0.855, 1.1, 1.18), Vector3(0.99, 2.2, 0.09)],
			[Vector3(0.95, 0.4, -0.83), Vector3(0.5, 0.8, 0.46)], [Vector3(1.08, 0.45, -0.1), Vector3(0.36, 0.9, 0.86)], [Vector3(-0.64, 0.3, -0.60), Vector3(1.15, 0.62, 1.0)]]:   # walls, crates, wheel, hay
		_box("ShedWall", w[0], w[1])
	_shut = _box("ShedDoor", Vector3(-0.14, 1.0, 1.2), Vector3(0.96, 1.9, 0.05))
	var u := Usable.new()
	u.position = Vector3(-0.14, 1.0, 1.22)
	u.radius = 2.0
	u.pick_radius = 0.6
	u.label = func(): return "" if door or GameState.ui_open else "E: open the old door"
	u.used.connect(func(_p): open_door())
	_shed.add_child(u)
	var c := Usable.new()
	c.position = NEST + Vector3(0, 0.15, 0)
	c.radius = 2.2
	c.pick_radius = 0.5
	c.priority = 2
	c.label = func(): return "E: tuck them both inside your coat" if stage() == Lost.OUT and door and not GameState.ui_open else ""
	c.used.connect(func(_p): tuck())
	_shed.add_child(c)
	var h := Usable.new()
	h.position = Vector3(0, 0.2, 0)
	h.radius = 2.0
	h.pick_radius = 0.7
	h.priority = 3
	h.label = func():
		h.position = _bed().p + Vector3(0, 0.15, 0)
		return "E: set them down in the warm" if stage() == Lost.HOME and _k >= 1.0 and not _down and not GameState.ui_open else ""
	h.used.connect(func(_p): set_down())
	add_child(h)


func _box(nm: String, at: Vector3, size: Vector3) -> CollisionShape3D:
	var hold := Node3D.new()
	hold.name = nm
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	shape.shape = b
	body.position = at
	body.add_child(shape)
	hold.add_child(body)
	_shed.add_child(hold)
	return shape


func open_door(quick := false) -> void:
	if door:
		return
	door = true
	_shut.set_deferred("disabled", true)
	if quick:
		_hinge.rotation.y = HINGE_OPEN
		return
	Sfx.play("creak", _hinge.global_position, 1.0, 0.8)
	create_tween().tween_property(_hinge, "rotation:y", HINGE_OPEN, 1.5).set_trans(Tween.TRANS_SINE)
	if stage() == Lost.OUT:
		get_tree().create_timer(1.6).timeout.connect(func():
			if stage() == Lost.OUT:
				cat().meow("mrrp")
				mgr.toast("There she is. And there, under her chin, is somebody very small."))


# ---------------------------------------------------------------- every frame

func cat() -> Cat:
	return inn.get_node_or_null("Cat") as Cat


func _process(dt: float) -> void:
	if GameState.n.is_empty() or not GameState.n.get("planned", false) or cat() == null:
		return
	if mgr == null or not is_instance_valid(mgr):
		mgr = get_tree().get_first_node_in_group("guests_mgr") as Guests
		flow = get_tree().get_first_node_in_group("night_flow") as NightFlow
		if mgr == null or flow == null:
			return
	_t += dt
	if not is_same(_night, GameState.n):
		_new_night()
	if not is_lost_night() or GameState.n.get("over", false):
		return
	match stage():
		Lost.NO: _before(dt)
		Lost.OUT: _search(dt)
		Lost.HOME: _carry(dt)


## Everything as `n.lost` has it: a new night, or the inn built again in the middle of this one.
func _new_night() -> void:
	_night = GameState.n
	_wait = 0.0
	_prints.clear()
	_print_t = 0.0
	_down = false
	for x in [_lamp, _kit, _coat]:
		if is_instance_valid(x):
			x.queue_free()
	_lamp = null
	_kit = null
	_coat = null
	_arm = []
	if cat().has_meta("lost"):   # a night cut short with her away
		_give_back()
		cat().place_cat()
	door = false
	_shut.disabled = false
	_hinge.rotation.y = HINGE_AJAR
	if not is_lost_night():
		return
	_lamp = StoryNights.lamp(self, func(): return stage() == Lost.OUT, take_lamp)
	if out():
		_lamp.visible = not GameState.n.get("lantern", false)
		_curl_up()
		if stage() == Lost.HOME:
			open_door(true)
			_dress()
			_k = 1.0


## She is at home until somebody has come in and you are looking the other way.
func _before(dt: float) -> void:
	var seated: Array = mgr.guests.filter(func(g): return g.state in ["sitting", "fed"])
	var c := cat()
	if CarCat.riding() or seated.is_empty():
		return
	_wait += dt
	if _wait < 6.0 or c.aloft() or c.spot == "lap" or GameState.ui_open or mgr.convo.on or _seen(c):
		return
	GameState.n["lost"] = Lost.OUT
	GameState.n["clockHeld"] = true
	_curl_up()
	var nm := c.cat_name()
	Sfx.play("meow", inn.to_global(Vector3(2.0, 0.3, 5.0)), 0.6)
	get_tree().create_timer(2.5).timeout.connect(func():
		if stage() == Lost.OUT and is_instance_valid(seated[0]):
			seated[0].say("Did you mean to let the cat out? Something small shot past my boots when I came in. Round the back, in a hurry."))
	get_tree().create_timer(7.0).timeout.connect(func():
		if stage() == Lost.OUT:
			mgr.toast("%s is not in the house. There are small paw prints in the snow by the porch steps. Take Ada's lantern, by the door." % nm))


func _seen(c: Cat) -> bool:
	var p: Node3D = mgr.player()
	return mgr.player_inside() and p.cam.current and p.cam.is_position_in_frustum(c.global_position + Vector3(0, 0.2, 0))


func take_lamp() -> void:
	StoryNights.inst.light_lamp(_lamp, func(): return stage() == Lost.OUT, "Ada's lantern. Follow the paw prints from the porch steps.")


## Her brain off, out in the shed with the kitten in the curl of her.
func _curl_up() -> void:
	var c := cat()
	CarCat._hide_inn_cat(c)
	c.set_meta("lost", true)
	c._shadow.visible = false
	c.path = []
	c.hop = {}
	c.act = ""
	c.dyn = {}
	c.following = false
	c.speed = 0.0
	c.pet_t = 0.0
	c.pose = "sleep"
	c.spot = "catbed"   # cat_rig.gd: her tail round in front of her
	c.visible = true
	c.top_level = true
	c.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	c.global_transform = _nest()
	_kit_rig = CatRig.new("res://assets/models/kitten_tripo.glb")
	_kit = Node3D.new()
	_kit.add_child(_kit_rig.root)
	add_child(_kit)
	_kit.top_level = true
	_kit.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_kit.global_transform = _kit_nest()
	_k = 0.0
	GameState.n["cat_pos"] = c.global_position


func _nest() -> Transform3D:
	return _shed.global_transform * Transform3D(Basis(Vector3.UP, 0.35), NEST)


func _kit_nest() -> Transform3D:
	return _shed.global_transform * Transform3D(Basis(Vector3.UP, 0.9) * Basis.from_scale(Vector3.ONE * KITTEN), NEST + Vector3(0.06, 0.0, 0.17))


func _animate(dt: float, awake: bool) -> void:
	var c := cat()
	c._clock += dt
	c.mouth_t -= dt
	c.look_to = "player" if awake and fmod(_t, 9.0) < 6.0 else null
	c.rig.animate(c, dt, c._clock, false, -1.0, 0.0, true)
	_kit_rig.animate_kitten(_kit_pose, 0.0, _t, 0, false, not awake or stage() == Lost.OUT, false, 1.0, dt, 0.0)


# ---------------------------------------------------------------- out in the snow

func _search(dt: float) -> void:
	var at: Vector3 = mgr.player().global_position
	var far := at.distance_to(_shed.global_position)
	_lay_trail(dt)
	if far > 45.0:
		return
	var c := cat()
	c.pose = "loaf" if door else "sleep"   # she looks up
	c.global_transform = _nest()
	_animate(dt, door)
	_mew_t -= dt
	if _mew_t < 0.0 and far < 26.0:   # from the pond on you can hear them
		_mew_t = 6.0 + randf() * 4.0
		if randf() < 0.5:
			c.meow("meow")
		else:
			Sfx.play("kitten_mew", c.global_position, 1.4, 1.0, "SFX", 8.0)


## Small prints, one paw before the other, all the way there. A few a frame; pressed again now and then, for it keeps snowing.
func _lay_trail(dt: float) -> void:
	_print_t -= dt
	if _print_t < 0.0:
		_print_t = 60.0
		_prints = steps()
	if _prints.is_empty():
		return
	var all := inn.get_parent().find_children("*", "NpcPrints", true, false)
	for i in mini(5, _prints.size()):
		var s: Array = _prints.pop_front()
		if not all.is_empty():
			all[0].print_at("cat", s[0], s[1], s[2], s[3])


## Every print of the trail: [world x, z, yaw, side].
func steps() -> Array:
	var way := Curve3D.new()
	for i in TRAIL.size():
		var lean: Vector3 = (TRAIL[mini(i + 1, TRAIL.size() - 1)] - TRAIL[maxi(i - 1, 0)]) * 0.17
		way.add_point(TRAIL[i], -lean, lean)
	var list := []
	var side := 1.0
	var d := 0.0
	while d < way.get_baked_length() - 0.2:
		var a := to_global(way.sample_baked(d))
		var b := to_global(way.sample_baked(d + 0.15))
		var dir := (b - a).normalized()
		var p := a + Vector3(dir.z, 0, -dir.x) * 0.055 * side
		list.append([p.x, p.z, atan2(-dir.x, -dir.z), side])
		side = -side
		d += 0.21
	return list


# ---------------------------------------------------------------- inside your coat

func tuck() -> void:
	if stage() != Lost.OUT or not door:
		return
	GameState.n["lost"] = Lost.HOME
	_k = 0.0
	_dress()
	Sfx.play("slot_cloth")
	cat().meow("mrrp")
	mgr.toast("One, and then the other, and the coat done up round them. The little one is all paws and cold nose. Walk them home. No running.")


func _dress() -> void:
	var src := (load("res://assets/models/clay_cat.glb") as PackedScene).instantiate()
	_coat = src.get_node("Coat_tuck")
	src.remove_child(_coat)
	src.free()
	add_child(_coat)
	_coat.top_level = true
	_coat.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # it keeps up with the drawn camera
	for m: MeshInstance3D in _coat.find_children("*", "MeshInstance3D", true, false):
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if m.name.begins_with("CoatWool"):
			var mat := m.get_active_material(0).duplicate() as BaseMaterial3D
			mat.albedo_color = Wardrobe.colour(Wardrobe.who(), "coat", GameState.g.get("wear", {}))
			m.set_surface_override_material(0, mat)
	var a: Node3D = mgr.player().hands._make_arm({"pose": "cradle", "at": Vector3.ZERO, "dir": Vector3.BACK, "scale": Cat.CRADLE_SCALE}, true)
	_coat.add_child(a)
	_arm = [a, FpArm.make(a)]


func _carry(dt: float) -> void:
	var pl: Node3D = mgr.player()
	_k = move_toward(_k, 0.0 if _down else 1.0, dt / LIFT)
	var eye: Transform3D = pl.cam.get_global_transform_interpolated()
	var yaw := Basis(Vector3.UP, eye.basis.get_euler().y)
	var e := smoothstep(0.0, 1.0, _k)
	var there := Transform3D(yaw, eye.origin + yaw * COAT_AT + Vector3(0, sin(_t * 1.6) * 0.004, 0))
	_coat.global_transform = there.translated(Vector3(0, -0.5 * (1.0 - e), 0))
	var c := cat()
	var home := _bed()
	var from := inn.global_transform * Transform3D(Basis(Vector3.UP, home.face), home.p) if _down else _nest()
	var kit_from := from * Transform3D(Basis(Vector3.UP, 0.5) * Basis.from_scale(Vector3.ONE * KITTEN), Vector3(0.06, 0, 0.2))
	c.global_transform = from.interpolate_with(there * Transform3D(Basis(Vector3.UP, PI - 0.55), IN_COAT), e)
	_kit.global_transform = kit_from.interpolate_with(there * Transform3D(Basis(Vector3.UP, PI + 1.0) * Basis.from_scale(Vector3.ONE * KITTEN), KIT_IN_COAT), smoothstep(0.1, 1.0, _k))
	c.pose = "sit" if _k > 0.3 else "loaf"
	c.spot = "floor"
	_animate(dt, true)
	var shown: bool = pl.cam.current and pl.hands._layer.visible   # not from the driver's seat
	_coat.visible = shown
	c.visible = shown
	_kit.visible = shown
	_arm[0].visible = pl.hands.held_key in ["", "lantern"]   # a tool for two hands has the other one
	_hold_arm(eye, yaw)
	GameState.n["cat_pos"] = c.global_position
	_mew_t -= dt
	if _mew_t < 0.0:
		_mew_t = 7.0 + randf() * 6.0
		Sfx.play(["kitten_mew", "kitten_purr", "purr"].pick_random(), _kit.global_position, 0.7, 1.0, "SFX", 3.0)
	_ran_t -= dt
	if _ran_t < 0.0 and Keys.held(KEY_SHIFT) and Input.get_vector("left", "right", "forward", "back") != Vector2.ZERO:
		_ran_t = 14.0
		c.meow("mrrp")
		mgr.toast("Claws, through your shirt. No running, with these two in your coat.")
	if _down and _k <= 0.0:
		_home()


## As Cat._ride does it, but the one arm.
func _hold_arm(eye: Transform3D, yaw: Basis) -> void:
	var z: Vector3 = -(HOLD_ARM.fingers as Vector3).normalized()
	var x: Vector3 = (HOLD_ARM.back as Vector3).cross(z).normalized()
	var arm: Node3D = _arm[0]
	arm.transform = Transform3D(Basis(-x, z.cross(x), z) * Cat.CRADLE_SCALE, HOLD_ARM.at)
	var sh := eye.origin + yaw * (Cat.SHOULDER * Vector3(-1, 1, 1))
	_arm[1].reach(FpArm.elbow_at(arm.global_transform * Vector3(0, 0, FpArm.WRIST), sh, yaw * (HOLD_ARM.elbow as Vector3), Cat.CRADLE_SCALE), sh)


# ---------------------------------------------------------------- home

## Where they go: her basket, or the rug by the fire.
func _bed() -> Dictionary:
	return cat().spots()["catbed" if GameState.has_up("catbed") else "rug"]


func set_down() -> void:
	if stage() != Lost.HOME or _down or _k < 1.0:
		return
	_down = true
	Sfx.play("slot_cloth")


func _home() -> void:
	var c := cat()
	var g := GameState.g
	var bed := _bed()
	GameState.n["lost"] = Lost.DONE
	GameState.n["clockHeld"] = false
	GameState.n["lantern"] = false
	if is_instance_valid(_lamp):
		_lamp.visible = true
	_coat.queue_free()
	_coat = null
	_arm = []
	var kit_at := inn.to_local(_kit.global_position)
	_kit.queue_free()
	_kit = null
	_give_back()
	c.position = bed.p
	c.face = bed.face
	c.rotation.y = bed.face
	c.spot = "catbed" if GameState.has_up("catbed") else "rug"
	c.pose = "loaf"
	c.timer = 40.0
	c.mood = "happy"
	c.mood_t = 20.0
	g.kittens = maxi(1, int(g.get("kittens", 0)))
	g.learned["kitten"] = true
	g.trust = maxf(float(g.get("trust", 0.2)), Cat.BOND[1])   # friends, after that
	c.sync_kittens()
	var o: Node3D = c.kittens.list[-1].o
	o.position = Vector3(kit_at.x, 0, kit_at.z)
	c.kittens.list[-1].wait = 6.0
	for i in 8:
		c.hearts(bed.p + Vector3((randf() - 0.5) * 0.5, 0.4, (randf() - 0.5) * 0.5))
	Sfx.play("purr", c.global_position, 1.2)
	mgr.toast("%s washes the little one from ears to tail, and looks up at you. It seems there are two cats now. Pet the kitten to name it." % c.cat_name())
	for x: Guest in mgr.guests:
		if x.state in ["sitting", "fed"]:
			x.say(["You went out in that for a cat? No. You went out in that for two.", "Oh, look at it. It fits in a mug."].pick_random())
			break
	GameState.save_game()


func _give_back() -> void:
	var c := cat()
	c.remove_meta("lost")
	c.top_level = false
	c.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT
	if not CarCat.riding():
		c.process_mode = Node.PROCESS_MODE_INHERIT
		c.usable.process_mode = Node.PROCESS_MODE_INHERIT
		c.visible = true
		c._shadow.visible = true
	c.scale = Vector3.ONE
	c.rotation = Vector3(0, c.face, 0)
	c.reset_physics_interpolation()


# ---------------------------------------------------------------- the list (tutorial.gd). Biscuit cannot say anything on it: she is not here

func rows(T) -> Array:
	if not is_lost_night() or stage() == Lost.NO:
		return []
	var n := GameState.n
	var row := TutorialSteps._row
	var past := func(k: int) -> Callable: return func(): return stage() > k
	return [
		row.call("lamp", "it_lantern", "Take Ada's lantern", "", "On the floor by the door", func(): return StoryNights.LAMP_AT + Vector3(0, 0.5, 0), func(): return n.get("lantern", false) or stage() > Lost.OUT),
		row.call("prints", "paw", "Follow the paw prints", "", "From the porch steps", func(): return _next_print(T), func(): return door or stage() > Lost.OUT),
		row.call("coat", "paw", "Warm them in your coat", "", "In the hay", func(): return to_local(_nest().origin) + Vector3(0, 0.6, 0), past.call(Lost.OUT)),
		row.call("home", "house", "Carry them home", "", "To the fire. Don't run", func(): return _bed().p + Vector3(0, 0.7, 0) if mgr.player_inside() else TutorialSteps.DOOR_AT, past.call(Lost.HOME))]


## The marker: where the prints begin, and after that nothing, for reading them is the point, unless you have been at it a long time.
func _next_print(T) -> Variant:
	var at: Vector3 = mgr.player_local()
	if not T.outside():
		return TutorialSteps.DOOR_AT
	if at.z > 5.0 and at.x < 4.0:
		return TRAIL[0] + Vector3(0, 0.6, 0)
	if T._t - T._since < T.HELP_T:
		return null
	var best := 0
	for i in TRAIL.size():
		if Vector2(TRAIL[i].x - at.x, TRAIL[i].z - at.z).length() < Vector2(TRAIL[best].x - at.x, TRAIL[best].z - at.z).length():
			best = i
	return TRAIL[mini(best + 1, TRAIL.size() - 1)] + Vector3(0, 1.0, 0)
