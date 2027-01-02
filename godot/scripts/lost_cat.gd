class_name LostCat
extends LostTrail
## Night 7 (Christian, 2026-12-29): Biscuit is missing. Once everybody has eaten she hears something outside and is gone (CatAway: the scene, 2027-01-02); you take Ada's lantern and follow small paw prints round the cabin, past the pond and through a gap in the back
## fence to an old shed in the woods, where she lies curled round a lost kitten to keep it warm. You pick both up, one in each hand, and walk them home.
## A child of the inn, so every position is in the cabin's coordinates. The shed stands there every night.
## `n.lost` is how far it is (Lost); the night's clock waits meanwhile. `n` is never saved: a night loaded partway starts again with Biscuit at home, and `g.learned.kitten` says it is all done.
## She is the inn's own Biscuit (cat.gd) with her brain switched off, moved about and animated from here.

const SHED_YAW := 0.12
const NEST := Vector3(-0.62, 0.235, -0.50)  ## in the shed: HayNest (build_clay_props.py `old_shed`)
const HINGE_AJAR := 0.22
const HINGE_OPEN := 1.9
## One in each hand (CatHold): where they are from your eyes, as your body faces, and which way their noses point; then the mitten under each, in its own space.
const CAT_HELD := Vector3(-0.11, -0.61, -0.24)
const CAT_TURN := PI - 0.35   ## her nose to your left, her side against you
const KIT_HELD := Vector3(0.22, -0.43, -0.45)
const KIT_TURN := -2.3        ## looking back at the two of you
const CAT_HAND := {"at": Vector3(0.05, -0.002, -0.035), "fingers": Vector3(-0.5, 0.12, 0.8), "back": Vector3(0, -1, -0.2)}   ## as Cat.CRADLE's left
const KIT_HAND := {"at": Vector3(0.0, -0.01, 0.0), "fingers": Vector3(0.9, 0.15, 0.2), "back": Vector3(0, -1, 0)}
const KITTEN := 0.48   ## as Kittens has them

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
var _hands: Array = []         ## CatHold: the left under her, the right under the kitten
var _hold: Node3D              ## their little light goes with your eyes
var _knelt := false            ## you knelt down for it by yourself: up again
var _away: CatAway
var _glow: OmniLight3D
var _k := 0.0                  ## 0 in the hay (or by the fire), 1 in your hands
var _at := 0.0                 ## s on the way there: the hands come, then lift
var _coming := 0.5             ## s the hands take to come
var _down := false             ## on the way out of them
var _going: Array = []         ## and where to: her place and the kitten's (world)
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
	u.label = func(): return "" if door or GameState.ui_open else "E: open"
	u.used.connect(func(_p): open_door())
	_shed.add_child(u)
	var c := Usable.new()
	c.position = NEST + Vector3(0, 0.15, 0)
	c.radius = 2.2
	c.pick_radius = 0.5
	c.priority = 2
	c.label = func(): return "E: pick up" if stage() == Lost.OUT and door and not GameState.ui_open else ""
	c.used.connect(func(_p): tuck())
	_shed.add_child(c)
	var h := Usable.new()
	h.position = Vector3(0, 0.2, 0)
	h.radius = 2.0
	h.pick_radius = 0.7
	h.priority = 3
	h.label = func():
		h.position = _bed().p + Vector3(0, 0.15, 0)
		return "E: put down" if stage() == Lost.HOME and _k >= 1.0 and not _down and not GameState.ui_open else ""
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
				mgr.toast("There she is, with somebody very small."))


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
	if mgr.seating:
		return
	_t += dt
	if not is_same(_night, GameState.n):
		_new_night()
	if is_instance_valid(_away):
		return
	if GameState.n.get("over", false):
		return
	if LostTrail.case_due() and GameState.n.get("open", false) and not out():
		_show_case(dt)
	if not is_lost_night():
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
	for x in [_lamp, _kit, _hold, _away]:
		if is_instance_valid(x):
			x.queue_free()
	_lamp = null
	_kit = null
	_hold = null
	_away = null
	_drop_hands()
	if cat().has_meta("lost"):   # a night cut short with her away
		_give_back()
		cat().place_cat()
		cat().reset_physics_interpolation()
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
			_at = 99.0
			_k = 1.0


## She is at home until everybody has eaten.
func _before(dt: float) -> void:
	if not _settled(dt):
		return
	GameState.n["lost"] = Lost.OUT
	GameState.n["clockHeld"] = true
	_away = CatAway.new(self)
	_away.over.connect(_gone)
	add_child(_away)


## Everybody has eaten, you are in the room with nothing in hand to do, and that for 3 s: time for a scene with her.
func _settled(dt: float) -> bool:
	var c := cat()
	var fed: bool = not mgr.guests.is_empty() and mgr.guests.all(func(g): return g.state in ["fed", "asleep"] and not g.pending().has("cat"))   # nor while somebody still waits to hold her
	if CarCat.riding() or not fed or c.carried or c.aloft or c.spot == "lap" or GameState.ui_open or mgr.convo.on or not mgr.player_inside() or HandMove.running > 0 \
			or mgr.player().seated or not flow.cine.is_empty():
		return false
	_wait += dt
	return _wait >= 3.0


## Night 10: she finds the bookcase (CatCase). A night on which not everybody ate has it the next.
func _show_case(dt: float) -> void:
	if not _settled(dt):
		return
	_away = CatCase.new(self)
	_away.over.connect(func():
		_away = null
		GameState.g["caseShown"] = true
		_give_back()
		cat().reset_physics_interpolation()
		GameState.save_game()
		mgr.toast("%s found something. One of the books in the case is loose." % cat().cat_name()))
	add_child(_away)


func _gone() -> void:
	_away = null
	_curl_up()
	var awake: Array = mgr.guests.filter(func(g): return g.state == "fed")
	get_tree().create_timer(1.2).timeout.connect(func():
		if stage() == Lost.OUT and not awake.is_empty() and is_instance_valid(awake[0]):
			awake[0].say("Your cat just let herself out. Round the back, in a hurry."))
	get_tree().create_timer(4.5).timeout.connect(func():
		if stage() == Lost.OUT:
			mgr.toast("%s is gone. Paw prints outside. Take Ada's lantern." % cat().cat_name()))


func take_lamp() -> void:
	StoryNights.inst.light_lamp(_lamp, func(): return stage() == Lost.OUT, "Ada's lantern. Follow the paw prints.")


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
	return _shed.global_transform * Transform3D(Basis(Vector3.UP, -0.75) * Basis.from_scale(Vector3.ONE * KITTEN), NEST + Vector3(0.10, 0.05, 0.25))


func _animate(dt: float, awake: bool) -> void:
	var c := cat()
	c._clock += dt
	c.mouth_t -= dt
	c.look_to = "player" if awake and fmod(_t, 9.0) < 6.0 else null
	c.rig.animate(c, dt, c._clock, false, -1.0, 0.0, true)
	_kit_rig.animate_kitten(_kit_pose, 0.0, _t, 0, false, not awake, false, 1.0, dt, 0.0)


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
		press(_prints.pop_front(), all)


func press(s: Array, all := inn.get_parent().find_children("*", "NpcPrints", true, false)) -> void:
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


# ---------------------------------------------------------------- one in each hand

func tuck() -> void:
	if stage() != Lost.OUT or not door:
		return
	GameState.n["lost"] = Lost.HOME
	GameState.n["handsFree"] = true   # the lantern goes on your belt, and lights the way from there
	_at = 0.0
	_k = 0.0
	_down = false
	_dress()
	_knelt = CatHold.kneel(mgr.player())
	Sfx.play("slot_cloth")
	cat().meow("mrrp")
	mgr.toast("One in each hand. Walk home. Don't run.")


func _stand_up() -> void:
	if _knelt:
		_knelt = false
		mgr.player().crouching = false


func _dress() -> void:
	_drop_hands()
	_hold = Node3D.new()
	add_child(_hold)
	_hold.top_level = true
	_hold.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # it keeps up with the drawn camera
	for i in 2:
		_hands.append(CatHold.new(mgr.player().hands, _hold, i == 0))
	# a light this close burnt them out white: they skip Hands.LAMP_LAYER, and have a little one of their own
	for m: MeshInstance3D in _worn():
		m.set_meta("drawn", [m.layers, m.cast_shadow])
		_layer(m, Hands.LAMP_LAYER)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_glow = OmniLight3D.new()
	_glow.light_color = Color("FFB15A")
	_glow.omni_range = 1.6
	_glow.light_cull_mask = Hands.LAMP_LAYER
	_glow.position = Vector3(0.06, 0.05, -0.12)
	_hold.add_child(_glow)


func _drop_hands() -> void:
	for h in _hands:
		h.free_arm()
	_hands.clear()


func _worn() -> Array:
	return [cat().rig.root, _kit, _hold].filter(func(x): return x != null).reduce(func(l, x): return l + x.find_children("*", "MeshInstance3D", true, false), [])


func _carry(dt: float) -> void:
	var pl: Node3D = mgr.player()
	var eye := CatHold.eyes(pl)
	var facing := eye.basis.get_euler().y
	var froms: Array = _going if _down else [_nest(), _kit_nest()]
	var helds := [Transform3D(Basis(Vector3.UP, facing + CAT_TURN), eye.origin + eye.basis * CAT_HELD),
		Transform3D(Basis(Vector3.UP, facing + KIT_TURN) * Basis.from_scale(Vector3.ONE * KITTEN), eye.origin + eye.basis * KIT_HELD)]
	if _at == 0.0 and not _down or _down and _coming < 0.0:
		_coming = CatHold.coming(maxf(absf(angle_difference(froms[0].basis.get_euler().y, facing + CAT_TURN)), absf(angle_difference(froms[1].basis.get_euler().y, facing + KIT_TURN))))
		if _down:
			_at = _coming + CatHold.LIFT
	_at = clampf(_at + (-dt if _down else dt), 0.0, _coming + CatHold.LIFT)
	var r := clampf(_at / _coming, 0.0, 1.0)           # the hands are there, and the two have turned to you
	_k = 1.0 if _at >= _coming + CatHold.LIFT else clampf((_at - _coming) / CatHold.LIFT, 0.0, 1.0)
	if not _down and _k > 0.25:
		_stand_up()
	_hold.global_transform = eye
	var breath := Vector3(0, sin(_t * 1.6) * 0.003, 0) * _k
	var c := cat()
	var shown: bool = pl.cam.current and pl.hands._layer.visible   # not from the driver's seat
	for i in 2:
		var who: Node3D = [c, _kit][i]
		var x := CatHold.between(eye, froms[i], helds[i], _k).translated(breath)
		var was: float = froms[i].basis.get_euler().y
		who.global_transform = Transform3D(Basis(Vector3.UP, lerp_angle(was, helds[i].basis.get_euler().y, smoothstep(0.0, 1.0, r))) * Basis.from_scale(x.basis.get_scale()), x.origin)
		who.visible = shown
		_hands[i].place(Transform3D(x.basis.orthonormalized() * Basis.from_scale(x.basis.get_scale() / (KITTEN if i == 1 else 1.0)), x.origin), [CAT_HAND, KIT_HAND][i], r, eye, Cat.SHOULDER)
		_hands[i].arm.visible = shown
	c.pose = "held" if _k > 0.05 else "loaf"
	c.aloft = _k > 0.0
	c.spot = "floor"
	_animate(dt, true)
	_glow.light_energy = (0.55 if GameState.n.get("lantern", false) and not mgr.player_inside() else 0.10) * NightSky.I2E
	GameState.n["cat_pos"] = c.global_position
	_mew_t -= dt
	if _mew_t < 0.0:
		_mew_t = 7.0 + randf() * 6.0
		Sfx.play(["kitten_mew", "kitten_purr", "purr"].pick_random(), _kit.global_position, 0.7, 1.0, "SFX", 3.0)
	_ran_t -= dt
	if _ran_t < 0.0 and Keys.held(KEY_SHIFT) and Input.get_vector("left", "right", "forward", "back") != Vector2.ZERO:
		_ran_t = 14.0
		c.meow("mrrp")
		mgr.toast("Claws! No running with them in your hands.")
	if _down and _at <= 0.0:
		_home()


# ---------------------------------------------------------------- home

## Where they go: her basket, or the rug by the fire.
func _bed() -> Dictionary:
	return cat().spots()["catbed" if GameState.has_up("catbed") else "rug"]


func set_down() -> void:
	if stage() != Lost.HOME or _down or _k < 1.0:
		return
	_down = true
	_coming = -1.0
	var bed := _bed()
	var at := Vector3(bed.p.x, 0, bed.p.z)
	var to := (bed.approach as Vector3) - at if bed.has("approach") else (mgr.player_local() - at) * Vector3(1, 0, 1)   # the kitten beside it, on your side
	at += to.normalized() * (0.55 if bed.has("approach") else 0.42)
	_going = [inn.global_transform * Transform3D(Basis(Vector3.UP, bed.face), bed.p),
		inn.global_transform * Transform3D(Basis(Vector3.UP, atan2(at.z - bed.p.z, bed.p.x - at.x)) * Basis.from_scale(Vector3.ONE * KITTEN), at)]
	_knelt = CatHold.kneel(mgr.player())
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
	_stand_up()
	_undress()
	_drop_hands()
	_hold.queue_free()
	_hold = null
	var kit := inn.global_transform.affine_inverse() * _kit.global_transform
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
	c.reset_physics_interpolation()
	c.sync_kittens()
	var K: Dictionary = c.kittens.list[-1]   # it is the same one, sitting where you set it down
	K.o.position = Vector3(kit.origin.x, 0, kit.origin.z)
	K.face = kit.basis.get_euler().y
	K.o.rotation.y = K.face
	K.rig.root.queue_free()
	_kit_rig.root.reparent(K.o, false)
	K.rig = _kit_rig
	K.p = _kit_pose.duplicate()
	K.mode = "sit"
	K.wait = 6.0
	_kit.queue_free()
	_kit = null
	_kit_rig = null
	for i in 8:
		c.hearts(bed.p + Vector3((randf() - 0.5) * 0.5, 0.4, (randf() - 0.5) * 0.5))
	Sfx.play("purr", c.global_position, 1.2)
	mgr.toast("%s washes the kitten. Two cats! Pet it to name it." % c.cat_name())
	for x: Guest in mgr.guests:
		if x.state in ["sitting", "fed"]:
			x.say(["You went out in that for a cat? No. You went out in that for two.", "Oh, look at it. It fits in a mug."].pick_random())
			break
	GameState.save_game()


## Hidden while it changes: the renderer lets go of a mesh's lights by its layer, and one changed in plain sight stays tied to a light that is freed later, which crashed the game.
func _layer(m: MeshInstance3D, to: int) -> void:
	var was := m.visible
	m.visible = false
	m.layers = to
	m.visible = was


func _undress() -> void:
	for m: MeshInstance3D in _worn():
		if m.has_meta("drawn"):
			_layer(m, m.get_meta("drawn")[0])
			m.cast_shadow = m.get_meta("drawn")[1]
			m.remove_meta("drawn")


func _give_back() -> void:
	_undress()
	var c := cat()
	c.remove_meta("lost")
	c.aloft = false
	c.top_level = false
	c.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT
	if not CarCat.riding():
		c.process_mode = Node.PROCESS_MODE_INHERIT
		c.usable.process_mode = Node.PROCESS_MODE_INHERIT
		c.visible = true
		c._shadow.visible = true
	c.scale = Vector3.ONE
	c.rotation = Vector3(0, c.face, 0)


# ---------------------------------------------------------------- the list (tutorial.gd). Biscuit cannot say anything on it: she is not here

func rows(T) -> Array:
	if not is_lost_night() or stage() == Lost.NO:
		return []
	var n := GameState.n
	var row := TutorialSteps._row
	var past := func(k: int) -> Callable: return func(): return stage() > k
	return [
		row.call("lamp", "it_lantern", "Take Ada's lantern", "", "On the floor by the door", func(): return StoryNights.LAMP_AT + Vector3(0, 0.5, 0), func(): return n.get("lantern", false) or stage() > Lost.OUT),
		row.call("prints", "it_paw", "Follow the paw prints", "", "From the porch steps", func(): return _next_print(T), func(): return door or stage() > Lost.OUT),
		row.call("both", "it_kitten", "Pick them both up", "", "In the hay", func(): return to_local(_nest().origin) + Vector3(0, 0.6, 0), past.call(Lost.OUT)),
		row.call("home", "it_house", "Carry them home", "", "To the fire. Don't run", func(): return _bed().p + Vector3(0, 0.7, 0) if mgr.player_inside() else TutorialSteps.DOOR_AT, past.call(Lost.HOME))]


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
