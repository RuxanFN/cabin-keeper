class_name Guest
extends Node3D
## One guest (1.0 `guests[i]` plus its `g.p` person), in group `guests`. The node is the person: the 1.0 cabin's coordinates
## are the Guests node's local space, so every number from cabin-keeper.html (SEATS, LOFT, door, path) is used as is.
## A Tripo model (assets/models/tripo/<key>.glb: one skinned mesh, TripoSkin moves it), walked with `gait`/`pathWalk`, sat with `poseSit`, hands placed with
## `reachArm` and feet with `legIK`; all joints use XYZ euler order like three.js, so the 1.0 angles carry over.
##
## API for the cooking and cocoa PRs: `receive(kind, dish)` (see below). Everything else is driven by Guests.

const D := preload("res://data/guests_data.gd")
const TF := preload("res://data/tripo_faces.gd")
const TM := preload("res://data/tripo_mouths.gd")
const HAND_OFF := Vector3(0, -0.255, 0.05)
const IN_LAP := 1.35                          ## how much larger a treat is in a guest's hands, whose mittens are big (Treats.IN_LAP)
const APPROACH_S := 14.0                      ## guests set off this early so they knock on time
const DRIVE_S := 56.0                         ## ...or this early by car (GuestCar: up the road, park, out, up the lane)
const LANE_WALK := 1.6                        ## m east of the lane's centre they walk up it from the lay-by
const ING_AVOID := {"onion": "onion", "mushroom": "mushroom", "milk": "dairy", "cream": "dairy"}   ## 1.0 ING[i].avoid

var mgr: Node                 ## Guests: the manager
var data: Dictionary           ## the traveler: key, name, role, likes, look, hello, trait, carry...
var state := "none"            ## none, knocking, arriving, sitting, fed, asleep
var seat := 0
var needs := {}                ## need -> {t, max, done, failed}
var avoid = null               ## {key, word, dishes} or null
var knock_at := 0.0
var next_knock := 0.0
var approach := false
var car: Node3D = null       ## GuestCar: the car they came up in (Driveway.ride), parked in the lay-by all night
var car_out := false
var waited := false
var t_arrive := 0.0            ## 1.0 g.t: counts up from a negative stagger once let in
var path: Array = []
var walk = null
var walk_done := false
var rise := false
var rise_h := 0.5
var sit_a = null
var seated_at := 0.0
var fed_at := 0.0
var warm_sum := 0.0
var warm_n := 0.0
var liked := false
var allergic := false
var tier := "plain"
var dish_key := ""
var well_made := false
var chef := false
var lukewarm := false
var full_recipe := false
var cocoa := false
var cocoa_perfect := false
var cookie := false
var cookie_tip := 0
var treats: Array = []        ## the extras they had (treats.gd): kinds, at most two
var treat_tip := 0
var pet_near := false
var stars := 0.0
var tip := 0
var good: Array = []
var bad: Array = []
var talked := false
var talked_pref := false
var arrive_snow := 0.0
var cat_t := 0.0
var wait_needs := false
var queue: Array = []         ## given and not begun yet, in the order you gave it: {k: meal, plate, mug or cookie, ...}
var course = null             ## the one of those in their hands
var snack: Node3D = null      ## the mug or the cookie, between both mittens (a bowl or a plate is `lap`)
var anim := ""                 ## "", tobed, toloft
var lying := false
var in_loft := false
var climb = null
var loft = null
var pose := 0.0
var pose_now := 0.0
var toss_t := -1.0
var z_t := 0.5
var doze_k := 0.0         ## 0 awake .. 1 fast asleep: falling asleep eases in
var knock_anim := 0.0
var _knock_sounded := false
var shawl := false
var hearth = null              ## the hearth walk belongs to a later PR; Faces and the check read these
var arguing := false
var loo = null                 ## the walk out to a porta-potty or the sauna (potties.gd, port PR 17): a Dictionary while it lasts
var loo_want := -1
var loo_done := false
var loo_yuck := false
var sauna := false
var sauna_want := -1
var convo_mood := ""
var lap: Node3D = null         ## the bowl in the lap while eating
var lap_soup: MeshInstance3D = null
var plated := false                 ## supper is on a plate, eaten with a fork (treats.gd)
var spoon: Node3D = null            ## the loose spoon they eat with: fixed in the right mitten for the whole meal (a child of its elbow), only the arm moves it
var spoon_blob: MeshInstance3D = null
var hand_side := 1.0
var spoon_tip := Vector3.ZERO      ## the spoon's bowl in the right elbow's space
var eat = null
var eat_total := 0.0
var carry: Node3D = null
var carry_held := false
var carry_at := "hand"
var carrying := false
var blanket: MeshInstance3D = null
var bed_at := [-3.55, 0.0, 0.52]
var speech = null              ## {text, shown, until}
var talk_until := 0.0
var face: Faces
var bubble: GuestBubble

var person: Node3D
var torso: Node3D
var head: Node3D
const GAZE_FIRE := Vector3(0, 0.7, -2.6)   ## inn-local: the hearth's flames
var _gaze := Vector3.ZERO
var _gaze_t := 0.0
var gaze_tilt := 0.0
const TUMMY := Vector3(0, 0.9, 0.2)
var growl_in := 1.5   ## seconds to the next tummy growl, once they have waited long enough (_rumble)
var growl_t := 0.0    ## what is left of the one going on (Faces.body_language)
var arms: Array = []
var elbows: Array = []
var legs: Array = []
var knees: Array = []
var mouth: MeshInstance3D = null
var face_mat: StandardMaterial3D = null   ## a Tripo body's own material copy: its detail layer paints the lids and hides the smile
var face_masks: Array = []   ## its detail masks, open and shut: both the lids mask now (the painted eyes stay covered; the Sparkle decals are the eyes)
var lid_want := 0.0   ## how shut the mood or sleep wants a Tripo face's lids this frame (Faces._lids; TripoSkin applies)
var lids: Array = []   ## a Tripo face's eyelids (its eyes are painted on): [{o, y0, h}], shut by Faces
var arm_hang := 0.07   ## the arms' outward tilt at a stand (a Tripo body measures its own: TripoSkin.arm_hang)
var mouth_off := Vector3(0, -0.075, 0.15)   ## the mouth in the head's space (a Tripo head is measured: TripoSkin.body)
var skin: TripoSkin = null
var _sw := [0.0, 0.0]
var _aq := [null, null]   ## each upper arm's turn last frame (smooth_arms)   ## each arm's current turn about its shoulder-to-hand line (_swivel), eased frame to frame
var hand_offs := [HAND_OFF, HAND_OFF]   ## where each mitten is from its elbow (a Tripo model's own HandL/HandR)
var hip_y := 0.64             ## the leg joints' height standing, thigh and shin lengths: the model's own (build)
var thigh := 0.3
var shin := 0.33
const PIPE_SMOKERS := ["fisherman", "detective"]   ## a sculpted pipe in the mouth: TripoSkin puts it on a surface of its own, hidden while they eat
const FROWNERS := ["countrygirl"]   ## Tilly: her painted smile can bend the other way (TripoSkin._frown). The shape costs memory, so only whoever's story needs it
const WIDE_BEARD := ["santa"]   ## a beard as wide as the shoulders: the hands go round it to the drinking bowl
## How the spoon sits in the mitten (_grip_basis), and how the arm turns with it over the bowl and at the mouth
## (reach_held's roll and lift): found by a search over every Tripo body for a level spoon and a mitten clear of the face.
const BEND := 2.6   ## rad: as far as an elbow folds
const SPOON_LONG := 1.5   ## times the model's own 20 cm, on a Tripo body
const SPOON_GRIP := 0.06   ## m along the model from its end: held partway down the handle (more, and the end pokes out through the back of a mitten)
const SPOON_PITCH := 0.45
const SPOON_YAW := -0.39
const SPOON_ROLL := -1.6
const SPOON_LOW := [1.55, 1.29]
const SPOON_HIGH := [1.07, 0.87]
var mouth_guard := 0.0   ## how far a face cage stands in front of the mouth (the bowl's rim stops there)
var elbow_side := 0.75     ## which way a reaching arm's elbow points (_elbow_out): 0 straight down, 1 well out to the side
var _reached := [false, false]   ## reach_arm has already turned this arm's elbow clear since the last clear_hands
var lap_fwd := 0.0          ## how far a costume's long skirt pushes the hands resting in the lap forward (the doctor's lab coat hangs straight when she sits)
var gaiter: Gait = null     ## how they walk, made at the first step
var _hip_at := []           ## the leg joints at rest
var _sit_from := []         ## the legs as a walk left them, eased out of while sitting down
const CLOSE_MAX := 1.2      ## s at most for the last step to come in
static var warmed := false     ## every townsperson's and crowd look is in `_bare` (TownLife._warm)
static var _bare := {}         ## str(look) -> a bare body (build(true)), kept off the tree to copy


func _ready() -> void:
	rotation_order = EULER_ORDER_XYZ
	add_to_group("guests")


## Build the person `look` names. Everybody has a model: `Guest.has_body` keeps those without one from being picked.
## `bare`: a look built before is a copy of that body (`_bare`).
func build(bare := false) -> void:
	var key := str(data.look)
	TripoSkin.lock.lock()
	var known: Node3D = _bare.get(key) if bare else null
	TripoSkin.lock.unlock()
	if known:
		person = known.duplicate()
	else:
		var tri := tripo_path(data.look)
		if tri == "":
			push_error("no model for %s: %s" % [data.get("key", "someone"), data.look])
			tri = "res://assets/models/tripo/crowd1.glb"   # somebody, not a crash
		var root: Node3D = (load(tri) as PackedScene).instantiate()
		person = root.get_node("Person")
		root.remove_child(person)
		root.free()
		if bare:
			var copy := person.duplicate()
			TripoSkin.lock.lock()
			_bare[key] = copy
			TripoSkin.lock.unlock()
	add_child(person)
	var sc: float = data.look.get("scale", 1.0)
	scale = Vector3.ONE * sc
	torso = _n("Torso")
	head = _n("Head")
	arms = [_n("ArmL"), _n("ArmR")]
	elbows = [_n("ElbowL"), _n("ElbowR")]
	legs = [_n("LegL"), _n("LegR")]
	knees = [_n("KneeL"), _n("KneeR")]
	_hip_at = [legs[0].position, legs[1].position]
	process_priority = 99   # after whoever walks them, before TripoSkin copies the joints
	process_physics_priority = 99
	for j in [torso, head] + arms + elbows + legs + knees:
		j.rotation_order = EULER_ORDER_XYZ
	hand_offs = [_n("HandL").position, _n("HandR").position]
	hip_y = legs[0].position.y
	thigh = absf(knees[0].position.y)
	shin = hip_y - thigh
	skin = TripoSkin.new(person)
	skin.guest = self
	person.add_child(skin)
	mouth_off = skin.body.get("mouth", mouth_off)
	arm_hang = skin.arm_hang()
	lap_fwd = 0.1 if data.look.get("costume", "") == "doctor" else 0.0
	var tk: String = data.look.get("tripo", data.look.get("costume", ""))
	if TF.FACES.has(tk):
		_tripo_face(TF.FACES[tk])
	arms[0].rotation.z = arm_hang
	arms[1].rotation.z = -arm_hang
	face = Faces.new(self)


## A Tripo face, painted on, gets lids to blink with and a mouth to open: skin-coloured
## domes over each painted eye, flat to the face, that grow down from the brow; a dark oval over the painted smile.
func _tripo_face(fc: Dictionary) -> void:
	var inv := skin._rel(head).affine_inverse()
	var tk0: String = data.look.get("tripo", data.look.get("costume", ""))
	mouth_guard = 0.06 if tk0 == "hockey" else 0.0
	skin.smooth_eyes(fc.eyes, fc.mouth + TM.TOP.get(tk0, []), fc.skin, tk0 in PIPE_SMOKERS, 0.14 if tk0 == "bergstrom" else 0.4, tk0.begins_with("granddaughter"), tk0 in FROWNERS)   # his white coat is the white of his beard
	for mi: MeshInstance3D in person.find_children("*", "MeshInstance3D", true, false):
		if mi.skin:
			mi.layers |= FACE_LAYER | Fire.FURNITURE_LAYER   # the hearth throws their shadow (fire.gd); only the body takes the painted lids and mouth (not a spoon passing the mouth)
	# blinks paint over the painted eyes in the body's own texture (its detail layer, masked
	# per model by tools/tripo_lids.gd): flat and exact, so no outline of an eye shows through a shut lid
	var tk: String = data.look.get("tripo", data.look.get("costume", ""))
	var base := "res://assets/models/tripo/%s_" % tk
	if ResourceLoader.exists(base + "lids.png"):
		var lm: Texture2D = load(base + "lids.png")
		face_masks = [lm, lm]   # the painted eyes stay painted over: the Sparkle decals are the eyes now
		for mi: MeshInstance3D in person.find_children("*", "MeshInstance3D", true, false):
			var m := mi.get_active_material(0) as StandardMaterial3D
			if mi.skin and m:
				face_mat = m.duplicate() as StandardMaterial3D
				if OS.get_environment("ARMDBG") != "":
					face_mat.vertex_color_use_as_albedo = true
					face_mat.albedo_texture = null
					face_mat.detail_enabled = false
				face_mat.detail_enabled = true
				face_mat.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MIX
				face_mat.detail_uv_layer = BaseMaterial3D.DETAIL_UV_1
				face_mat.detail_albedo = load(base + "facecol.png")
				face_mat.detail_normal = _flat_tex()
				face_mat.detail_mask = face_masks[0]
				for i in mi.mesh.get_surface_count():   # every surface but the mouth's pocket (TripoSkin._mouth_cut)
					var sm := mi.mesh.surface_get_material(i)
					if sm == null or sm.resource_name != "MouthPocket":
						mi.set_surface_override_material(i, face_mat)
	for ea: Array in fc.eyes:   # the shut lid's lash line, a little below the eye's middle
		var sf := skin.surf(ea[0], ea[1])
		var at: Vector3 = inv * Vector3(ea[0], ea[1], sf[0])
		var n: Vector3 = (inv.basis * (sf[1] as Vector3)).normalized()
		var lash := _face_decal(n, _soft_tex(), (fc.skin as Color).darkened(0.72))
		lash.size = Vector3(float(ea[2]) * 0.95, 0.09, maxf(0.004, float(ea[3]) * 0.14))
		lash.position = at + (inv.basis * Vector3(0, -float(ea[3]) * 0.12, 0))
		skin.eyes.add_child(lash)
		# the eye itself (Christian's "Sparkle", 2026-12-19): a glossy dark oval with two glints, the same size on every
		# model (the painted eyes ran from dots to big discs), hidden while the lids are shut
		var ew := clampf((float(ea[2]) + float(ea[3])) * 0.5 * 0.67, 0.03, 0.042)
		var eye := _face_decal(n, _eye_tex(), Color.WHITE)
		# 2 cm out (clear of the librarian's lenses) to 9 cm in (smooth_eyes pushes a sculpted eye back up to 7 cm)
		eye.size = Vector3(ew, 0.11, ew * 1.2)
		eye.position = at - n * 0.035
		eye.upper_fade = 0.0   # full strength wherever the face is in the box (the fade washed big eyes out)
		eye.lower_fade = 0.0
		eye.visible = true
		skin.eyes.add_child(eye)
		# under it, skin over the old eye's rim, both open and shut: the eye sits on many tiny UV islands, and at a distance the
		# texture's mipmaps bled their seams through as dark specks round the eye (the hard hat worker's)
		var halo := _face_decal(n, _soft_tex(), fc.skin)
		halo.size = Vector3(ew * 1.9, 0.11, ew * 1.2 * 1.75)
		halo.position = eye.position
		halo.upper_fade = 0.0
		halo.lower_fade = 0.0
		halo.sorting_offset = -1.0
		halo.visible = true
		skin.eyes.add_child(halo)
		lids.append({"lash": lash, "eye": eye})
	var ma: Array = fc.mouth
	var ms := skin.surf(ma[0], ma[1])
	var at: Vector3 = inv * Vector3(ma[0], ma[1], ms[0])
	var fn: Vector3 = (inv.basis * (ms[1] as Vector3)).normalized()
	# the open mouth is the model's own painted one opening (TripoSkin's "open" blend shape); this node's scale.y says how far
	var mw: float = clampf(ma[2] * 0.8, 0.032, 0.055)
	var holder := Node3D.new()   # x across, y up, z out of the face: the mouth's scale is width, opening, depth
	holder.basis = Basis.looking_at(-fn, Vector3.UP)
	holder.position = at
	head.add_child(holder)
	mouth = MeshInstance3D.new()
	mouth.scale = Vector3(1, 0.2, 0.4)
	mouth.visible = false
	holder.add_child(mouth)
	mouth_off = at + fn * 0.01   # the spoon and the cup come to it


const FACE_LAYER := 1 << 19
static var _soft: ImageTexture
static var _mtex: ImageTexture


## A decal's frame on the face: x across, y out of the face (decals paint along -y), z down.
static func _face_basis(n: Vector3) -> Basis:
	var x := Vector3.UP.cross(n).normalized()
	return Basis(x, n, x.cross(n))


func _face_decal(n: Vector3, tex: Texture2D, col: Color) -> Decal:
	var d := Decal.new()
	d.basis = _face_basis(n)
	d.texture_albedo = tex
	d.modulate = col
	d.cull_mask = FACE_LAYER
	d.normal_fade = 0.0   # paint the steep rim of a sculpted eye too
	d.size = Vector3(0.01, 0.03, 0.01)
	d.texture_normal = _flat_tex()   # smooths the sculpted eye under a lid, so no ring shows through
	d.visible = false
	return d


static var _flat: ImageTexture
static var _black: ImageTexture


static func _black_tex() -> ImageTexture:
	if _black == null:
		var im := Image.create(4, 4, false, Image.FORMAT_L8)
		_black = ImageTexture.create_from_image(im)
	return _black


static func _flat_tex() -> ImageTexture:
	if _flat == null:
		var im := Image.create(64, 64, false, Image.FORMAT_RGBA8)
		for y in 64:
			for x in 64:
				var r := Vector2((x + 0.5) / 32.0 - 1.0, (y + 0.5) / 32.0 - 1.0).length()
				im.set_pixel(x, y, Color(0.5, 0.5, 1.0, clampf((1.0 - r) / 0.18, 0.0, 1.0)))
		_flat = ImageTexture.create_from_image(im)
	return _flat


## A soft white disc (the lids, the lash lines and the patch over the smile take their colour from the decal's modulate).
static func _soft_tex() -> ImageTexture:
	if _soft == null:
		var im := Image.create(64, 64, false, Image.FORMAT_RGBA8)
		for y in 64:
			for x in 64:
				var r := Vector2((x + 0.5) / 32.0 - 1.0, (y + 0.5) / 32.0 - 1.0).length()
				im.set_pixel(x, y, Color(1, 1, 1, clampf((1.0 - r) / 0.18, 0.0, 1.0)))
		_soft = ImageTexture.create_from_image(im)
	return _soft


static var _eye: ImageTexture


## The Sparkle eye: a dark oval, a warm glow low in it, a big glint up and right and a small one down and left.
static func _eye_tex() -> ImageTexture:
	if _eye == null:
		const N := 128
		var dark := Color8(40, 24, 20)
		var glow := Color8(78, 48, 36)
		var im := Image.create(N, N, false, Image.FORMAT_RGBA8)
		for y in N:
			for x in N:
				var p := Vector2((x + 0.5) / (N * 0.5) - 1.0, (y + 0.5) / (N * 0.5) - 1.0)   # the oval fills the square
				var c := dark.lerp(glow, _cov(p, Vector2(0.0, 0.39), Vector2(0.67, 0.39), N))
				c = c.lerp(Color8(255, 250, 238), maxf(_cov(p, Vector2(0.33, -0.36), Vector2(0.33, 0.28), N), _cov(p, Vector2(-0.37, 0.36), Vector2(0.15, 0.125), N)))
				c.a = _cov(p, Vector2.ZERO, Vector2.ONE, N)
				im.set_pixel(x, y, c)
		im.generate_mipmaps()
		_eye = ImageTexture.create_from_image(im)
	return _eye


## How much of the pixel at p an ellipse (centre o, radii r) covers, antialiased over about a pixel.
static func _cov(p: Vector2, o: Vector2, r: Vector2, n: int) -> float:
	var f := ((p - o) / r).length()
	return clampf((1.0 - f) * minf(r.x, r.y) * n * 0.5, 0.0, 1.0)


## The open mouth: dark, rounded, the tongue low in it.
## Build a look's bare body ahead (TownLife, while the town loads hidden), so its first spawn is a copy too.
static func warm(look: Dictionary) -> void:
	if _bare.has(str(look)):
		return
	var g := Guest.new()
	g.data = {"look": look}
	g.build(true)
	g.free()


## A townsperson under `under`: one built ahead on a thread if there is one (`make_ahead`), else built now, which is 10 ms, a dropped frame.
static func come(who: Dictionary, under: Node) -> Guest:
	var g := take(who.look)
	if g:
		g.data = who
		under.add_child(g)
	else:
		g = Guest.new()
		g.data = who
		under.add_child(g)
		g.build(true)
	return g


## The one built ahead in this look, off the tree; null if there is none.
static func take(look: Dictionary) -> Guest:
	var g: Guest = _ahead.get(str(look))
	_ahead.erase(str(look))
	return g


## Is this look's body built? If not, it is next on the thread: ask again. Whoever brings people in asks first, so nobody is built mid-frame.
static func ready(look: Dictionary) -> bool:
	if not warmed or DisplayServer.get_name() == "headless" or _ahead.has(str(look)):
		return true
	make_ahead([look])
	return _ahead.has(str(look))


static var _ahead := {}      ## str(look) -> a Guest, built and off the tree
static var _ahead_job := -1
static var _ahead_new := []  ## what the job hands over: [key, Guest]

## Call it now and then: keeps one of each look built, one at a time on a thread of its own. Not headless: its renderer has only the one.
static func make_ahead(looks: Array) -> void:
	if not warmed or DisplayServer.get_name() == "headless":
		return
	if _ahead_job != -1:
		if not Job.done(_ahead_job):
			return
		Job.finish(_ahead_job)
		_ahead_job = -1
		for e in _ahead_new:
			_ahead[e[0]] = e[1]
		_ahead_new = []
	for look in looks:
		var k := str(look)
		if not _ahead.has(k):
			var out := _ahead_new
			_ahead_job = Job.start(func() -> void:
				var g := Guest.new()
				g.data = {"look": look}
				g.build(true)
				out.append([k, g])
				OS.delay_msec(25))   # a rest for the game: building without a stop slows its own thread to half
			return


## Free the kept bare bodies (TownLife leaving with its town).
static func drop_bare() -> void:
	if _ahead_job != -1:
		Job.finish(_ahead_job)
		_ahead_job = -1
	for e in _ahead_new:
		e[1].free()
	_ahead_new = []
	for g in _ahead.values():
		g.free()
	_ahead.clear()
	for p in _bare.values():
		p.free()
	_bare.clear()
	warmed = false


## The Tripo model for a look (its `tripo` key, else its costume), or "" if nobody has made it yet.
static func tripo_path(look: Dictionary) -> String:
	var k: String = look.get("tripo", look.get("costume", ""))
	var p := "res://assets/models/tripo/%s.glb" % k
	return p if k != "" and ResourceLoader.exists(p) else ""


## Whoever has no model yet stays away (Guests, RoadLift, the logbook): give their look a `tripo` key and they are back.
static func has_body(look: Dictionary) -> bool:
	return tripo_path(look) != ""


func _n(name: String) -> Node3D:
	return person.find_child(name, true, false) as Node3D


static func c(v) -> Color:
	return v if v is Color else Color.hex((int(v) << 8) | 0xFF)


func par(v: Vector3) -> Vector3:
	return get_parent().to_global(v)


func pending() -> Array:
	var out := []
	for k in needs:
		if not needs[k].done and not needs[k].failed:
			out.append(k)
	return out


## Starts and stops with no jerk: for hands.
func _smoother01(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x * x * (x * (x * 6.0 - 15.0) + 10.0)


func _smooth01(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)


func _ang_diff(a: float, b: float) -> float:
	return atan2(sin(a - b), cos(a - b))


# ---------------------------------------------------------------- poses (1.0 gait, standStill, poseSit, reachArm, legIK)

## One frame of walking at `v` m/s (0: come to a stand, or step round after a turn). The snowman hops; `W.ph` counts his hops.
func gait(W: Dictionary, dt: float, v: float) -> void:
	if data.get("look", {}).get("costume", "") == "snowman":
		load("res://scripts/visitors.gd").hop_gait(self, W, dt, v)   # port PR 14: no legs, so he hops
		return
	_gaiter().walk(dt, v)


## Standing about: the feet come to rest under them, and step round when they turn. The arms, head and torso are the caller's.
func stand(dt: float) -> void:
	if legless():
		return
	_gaiter().walk(dt, 0.0, false)


## Coming to a stand, arms and all: true once the last step is in.
func rest(dt: float) -> bool:
	if legless():
		return true
	_gaiter().walk(dt, 0.0)
	return gaiter.settled()


## Someone is in the way: stand and wait, then walk on (not while still getting up off a seat).
func pause(dt: float) -> void:
	if walk != null and walk.rise >= 1.0:
		walk.v = 0.0
		rest(dt)


func legless() -> bool:
	return data.get("look", {}).get("costume", "") == "snowman"


## Made at the first step.
func _gaiter() -> Gait:
	if gaiter == null:
		gaiter = Gait.new(self, self, skin.foot, data.get("key", ""), data.look)
	return gaiter


## The feet go down last, once whoever walks them this frame has put the body in its place.
func _process(_dt: float) -> void:
	if gaiter and gaiter.fresh and not gaiter.in_physics:
		gaiter.plant()
	if shawl:
		GuestQuilt.follow(self)


func _physics_process(_dt: float) -> void:
	if gaiter and gaiter.fresh and gaiter.in_physics:
		gaiter.plant()


## Back to a relaxed stand: nothing left frozen mid-stride.
func stand_still() -> void:
	torso.rotation = Vector3.ZERO
	torso.position = Vector3.ZERO
	torso.scale = Vector3.ONE
	head.rotation.z = 0.0
	head.rotation.y = 0.0
	_legs_rest()
	arms[0].rotation = Vector3(0, 0, arm_hang)
	arms[1].rotation = Vector3(0, 0, -arm_hang)
	for e in elbows:
		e.rotation.x = -0.15
		e.rotation.y = 0.0


## The legs straight under the body and the feet flat, whatever the walk left them at.
func _legs_rest() -> void:
	for i in 2:
		legs[i].rotation = Vector3.ZERO
		legs[i].position = Vector3(_hip_at[i].x, hip_y, _hip_at[i].z)
		knees[i].rotation = Vector3.ZERO
		if gaiter:
			gaiter.feet[i].rotation = Vector3.ZERO
	if gaiter:
		gaiter.reset()


## 1.0 pathWalk(): along `path` at a steady pace, easing in and out, turning smoothly round corners. True when there.
func path_walk(dt: float, speed := 0.9) -> bool:
	var W = walk
	if W == null:
		var cum := [0.0]
		for i in range(1, path.size()):
			cum.append(cum[i - 1] + Vector2(path[i].x - path[i - 1].x, path[i].z - path[i - 1].z).length())
		W = {"s": 0.0, "cum": cum, "total": cum[cum.size() - 1], "ph": 0.0, "v": 0.0, "rise": 0.0 if rise else 1.0}
		walk = W
	if W.rise < 1.0:
		W.rise = minf(1.0, W.rise + dt / 0.9)
		pose_sit_blend(1.0 - W.rise * W.rise * (3.0 - 2.0 * W.rise), rise_h)
		if W.rise < 1.0:   # up first, then off: setting out half seated slid them off the chair
			return false
	var remain: float = W.total - W.s
	var want: float = 0.0 if remain < 0.01 else speed * minf(1.0, remain / 0.55 + 0.2) * (0.55 + W.s * 1.5 if W.s < 0.3 else 1.0)
	W.v = lerpf(W.v, want, 1.0 - exp(-dt * 5.0))
	W.s = minf(W.total, W.s + W.v * dt)
	var r: float = minf(0.3, minf(W.s, W.total - W.s))   # round the path's corners off, or they'd slide sideways through them
	var pos := (_along(W, W.s - r) + _along(W, W.s) * 2.0 + _along(W, W.s + r)) / 4.0
	var ahead := _along(W, minf(W.total, W.s + 0.5))
	position.x = pos.x
	position.z = pos.z
	position.y = 0.0
	var dx := ahead.x - pos.x
	var dz := ahead.z - pos.z
	if Vector2(dx, dz).length() > 0.03:
		rotation.y += _ang_diff(atan2(dx, dz), rotation.y) * minf(1.0, dt * 6.0)
	var there: bool = W.total - W.s < 0.005 and W.v < 0.08
	if W.rise >= 1.0:
		gait(W, dt, 0.0 if there else W.v)
	if not there:
		return false
	W.end = W.get("end", 0.0) + dt   # there: the last step comes in under them before they do anything else
	if W.end < CLOSE_MAX and not legless() and not gaiter.settled():
		return false
	stand_still()
	return true


func _along(W: Dictionary, sv: float) -> Vector3:
	var i := 1
	while i < W.cum.size() - 1 and W.cum[i] < sv:
		i += 1
	var a: Vector3 = path[i - 1]
	var b: Vector3 = path[i]
	var L: float = (W.cum[i] - W.cum[i - 1])
	if L == 0.0:
		L = 1.0
	return a.lerp(b, clampf((sv - W.cum[i - 1]) / L, 0.0, 1.0))


## The turn that lets arm `i` hang down by the side.
func _hang(i: int) -> float:
	return arm_hang * (1 - 2 * i)


func pose_sit_blend(k: float, h: float) -> void:
	if k <= 0.0 and gaiter and not gaiter.idle():
		return   # still on their feet, turning round to the seat: the gait has the legs
	if gaiter and not gaiter.idle():   # mid-step (turning round to the seat): the legs ease out of it as they sit
		_sit_from = [legs[0].quaternion, legs[1].quaternion, knees[0].quaternion, knees[1].quaternion, gaiter.feet[0].quaternion, gaiter.feet[1].quaternion]
		gaiter.reset()
	var hips_on := (h + 0.08) / scale.y
	var hips := lerpf(hip_y, hips_on, k)
	torso.position.y = hips - hip_y
	for i in 2:
		legs[i].rotation = Vector3(-PI / 2.0 * k, 0, 0)
		legs[i].position = Vector3(_hip_at[i].x, hips, _hip_at[i].z)
		knees[i].rotation = Vector3(PI / 2.0 * k, 0, 0)
	if not _sit_from.is_empty():
		var ease_in := _smooth01(k / 0.4)
		for i in 2:
			legs[i].quaternion = (_sit_from[i] as Quaternion).slerp(legs[i].quaternion, ease_in)
			knees[i].quaternion = (_sit_from[2 + i] as Quaternion).slerp(knees[i].quaternion, ease_in)
			gaiter.feet[i].quaternion = (_sit_from[4 + i] as Quaternion).slerp(Quaternion.IDENTITY, ease_in)
		if k >= 0.4:
			_sit_from = []
	for i in 2:   # hanging, as at a stand: a body's arms at zero angle out to the sides, and so everyone sat, lay down and got up (Opal's hands 30 cm out)
		arms[i].rotation = Vector3(-0.4 * k, 0, _hang(i))
	for e in elbows:
		e.rotation.x = -0.8 * k
	if mgr != null and k > 0.0:
		_hands_home(k, false)


## Their hands go where they will rest as they sit down (the thighs) or lie back (the hips), instead of hanging out past the chair or the bed.
func _hands_home(k: float, bed: bool) -> void:
	elbow_side = 0.45
	for i in 2:
		if i == 0 and carry_held:
			continue
		var arm: Node3D = arms[i]
		var elbow: Node3D = elbows[i]
		var from := [arm.quaternion, elbow.rotation.x]
		reach_arm(i, _by_hip(i) if bed else _on_thigh(i))
		arm.quaternion = (from[0] as Quaternion).slerp(arm.quaternion, k)
		elbow.rotation.x = lerpf(from[1], elbow.rotation.x, k)
	elbow_side = 0.75


func _by_hip(i: int) -> Vector3:
	return person.to_global(Vector3(0.17 * signf((arms[i] as Node3D).position.x), hip_y + 0.02, 0.0))


func pose_sit(on: bool, h := 0.5) -> void:
	pose_sit_blend(1.0 if on else 0.0, h)


## 1.0 reachArm(): the arm's two joints put the hand on a world-space target (binary search for the elbow bend, then the
## shoulder turn). `i` is 0 for the left arm.
func reach_arm(i: int, target: Vector3, h := HAND_OFF) -> void:
	if h == HAND_OFF:
		h = hand_offs[i]
	var arm: Node3D = arms[i]
	var elbow: Node3D = elbows[i]
	var T: Vector3 = arm.get_parent().to_local(target) - arm.position
	var E0: Vector3 = elbow.position
	var d := minf(T.length(), _hand_at(0.0, h, E0).length() - 0.002)
	var lo := -2.6
	var hi := 0.0
	for k in 16:
		var m := (lo + hi) / 2.0
		if _hand_at(m, h, E0).length() > d:
			hi = m
		else:
			lo = m
	var b := (lo + hi) / 2.0
	var H := _hand_at(b, h, E0)
	T = T.normalized() * H.length() if T.length() > 0.0001 else Vector3(0, -H.length(), 0)
	var rho := Vector2(H.x, H.y).length()
	var phi := atan2(H.y, H.x)
	var ac := acos(clampf(T.x / rho, -1.0, 1.0))
	var c1 := wrapf(ac - phi, -PI, PI)
	var c2 := wrapf(-ac - phi, -PI, PI)
	var cc := c1 if absf(c1) < absf(c2) else c2
	var a := atan2(T.z, T.y) - atan2(H.z, rho * sin(phi + cc))
	arm.rotation = Vector3(wrapf(a, -PI, PI), 0, cc)
	elbow.rotation.x = b
	if not lying:   # always, not only bent: switching it off as the arm straightened dropped the turn in one frame
		_elbow_out(i, elbow_side)   # the IK alone doesn't say where the elbow goes: it folded in across the chest
		_swivel(i, T, _sw[i])
		_reached[i] = true
	else:   # in bed, under the quilt: a hand by the hip read as sunk into it, and the turn out twisted the mitten up through the quilt
		_sw[i] = 0.0


## The arm holding something: `h` (elbow space, the held thing's far end) goes to world `target` by the shoulder and the
## elbow alone, the forearm rolled `roll` (thumb inward) and the elbow `lift` out to its side from hanging straight down.
func reach_held(i: int, target: Vector3, h: Vector3, roll: float, lift: float) -> void:
	var arm: Node3D = arms[i]
	var elbow: Node3D = elbows[i]
	var side := signf(arm.position.x)
	var T: Vector3 = arm.get_parent().to_local(target) - arm.position
	var E0: Vector3 = elbow.position
	h = Basis(Vector3.UP, -roll * side) * h
	var p := E0.y * h.y + E0.z * h.z   # |E0 + Rx(b) h| = |T|, solved for the bend b
	var q := E0.z * h.y - E0.y * h.z
	var c0 := (T.length_squared() - E0.length_squared() - h.length_squared()) * 0.5 - E0.x * h.x
	var b := clampf(atan2(q, p) - acos(clampf(c0 / Vector2(p, q).length(), -1.0, 1.0)), -BEND, 0.0)
	elbow.rotation = Vector3(b, -roll * side, 0)
	var ax := T.normalized()
	var turn := Basis(Quaternion((E0 + Basis(Vector3.RIGHT, b) * h).normalized(), ax))
	var out := Vector3(side * sin(lift), -cos(lift), 0)
	var e := turn * E0
	arm.basis = Basis(ax, (e - ax * e.dot(ax)).signed_angle_to(out - ax * out.dot(ax), ax)) * turn


## Both arms' joints now, and easing from such a pose into this frame's: k 0 is the old pose, 1 the new.
func _arm_pose() -> Array:
	return (arms + elbows).map(func(j): return j.quaternion)


func _ease_arms(from: Array, right: float, left := right) -> void:
	var js := arms + elbows
	for i in 4:
		js[i].quaternion = (from[i] as Quaternion).slerp(js[i].quaternion, right if i % 2 else left)


## Once a frame, after all the posing (TripoSkin): an upper arm turns at most 5 rad/s. Near the shoulder the arm IK
## can swing a long way in one frame (a raised talking hand on a round body); spread over a few frames it is a gesture,
## not a snap. Not while eating: the spoon and the bowl must stay in the mittens.
func smooth_arms(dt: float) -> void:
	for i in 2:
		var arm: Node3D = arms[i]
		var q := arm.quaternion
		if eat == null and _aq[i] != null:
			var p: Quaternion = _aq[i]
			var ang := p.angle_to(q)
			var mx := 5.0 * maxf(dt, 1.0 / 240.0)
			if ang > mx:
				q = p.slerp(q, mx / ang)
				arm.quaternion = q
		_aq[i] = q


## A Tripo body is rounder than the poses were written for: a bent arm's elbow and forearm could end up in the belly.
## The arm turns about its shoulder-to-hand line (the hand stays put) to the smallest turn that clears them.
func _swivel(i: int, T: Vector3, cur := 0.0) -> void:
	var arm: Node3D = arms[i]
	var elbow: Node3D = elbows[i]
	var ax := T.normalized()
	var b0 := arm.basis
	var r := (skin.body.get("hand_r", 0.05) as float) * 0.7
	var sunk := func(a: float) -> float:
		arm.basis = Basis(ax, a) * b0
		return skin.sink(torso.to_local(elbow.global_position), r) + skin.sink(torso.to_local(elbow.to_global(hand_offs[i] * 0.5)), r)
	# `cur`: last frame's turn from the pose _elbow_out gives, so it follows on from it
	var want := clampf(cur, -1.4, 1.4)   # never round behind the back (the turn kept winding to half a turn)
	var best_s: float = sunk.call(want)
	if best_s == 0.0 and absf(want) > 0.01 and sunk.call(want * 0.8) == 0.0:
		want *= 0.8   # clear: ease back toward the posed arm
	if best_s > 0.0:   # the nearest turn to the current one that clears (searching out from it, so it never flips side)
		for k in range(1, 20):
			for sg in [1.0, -1.0]:
				var a: float = clampf(cur + sg * k * 0.08, -1.4, 1.4)
				var sk: float = sunk.call(a)
				if sk < best_s - 0.001:
					best_s = sk
					want = a
			if best_s == 0.0:
				break
	_sw[i] = lerpf(cur, want, 0.2)   # ease to it, a few frames, never a snap
	arm.basis = Basis(ax, _sw[i]) * b0


## The elbow drops down and out to its own side, as a person's does, not in across the chest: the arm turns about its
## shoulder-to-hand line, so the hand stays where it is.
func _elbow_out(i: int, side: float) -> void:
	var arm: Node3D = arms[i]
	var elbow: Node3D = elbows[i]
	var ax := (arm.basis * _hand_at(elbow.rotation.x, hand_offs[i], elbow.position)).normalized()
	var e := arm.basis * elbow.position
	var want := Vector3(signf(arm.position.x) * side, -0.65, -0.1)
	var ep := e - ax * e.dot(ax)
	var wp := want - ax * want.dot(ax)
	if wp.length() > 0.005:   # an arm almost straight has no elbow to turn: fade out, or its mitten would spin
		arm.basis = Basis(ax, ep.signed_angle_to(wp, ax) * smoothstep(0.003, 0.02, ep.length())) * arm.basis


## On top of the thigh on arm `i`'s side, toward the knee but near enough that the arm stays bent: a hand resting in the lap.
func _on_thigh(i: int) -> Vector3:
	var hr := (skin.body.get("hand_r", 0.05) as float)
	var arm: Node3D = arms[i]
	var sh := arm.global_position
	var x := person.to_local(sh).x
	var j := 0 if absf(person.to_local((legs[0] as Node3D).global_position).x - x) < absf(person.to_local((legs[1] as Node3D).global_position).x - x) else 1
	var far := _hand_at(0.0, hand_offs[i], (elbows[i] as Node3D).position).length() * scale.y * 0.9
	var up := global_basis.y.normalized() * (0.05 + hr * 0.8) + global_basis.z.normalized() * lap_fwd
	var hip := (legs[j] as Node3D).global_position
	var knee := (knees[j] as Node3D).global_position
	var p := hip
	for k in [0.75, 0.6, 0.45, 0.3]:
		p = hip.lerp(knee, k) + up
		if p.distance_to(sh) < far:
			break
	return sh + (p - sh).limit_length(far * 1.04)   # arms too short to reach it: the hand rests a little higher, or the arm locked straight


## A Tripo body is rounder than the slim one every pose's hand targets were written for: a mitten that ended up
## inside the torso is reached out to just in front of it (TripoSkin.clear). Runs after each frame's posing.
func clear_hands() -> void:
	if lying:   # in bed a hand by the hip read as inside the body, and reaching it out in front put the mitten up through the quilt
		return
	for i in 2:
		var p := torso.to_local((elbows[i] as Node3D).to_global(hand_offs[i]))
		var q := skin.clear(p)
		if q != p:
			if (legs[0] as Node3D).rotation.x < -0.8:   # seated: pushed out past the belly, a short arm locked straight; the hand rests higher up instead
				var sh := torso.to_local((arms[i] as Node3D).global_position)
				var far := _hand_at(0.0, hand_offs[i], (elbows[i] as Node3D).position).length() * 0.93
				var dy := sqrt(maxf(0.0, far * far - (q.x - sh.x) ** 2 - (q.z - sh.z) ** 2))
				q = skin.clear(Vector3(q.x, clampf(sh.y - dy, q.y, q.y + 0.1), q.z))
			reach_arm(i, torso.to_global(q))
		elif not _reached[i] and absf((elbows[i] as Node3D).rotation.x) > 0.25:   # a posed (not reached) bent arm: keep its elbow out of the belly too
			var arm: Node3D = arms[i]
			_swivel(i, arm.get_parent().to_local((elbows[i] as Node3D).to_global(hand_offs[i])) - arm.position)
		_reached[i] = false


func _hand_at(b: float, h: Vector3, E0: Vector3) -> Vector3:
	return Vector3(h.x, h.y * cos(b) - h.z * sin(b), h.y * sin(b) + h.z * cos(b)) + E0


## 1.0 legIK(): thigh and shin bend in the leg's own plane to put the sole on a target (Guests space).
func leg_ik(j: int, target: Vector3) -> void:
	var L: Node3D = legs[j]
	var t: Vector3 = L.get_parent().to_local(par(target)) - L.position
	var T := thigh
	var S := shin
	var d := clampf(Vector2(t.y, t.z).length(), 0.08, T + S - 0.002)
	var phi := atan2(t.z, -t.y)
	var a := acos(clampf((T * T + d * d - S * S) / (2.0 * T * d), -1.0, 1.0))
	var g := acos(clampf((T * T + S * S - d * d) / (2.0 * T * S), -1.0, 1.0))
	L.rotation.x = -(phi + a)
	knees[j].rotation.x = PI - g


## Lean the upper body about the hips, not the feet, so the waist stays on the legs.
func hip_lean(x: float, z: float) -> void:
	torso.rotation = Vector3(x, 0, z)
	var hl := Basis.from_euler(Vector3(x, 0, z), EULER_ORDER_XYZ) * Vector3(0, hip_y, 0)
	torso.position = Vector3(-hl.x, hip_y - hl.y, -hl.z)


# ---------------------------------------------------------------- carried bags (1.0 buildCarry, attachCarry, setDownCarry)

func attach_carry() -> void:
	if carry != null or data.get("carry") == null:
		return
	var kind: String = data.carry
	var item: Node3D = null
	if kind == "lantern":
		item = Hands.clone_item("Item_lantern")
		if item:
			item.position.y = -0.29
	elif D.CARRY_MODEL.has(kind):
		item = Hands.clone_item(D.CARRY_MODEL[kind], true)
		if item and kind == "skis":
			item.position.y = 0.36   # held by the shaft: from the grips the tips went into the ground
	else:
		item = Hands.clone_item("Item_carry_" + kind)
	if item == null:
		return
	var holder := Node3D.new()
	holder.name = "Carry_" + kind
	holder.add_child(item)
	if D.CARRY_TINTS.has(kind):
		var tints: Array = D.CARRY_TINTS[kind]
		var tint := c(tints[randi() % tints.size()])
		for mi in item.find_children("*", "MeshInstance3D", true, false):
			for i in mi.mesh.get_surface_count():
				var m := mi.get_active_material(i) as BaseMaterial3D
				if m and m.resource_name == "CarryTintClay":
					ClayLook.tint(mi, i, tint)
	var box := _aabb(holder)
	holder.set_meta("drop", -box.position.y)
	holder.set_meta("width", box.size.x)
	holder.set_meta("long", kind == "skis")
	if kind == "lantern":
		var hh := Hands.new()
		hh.glow_lantern(item, 0.9)
		hh.free()
		var l := OmniLight3D.new()
		l.light_color = Color.hex(0xFFB15AFF)
		l.light_energy = 1.6 * NightSky.I2E
		l.omni_range = 3.0
		l.omni_attenuation = 2.0
		l.position.y = -0.12
		holder.add_child(l)
		holder.set_meta("light", l)
	holder.position = hand_offs[0]
	holder.rotation.y = PI / 2.0
	elbows[0].add_child(holder)   # left hand: the right one knocks on the door
	carry = holder
	carry_held = true
	carrying = true


func _aabb(n: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var rel := Hands._rel(mi as Node3D, n)
		var bb: AABB = rel * (mi as MeshInstance3D).get_aabb()
		out = bb if first else out.merge(bb)
		first = false
	return out


func set_down_carry() -> void:
	if carry == null or not carry_held:
		return
	carry_held = false
	carrying = false
	carry.get_parent().remove_child(carry)
	mgr.add_child(carry)
	var s: Dictionary = mgr.seat(seat)
	var ry: float = s.ry
	var spot: Array = D.CARRY_SPOT[seat] if seat < D.CARRY_SPOT.size() else [0.45, 0.3]
	var sc := scale.x
	carry.scale = Vector3.ONE * sc
	carry.position = Vector3(s.p.x + cos(ry) * spot[0] + sin(ry) * spot[1], float(carry.get_meta("drop", 0.2)) * sc,
		s.p.z - sin(ry) * spot[0] + cos(ry) * spot[1])
	carry.rotation = Vector3(0, ry + (randf() - 0.5) * 0.3 + (PI / 2.0 if float(carry.get_meta("width", 0.0)) > 0.45 else 0.0), 0)
	if carry.get_meta("long"):
		carry.rotation = Vector3(0, ry, 0.13)   # poles stand on their tips, leaning on the seat beside their owner
	if carry.has_meta("light"):
		carry.get_meta("light").light_energy = 0.9 * NightSky.I2E


# ---------------------------------------------------------------- the night: arriving, knocking, sitting, needs

## 1.0 approachDoor(): up the road, in through the gate and along the path to the porch, then knock.
## 2.0: at the mountain inn they drive up (GuestCar): ride in it to the lay-by, climb out when the door opens, walk round
## the back of the car and up the lane's east side to the gate path. A late traveler, or a fourth car with the lay-by full,
## still walks up from the road as in 1.0.
func approach_door(dt: float) -> void:
	if not is_inside_tree():
		return
	if not approach:
		var k := _door_k()
		approach = true
		attach_carry()
		var drive := get_tree().get_first_node_in_group("driveway")
		car = drive.ride(self, knock_at - mgr.now) if drive else null
		if car:
			visible = false   # in the car
			knock_at = maxf(knock_at, mgr.now + DRIVE_S)
			return
		path = [Vector3(2.6 + k * 0.3, 0, 15.5 + k * 1.2), Vector3(2.46, 0, 12.0), Vector3(2.4, 0, 10.4), Vector3(2.32, 0, 6.3), _door_at(k)]
		position = path[0]
		rotation.y = PI
		walk = null
		rise = false
		visible = true
		knock_at = maxf(knock_at, mgr.now + APPROACH_S)   # set off late (the sign stayed Closed): the road timeout below counts from now, or they popped up at the door
	if car and not car_out:
		if not is_instance_valid(car):
			car = null
		elif car.door_open(car.riders.find(self)):
			_climb_out()
		else:
			return   # still on the way, or waiting for the door
	var slow: float = 1.0 - mgr.snowed_in() * 0.45
	var done := path_walk(dt, (1.25 if car else 0.95) * slow)   # brisk from the car: it is a long cold walk up
	position.y = porch_y(position.z, _ground_y() if car else 0.0)
	if not done and mgr.now < knock_at + (90.0 if car else 40.0):
		return   # never left waiting on the road for long
	if not done:
		position = path[path.size() - 1]
		stand_still()
	position.y = 0.07
	rotation.y = PI
	approach = false
	walk = null
	waited = true
	state = "knocking"
	next_knock = 0.0
	if GameState.n.get("doorOpen", false):   # 1.0: the door's already open for them, so they come straight in
		mgr.let_in()


## Will they come by car (the mountain inn's lane is here, and they are not the late traveler on foot)?
func _drives() -> bool:
	return not get_meta("late", false) and get_tree().get_first_node_in_group("driveway") != null


## Their spot on the porch: the k-th to come up stands a little behind and beside the others.
func _door_k() -> int:
	return mgr.guests.filter(func(x): return x != self and (x.state == "knocking" or (x.approach and x.visible))).size()


func _door_at(k: int) -> Vector3:
	return Vector3(2.0 + k * 0.75, 0, 4.35 + k * 0.35)


## The car door is open: stand up out of the seat (path_walk's rise), step out behind the door, round the car's tail, up
## the lane's east side (clear of the parked cars' tails and of cars coming up its west side), onto the path at the gate.
func _climb_out() -> void:
	car_out = true
	var i: int = car.riders.find(self)
	path = car.exit_path(i)
	var z: float = path[path.size() - 1].z - 1.2
	while z > 21.5:
		path.append(Vector3(DriveLane.cx(z) + LANE_WALK, 0, z))
		z -= 1.5
	var k := _door_k()
	path.append_array([Vector3(2.5, 0, 18.6), Vector3(2.46, 0, 12.0), Vector3(2.4, 0, 10.4), Vector3(2.32, 0, 6.3), _door_at(k)])
	position = path[0]
	position.y = _ground_y()
	var a: Vector3 = path[1] - path[0]
	rotation.y = atan2(a.x, a.z)
	walk = null
	rise = true      # path_walk stands them up from the seat before the first step
	rise_h = 0.42
	visible = true
	car.climbed_out(self)


## Up the 7 cm onto the porch boards over a step's length, not in one frame. `low`: the ground in front of them.
static func porch_y(z: float, low: float) -> float:
	return lerpf(0.07, low, smoothstep(5.15, 5.5, z))


func _ground_y() -> float:
	var drive := get_tree().get_first_node_in_group("driveway")
	if drive == null:
		return 0.0
	var w: Vector3 = mgr.to_global(position)
	return mgr.to_local(Vector3(w.x, drive.ground_y(w.x, w.z), w.z)).y


## Let in: the way to the seat (1.0 arriveKnocking, for one guest).
func arrive_knocking(k: int) -> void:
	var from := position
	rotation.y = PI
	for a in arms:
		a.rotation.x = 0.0
	var s: Dictionary = mgr.seat(seat)
	state = "arriving"
	t_arrive = -k * 1.2
	arrive_snow = mgr.snowed_in()
	if arrive_snow > 0.1:
		Sfx.play("guest_boots", global_position)
	if arrive_snow > 0.55 and not needs.has("cold"):
		needs.cold = {"t": 60.0, "max": 60.0, "done": false, "failed": false}
		mgr.toast(data.name + " stamps off snow. They need warming up.")
	var front: Vector3 = mgr.seat_front(s)
	path = [from]
	for v in s.via:
		path.append(v)
	path.append(front)
	sit_a = null
	walk = null
	walk_done = false
	rise = false
	add_to_group("walkers")   # the door swings open for them
	mgr.toast(data.name + " stamps the snow off their boots.")


func tick(dt: float, t: float) -> void:
	var now: float = mgr.now
	match state:
		"none":
			if approach or (mgr.open and now >= knock_at - (DRIVE_S if _drives() else APPROACH_S)):
				approach_door(dt)
			return
		"knocking":
			_knocking(dt)
			return
		"arriving":
			_arriving(dt)
			return
	warm_sum += mgr.cabin() * dt
	warm_n += dt
	if state == "sitting" or state == "fed":
		update_needs(dt, t)
	if Potties.tick_guest(self, dt):   # out to the porta-potty or the sauna and back (port PR 17)
		return
	var br := 1.0 + sin(t * 1.6 + seat) * 0.012
	if anim != "toloft":
		torso.scale = Vector3(1, br, 1)
	if anim == "toloft":
		_loft_climb(dt, t)
		return
	if lap != null:
		_eating(dt, t)
	elif snack != null:
		_snacking(dt)
	var talking: bool = speech != null and speech.shown < speech.text.length() and state != "asleep"
	if mouth and not eating():
		mouth.visible = talking
		if talking:
			mouth.scale = Vector3(0.85, 0.3 + 0.8 * absf(sin(t * 16.0 + sin(t * 4.3) * 2.0)), 0.4)
	if state != "asleep":
		face.live_face(dt, talking, eating())
		face.body_language(dt, t, talking)
	if state == "asleep" and anim == "tobed":
		_to_bed(dt)
		return
	if state == "asleep" and anim == "tosnow":
		_to_snow(dt)
		return
	if state == "asleep":
		_sleeping(dt, t)
	else:
		# 2.0 gaze: the keeper when close or talking, else now and then the fire or a neighbour, with a pitch to match
		_gaze_t -= dt
		var pl: Vector3 = mgr.player_local()
		var near := Vector2(pl.x - position.x, pl.z - position.z).length() < 3.5
		if near or talking:
			_gaze = pl + Vector3(0, 1.55, 0)
		elif _gaze_t <= 0.0:
			_gaze_t = 3.0 + randf() * 5.0
			var others: Array = mgr.guests.filter(func(o): return o != self and is_instance_valid(o) and o.position.distance_to(position) < 4.0)
			var r := randf()
			_gaze = (others.pick_random().position + Vector3(0, 1.4, 0)) if (r < 0.4 and not others.is_empty()) 				else (GAZE_FIRE if r < 0.75 else pl + Vector3(0, 1.55, 0))
		var to := _gaze - position
		var want := atan2(to.x, to.z) - rotation.y
		var ang := atan2(sin(want), cos(want))
		if not eating():
			var lim := 0.45 if skin.bearded else 0.6   # a beard twists against the coat past 0.45; a Tripo head on its thick neck: further, a scarf or long hair smears at the neck
			head.rotation.y = lerp_angle(head.rotation.y, clampf(ang, -lim, lim), 1.0 - exp(-dt * 4.0))
			var tilt := clampf(-atan2(to.y - 1.45 * scale.y, Vector2(to.x, to.z).length()), -0.3, 0.35)
			gaze_tilt = lerpf(gaze_tilt, tilt if absf(ang) < 1.2 else 0.0, 1.0 - exp(-dt * 3.0))   # faces.gd adds it to the mood's nod


## How somebody knocks, by their nature: the sound, and when its raps land, s. The arm comes up, raps with them, and goes down again.
const KNOCKS := {"knock_shy": [0.0, 0.42], "knock_loud": [0.0, 0.33], "knock_tune": [0.0, 0.21, 0.43, 0.63, 0.87]}
const KNOCK_FIRST := 0.3
var _knock := "knock_loud"


func _knock_len() -> float:
	return KNOCK_FIRST + float(KNOCKS[_knock][-1]) + 0.6


func _knocking(dt: float) -> void:
	next_knock -= dt
	if next_knock <= 0.0:
		next_knock = 8.0
		var mood := String(data.get("trait", ""))
		_knock = "knock_shy" if mood in ["shy", "sleepy", "worrier"] else ("knock_tune" if mood in ["cheerful", "chatty", "curious"] else "knock_loud")
		knock_anim = _knock_len()
		_knock_sounded = false
		mgr.toast("Someone is knocking at the door.")
	if knock_anim > 0.0:
		knock_anim -= dt
		var t := _knock_len() - knock_anim
		var raise := _smooth01(t / 0.28) * (1.0 - _smooth01((t - _knock_len() + 0.3) / 0.28))
		var rap := 0.0
		for at: float in KNOCKS[_knock]:
			rap = maxf(rap, 1.0 - absf(t - KNOCK_FIRST - at) / 0.07)
		if t >= KNOCK_FIRST and not _knock_sounded:
			_knock_sounded = true
			Sfx.play(_knock, mgr.to_global(Vector3(2.0, 1.4, 2.8 if mgr.player_inside() else 3.4)), 1.5, 1.0, "SFX", 9.0)   # the door itself sounds, on your side of it: from the porch it came through the wall, too soft to notice
		arms[1].rotation = Vector3(-0.95 * raise, 0.0, -arm_hang + 0.12 * raise)
		elbows[1].rotation.x = lerpf(-0.15, -1.3, raise) + rap * 0.45 * raise   # the forearm snaps at the door
		if knock_anim <= 0.0:
			arms[1].rotation = Vector3(0, 0, -arm_hang)
			elbows[1].rotation.x = -0.15


func _arriving(dt: float) -> void:
	t_arrive += dt * 0.7
	if t_arrive < 0.0:
		visible = waited
		return
	visible = true
	if not walk_done:
		walk_done = path_walk(dt, 0.9)
		if position.z > 3.12:
			position.y = 0.07 * smoothstep(3.12, 3.4, position.z)   # still on the porch boards (the door wall is at z 3.08)
		if not walk_done:
			return
	var s: Dictionary = mgr.seat(seat)
	if sit_a == null:
		sit_a = {"k": 0.0, "from": position, "ry0": rotation.y, "ph": 0.0}
		Sfx.play("guest_coat", global_position + Vector3.UP * 0.8, 0.55)
	var A: Dictionary = sit_a
	A.k = minf(1.0, A.k + dt / 1.5)
	var k1 := _smooth01(A.k / 0.5)
	var k2 := _smooth01((A.k - 0.42) / 0.58)
	rotation.y = A.ry0 + _ang_diff(s.ry, A.ry0) * k1
	position = Vector3(lerpf(A.from.x, s.p.x, k2), 0.02 * k2, lerpf(A.from.z, s.p.z, k2))
	pose_sit_blend(k2, s.h)
	if k2 <= 0.0 and k1 < 1.0:
		gait(A, dt, 0.0)   # little steps while turning round
	if k2 > 0.0 and k2 < 1.0:
		torso.rotation.x = sin(k2 * PI) * 0.18   # lean forward as they lower themselves
	if A.k < 1.0:
		return
	sit_a = null
	torso.rotation = Vector3.ZERO
	state = "sitting"
	Sfx.play("chair_settle", global_position + Vector3.UP * float(s.h), 0.9, 1.0, "SFX", 2.5)
	if arrive_snow > 0.1:
		Sfx.play("drip_snow", global_position, 0.35)
	knock_anim = 0.0   # let in mid-knock: left running, it kept their hands off their lap all evening
	seated_at = mgr.now
	position = s.p
	position.y = 0.02
	set_down_carry()
	rotation.y = s.ry
	pose_sit(true, s.h)
	remove_from_group("walkers")
	mgr.guest_seated(self)


const GENTLE := 0.25   ## how fast patience runs down in gentle mode (Settings)


## 1.0 updateNeeds(): patience runs down at a rate that depends on the room; each wish can fail.
var _throat_in := 45.0 + float(get_instance_id() % 76)
var _brr_in := 3.0   ## s to their next shiver


func update_needs(dt: float, t: float) -> void:
	var cat_near: bool = mgr.cat_near(self, 1.25)
	for k in pending():
		if k == "food" and state != "sitting":
			continue
		var rate := 1.0
		if k == "cold":
			var cab: float = mgr.cabin()
			rate = 1.6 if cab < 40.0 else (0.7 if cab > 65.0 else 1.0)
		if cat_near and (k == "cold" or k == "cat"):
			rate *= 0.5
		if GameState.settings.get("gentle", false):
			rate *= GENTLE
		if mgr.frozen or GameState.n.get("clockHeld", false):
			rate = 0.0   # nobody runs out of patience while you talk to someone or learn
		needs[k].t -= dt * rate
		if needs[k].t <= 0.0:
			needs[k].failed = true
			face.emote("sad", 5.0)
			mgr.toast(data.name + " " + D.NEED_FAIL[k])
		elif k == "food" and rate > 0.0:
			_rumble(dt, needs[k].t / needs[k].max)
	if state == "sitting" and speech == null and not mgr.frozen:
		_throat_in -= dt
		if _throat_in <= 0.0:
			_throat_in = randf_range(75.0, 160.0)
			Sfx.play("throat", head.global_position, 0.14, randf_range(0.86, 1.15), "Voice")
	if pending().has("cat") and cat_near:
		cat_t += dt
		if cat_t > 3.0:
			need_done("cat")
	# frozen guests shiver until they are warm
	if pending().has("cold") and state == "sitting":
		torso.rotation.z = sin(t * 38.0) * 0.02
		_brr_in -= dt
		if _brr_in <= 0.0:
			_brr_in = randf_range(16.0, 32.0)
			if data.get("trait", "") in ["shy", "worrier"] or randf() < 0.35:
				Sfx.play("warm_hands", global_position + Vector3.UP, 0.9, 1.0, "SFX", 1.6)
			else:
				Sfx.person("sneeze" if randf() < 0.25 else "shiver", data, global_position + Vector3.UP * 1.1)
	elif state == "sitting" and torso.rotation.z != 0.0:
		torso.rotation.z = 0.0
	if state == "fed" and wait_needs and settled():
		wait_needs = false
		go_to_sleep()


## Half their patience for a hot meal gone, their tummy growls now and then, sooner and sooner: a hand goes to it, shyly.
func _rumble(dt: float, left: float) -> void:
	if left > 0.5:
		return
	growl_in -= dt
	if growl_in > 0.0 or face.hands == null:   # (no hands: a handshake, a quilt, a line being acted out)
		return
	growl_in = lerpf(8.0, 20.0, left * 2.0) * randf_range(0.8, 1.2)
	growl_t = 1.8
	face.emote("shy", 2.6)
	Sfx.play("tummy", torso.to_global(TUMMY), 1.0, 1.0 / clampf(person.scale.y, 0.75, 1.2), "SFX", 3.0)


## 1.0 needDone(): true if that wish was open and is now met.
func need_done(k: String, quiet := false) -> bool:
	var v = needs.get(k)
	if v == null or v.done or v.failed:
		return false
	v.done = true
	GameState.g.needsMet = int(GameState.g.get("needsMet", 0)) + 1
	if k != "food":
		face.emote("happy", 3.0)
		if k == "cold" or (k in ["cat", "music"] and data.get("trait", "") in ["sleepy", "shy"]):
			Sfx.play("warm_sigh", head.global_position, 0.85, 0.95 if data.get("trait") == "sleepy" else 1.0, "Voice", 1.6)
		elif k in ["cat", "music"]:
			Sfx.person("laugh", data, global_position + Vector3.UP * 1.1)
		Quests.event("need", {"g": self, "k": k})
	mgr.hearts(self, 6)
	if not quiet and D.NEED_DONE.has(k):
		mgr.toast(data.name + " " + D.NEED_DONE[k])
	return true


## What the cooking and cocoa PRs call. `kind` is a dish key (Recipes.RECIPES) or "food" for a bowl;
## cocoa, cookie, blanket, cat, music for the other wishes. `dish` (bowls): {dish, tier, ings, cold}. False when the guest
## cannot take it (not seated, asleep, already fed).
func receive(kind: String, dish = null) -> bool:
	if state != "sitting" and state != "fed":
		return false
	match kind:
		"cocoa":
			if cocoa:
				return false
			cocoa = true
			Sfx.play("cup_set", global_position + Vector3.UP)
			cocoa_perfect = dish is Dictionary and dish.get("tier", "") in ["perfect", "deluxe"]
			face.emote("happy", 3.5)
			need_done("cocoa", true)
			Quests.event("cocoa", {"g": self})
			_serve({"k": "mug", "item": "Item_mug", "mallows": int(dish.get("mallows", 0)) if dish is Dictionary else 0})
			return true
		"cookie":
			if cookie:
				return false
			cookie = true
			cookie_tip = int(dish.get("tip", 0)) if dish is Dictionary else 0
			need_done("sweet", true)
			face.emote("excited" if cookie_tip > 1 else "happy", 3.5)
			Quests.event("cookie", {"g": self})
			_serve({"k": "cookie", "item": "Item_cookie_" + (String(dish.get("type", "choc")) if dish is Dictionary else "choc")})
			return true
		"treat":
			if treats.has(dish.dish):
				return false
			treats.append(dish.dish)
			if dish.dish in Treats.MUGS:
				Sfx.play("cup_set", global_position + Vector3.UP)
			treat_tip += 1 + int(dish.tip)
			if dish.sweet:
				need_done("sweet", true)
			face.emote("excited" if int(dish.tip) > 1 else "happy", 3.5)
			_serve({"k": "mug" if dish.dish in Treats.MUGS else "plate", "item": dish.dish})
			return true
		"blanket":
			if not pending().has("cold"):
				return false
			shawl = true
			Sfx.play("wool_move", global_position + Vector3.UP, 0.9)
			need_done("cold")
			face.emote("content", 4.0)
			Quests.event("blanket", {"g": self})
			return true
		"cat", "music":
			return need_done(kind)
	if state != "sitting":
		return false
	var d: Dictionary = dish if dish is Dictionary else {}
	dish_key = String(d.get("dish", kind if D.DISHES.has(kind) else data.likes))
	liked = data.likes == dish_key
	tier = String(d.get("tier", "plain"))
	var ings: Array = d.get("ings", [])
	allergic = avoid != null and ings.any(func(i): return ING_AVOID.get(i, "") == avoid.key)
	if allergic:
		liked = false
	full_recipe = bool(d.get("full", false))
	well_made = tier != "plain"
	chef = tier == "perfect"
	lukewarm = bool(d.get("cold", false))
	state = "fed"
	fed_at = mgr.now
	GameState.g.served = int(GameState.g.get("served", 0)) + 1
	need_done("food", true)
	treat_tip += int(d.get("tip", 0))
	if d.get("sweet", false):
		need_done("sweet", true)
	Quests.event("bowl", {"g": self, "dish": dish_key, "tier": tier})
	face.emote("disgust" if allergic else ("excited" if liked or tier == "perfect" else ("content" if tier == "plain" else "happy")), 4.0)
	eat_total = 10.0 if allergic else 18.0 + randf() * 8.0
	_serve({"k": "meal", "item": dish_key, "total": eat_total})
	if not allergic and (liked or tier != "plain"):
		get_tree().create_timer(2.5).timeout.connect(func(): Sfx.person("mmm", data, global_position + Vector3.UP * 1.1))
	if liked:
		mgr.hearts(self, 8)
	var line: String
	if allergic:
		line = "Oh. Oh no. There are " + avoid.word + " in this."
	elif tier == "perfect":
		line = D.TIER_LINES.perfect.pick_random()
	elif tier == "plain" and not liked:
		line = D.TIER_LINES.plain.pick_random()
	else:
		line = (D.THANKS.liked if liked else D.THANKS.ok).pick_random()
	if not mgr.story.fed(self):   # port PR 13: a story traveler's thanks and gift, an oddball's trick
		say(line)
	mgr.guest_fed(self)
	return true


## Whatever you give them they eat or drink, one thing after another in the order you gave it.
func _serve(c: Dictionary) -> void:
	queue.append(c)
	if course == null:
		_next_course()


func _next_course() -> void:
	course = null if queue.is_empty() else queue.pop_front()
	if course == null:
		return
	eat = null
	if course.k in ["meal", "plate"]:
		_bowl_at(mgr.seat(seat).h, course.item)
	else:
		_take_snack()
	if not eating():   # no model for it
		_course_done()


## Done with that one: the next, or to sleep once they are fed and nothing keeps them up.
func _course_done() -> void:
	course = null
	_next_course()
	if course != null or state != "fed":
		return
	if settled():
		go_to_sleep()
	elif not wait_needs:
		wait_needs = true
		if not pending().is_empty():
			mgr.toast(data.name + " finishes eating, but is still hoping for " + " and ".join(pending().map(func(k): return D.NEEDS[k].what)) + ".")


func eating() -> bool:
	return lap != null or snack != null


## Everything eaten, every wish seen to, nothing left to say, and not Halvard waiting for his pick.
func settled() -> bool:
	return course == null and pending().is_empty() and mgr.now >= talk_until and not mgr.convo.on and not mgr.story.waits_for_pick(self)


func _bowl_at(h: float, what: String) -> void:   # h: the seat's height
	var treats: GDScript = load("res://scripts/treats.gd")
	plated = treats.KINDS.has(what)
	lap = treats.plate(what, 1) if plated else Hands.clone_item("Item_bowl")
	if lap == null:
		return
	var sy := scale.y
	var sz := scale.z
	person.add_child(lap)
	lap.scale = Vector3(1.0 / scale.x, 1.0 / sy, 1.0 / sz) * (IN_LAP if plated else 1.0)
	lap.position = Vector3(0, (h + 0.2) / sy, 0.3 / sz)
	lap_soup = Hands.fill_soup(lap, what)
	var own := lap.find_child("Spoon", true, false) as Node3D
	if own:
		own.visible = false   # the bowl model's own spoon: the guest eats with a loose one
	_make_spoon()


func look_key() -> String:
	return String(data.get("look", {}).get("tripo", data.get("look", {}).get("costume", "")))


## The carved spoon (clay_soup.glb: along +Z, held partway down the handle) and a spoonful of the dish on it.
func _make_spoon() -> void:
	if plated:
		_make_fork()
	else:
		spoon = Hands.clone_item("Item_spoon")
		spoon_blob = Hands.fill_soup(spoon, dish_key)
	(elbows[1] as Node3D).add_child(spoon)
	spoon_blob.visible = false
	hand_side = signf(person.to_local(arms[1].global_position).x)
	if hand_side == 0.0:
		hand_side = 1.0
	var sl := SPOON_LONG / scale.y   # a Tripo mitten is as big as the face: a longer spoon keeps it off the face
	spoon.basis = _grip_basis(SPOON_PITCH, SPOON_YAW, SPOON_ROLL)
	var far := person.to_local((head as Node3D).to_global(mouth_off)).distance_to(person.to_local((arms[1] as Node3D).global_position))
	while true:   # with a mouth level with the shoulder, the arm cannot fold far enough for a long spoon: a shorter one
		spoon_tip = hand_offs[1] + spoon.basis.z * (0.2 - SPOON_GRIP) * sl
		if sl * scale.y <= 0.7 or _hand_at(-BEND, Basis(Vector3.UP, -SPOON_HIGH[0] * hand_side) * spoon_tip, (elbows[1] as Node3D).position).length() < far - 0.02:
			break
		sl -= 0.05
	spoon.position = hand_offs[1] - spoon.basis.z * SPOON_GRIP * sl
	spoon.scale = Vector3.ONE * sl


## The fork for what comes on a plate, set along the spoon's length so the mitten holds and lifts it the same way.
func _make_fork() -> void:
	spoon = Node3D.new()
	var fork := Hands.clone_item("Treat_eatfork")
	fork.position.z = 0.052   # its tines where the spoon's bowl is, 0.2 m along
	spoon.add_child(fork)
	var bit := Node3D.new()   # a forkful on them
	bit.position = Vector3(0, 0.007, 0.2)
	bit.scale = Vector3(0.75, 0.42, 0.8)
	spoon.add_child(bit)
	spoon_blob = MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.017
	ball.height = 0.034
	spoon_blob.mesh = ball
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("D9A35A")
	spoon_blob.material_override = m
	bit.add_child(spoon_blob)


## How the spoon sits in the mitten (elbow space, +Z from the grip to the bowl): out past the thumb, which is forward on a
## hanging arm, tipped `pitch` toward the fingers and `yaw` toward the palm's side, turned `roll` about its handle.
func _grip_basis(pitch: float, yaw: float, roll: float) -> Basis:
	return Basis(Vector3.UP, -yaw * hand_side) * Basis(Vector3.RIGHT, pitch) * Basis(Vector3.BACK, roll * hand_side)


func _drop_spoon() -> void:
	if spoon:
		spoon.queue_free()
		for e in elbows:
			e.rotation.y = 0.0   # only a meal rolls the forearms
	spoon = null
	spoon_blob = null


## A meal: the spoon dips through the soup in one loop, rises level to the lips (a hot one waits there to be blown on), is
## taken, and goes back down over the bowl while they chew; now and then a pause to look round. The spoon is fixed in the
## right mitten, so all of its movement is the arm's. The bowl rides in the left; for the last of it the spoon is left in the
## bowl, and both hands lift it and tip the near rim to the lips.
func _eating(dt: float, t: float) -> void:
	if eat == null:
		eat = {"ph": 0.0, "len": 3.6, "bite": 0, "bites": maxi(5, roundi(float(course.get("total", 0.0)) / 3.6)), "pause": 0.0, "look": 0.0, "look_y": 0.0, "full": false, "put": false, "hot": false, "drink": 0.0, "hold": 0.0, "from": null,
			"arms": _arm_pose(), "in": 0.0}
	var E: Dictionary = eat
	var up := 0.0
	var mouth_open := 0.0
	var chew := 0.0
	var blow := false
	var seg_ := func(a0: float, b0: float) -> float: return _smoother01((E.ph - a0) / (b0 - a0))
	if E.ph == 0.0:
		E.hot = not lukewarm and E.bite < 3   # for the whole spoonful: changed on the bite itself, the arm jumped
	var hot: bool = E.hot
	var bt0 := 0.6 if hot else 0.46   # the spoon is in the mouth from here
	var bt1 := bt0 + 0.07
	E.in = minf(1.0, E.in + dt / 1.1)   # the hands come to the bowl from wherever they were
	if not E.put:
		if E.pause > 0.0:
			E.pause -= dt
		elif E.in > 0.7:
			E.ph += dt / (E.len + (0.7 if hot else 0.0))
		if E.ph >= 1.0:
			E.ph = 0.0
			E.len = 3.2 + randf()   # no two spoonfuls, or guests, in step
			if E.bite > 0 and E.bite % 3 == 0 and E.bite < E.bites:
				E.pause = 1.8 + randf() * 2.0
				E.look = (-1.0 if randf() < 0.5 else 1.0) * (0.35 + randf() * 0.4)
		up = seg_.call(0.15, 0.42) * (1.0 - seg_.call(bt1, bt1 + 0.27))
		blow = hot and E.ph > 0.41 and E.ph < 0.53
		if blow and E.bite == 1 and not E.has("cooled"):
			E.cooled = true
			Sfx.play("cool_spoon", head.global_position, 0.88, 1.0, "Voice", 1.4)
		var taken: float = seg_.call(bt0 + 0.01, bt0 + 0.05)
		if E.ph >= 0.11 and E.ph < 0.15:   # under the soup
			if E.bite >= E.bites:
				E.put = true
			else:
				if not E.full and not plated:
					Sfx.play("bowl_spoon", lap.global_position, 0.7)
				E.full = true
		mouth_open = seg_.call(bt0 - 0.12, bt0 - 0.02) * (1.0 - taken)
		if spoon_blob:
			spoon_blob.scale = Vector3.ONE * maxf(0.01, 1.0 - taken)   # sipped off the spoon, not gone in a frame
		if E.full and taken >= 1.0:
			E.full = false
			E.bite += 1
			Sfx.play("eat_soft" if plated else "eat_soup", (head as Node3D).global_position, 0.6)
			_soup_level(float(E.bite) / E.bites)
		if E.bite > 0 and E.ph > bt1:   # slow, even chews that die away
			chew = (0.5 - 0.5 * cos((E.ph - bt1) * E.len * TAU * 1.7)) * seg_.call(bt1, bt1 + 0.05) * (1.0 - seg_.call(0.85, 1.0))
			mouth_open = maxf(mouth_open, chew * 0.32)
	var last: bool = E.put
	if last:
		if E.drink == 0.0:
			E.arms = _arm_pose()   # the hands go to the bowl from there; the spoon stays in it as it is
			if spoon:
				spoon.reparent(lap)
		E.drink = minf(1.0, E.drink + dt / 2.4)
		if E.drink >= 1.0:
			E.hold += dt
		if E.hold > 0.2 and E.hold < 1.5:
			if not plated and not E.has("sipped"):
				E.sipped = true
				Sfx.play("soup_finish", head.global_position, 0.87, 1.0, "SFX", 1.8)
			mouth_open = 0.32
	var drink_k := (_smoother01((E.drink - 0.35) / 0.65) * (maxf(0.0, 1.0 - (E.hold - 1.5) / 0.8) if E.hold > 1.5 else 1.0)) if last else 0.0
	# the head bows to the bowl, comes up to meet the spoon and nods with the chewing; the shoulders lean in a little for it
	var ek := 1.0 - exp(-dt * 7.0)
	E.look_y = lerpf(E.look_y, E.look if E.pause > 0.0 else 0.0, 1.0 - exp(-dt * 3.0))
	head.rotation.x = lerpf(head.rotation.x, lerpf(0.18, 0.02, up) + chew * 0.025 - drink_k * 0.42 + (-0.08 if E.pause > 0.0 else 0.0), ek)
	head.rotation.y = lerpf(head.rotation.y, E.look_y, ek)
	head.rotation.z = lerpf(head.rotation.z, 0.0, ek)
	torso.rotation.x = lerpf(torso.rotation.x, 0.02 + up * 0.05, ek)
	if not last:
		arms[0].rotation = Vector3(-0.6 + up * 0.05, 0, -0.5)
		elbows[0].rotation = Vector3(-0.55 - up * 0.1, 0, 0)   # a Tripo bowl lower and further out: on a short body the spoon hand crossed the chin to reach it
		clear_hands()
		var hand := person.to_local((elbows[0] as Node3D).to_global(hand_offs[0]))   # the bowl rides in the left mitten
		# held up in front of the chest, under the chin: the spoon goes a short way up, not across the body from the side
		var ml := person.to_local((head as Node3D).to_global(mouth_off))
		var sh := person.to_local((arms[0] as Node3D).global_position)   # mid-chest, below the shoulder: with no neck the shoulder is level with the chin
		var tgt := Vector3(lerpf(hand.x, ml.x, 0.55), minf(sh.y - 0.2, ml.y - 0.33) + up * 0.03, ml.z + 0.17)   # and well below a low mouth (the musician's is level with his shoulders)
		var rim := torso.to_local(person.to_global(tgt + Vector3(0, 0.1, 0)))
		var out := skin.clear(rim).z - rim.z
		tgt.z += out   # out past a scarf or a beard hanging where the bowl is
		if spoon:   # but over to the spoon arm's side if it would not reach (back would be into the chest)
			var rs := person.to_local((arms[1] as Node3D).global_position)
			var far := _hand_at(0.0, Basis(Vector3.UP, -SPOON_LOW[0] * hand_side) * spoon_tip, (elbows[1] as Node3D).position).length() - 0.03
			var soup := tgt + Vector3(0, 0.1, 0) - rs
			var side := sqrt(maxf(0.0, far * far - soup.y * soup.y - soup.z * soup.z))
			if side > 0.0:
				tgt.x = rs.x + clampf(soup.x, -side, side)
			else:   # shoulders set far back (the hiker's pack): as near as it was
				tgt.z -= out
		var hr := (skin.body.get("hand_r", 0.05) as float)
		var roll := -1.35
		for it in 3:   # palm up under the bowl (thumb up, it came through the soup; on broad shoulders one fixed turn left the hand hanging)
			reach_held(0, person.to_global(tgt), hand_offs[0], roll, 0.6)
			var fore: Basis = (arms[0] as Node3D).basis * (elbows[0] as Node3D).basis
			var ax := fore.y.normalized()
			var palm := -fore.x * signf(sh.x)
			roll = clampf(roll - signf(sh.x) * (palm - ax * palm.dot(ax)).signed_angle_to(Vector3.UP - ax * ax.y, ax), -2.6, -0.6)
		for it in 3:   # a steep forearm (an accordion on the chest pushes the hand in) raised the mitten past the bowl to the face
			reach_held(0, person.to_global(tgt), hand_offs[0], roll, 0.6)
			var ho: Vector3 = hand_offs[0]
			var tip := person.to_local((elbows[0] as Node3D).to_global(ho + ho.normalized() * hr * 1.4))
			var over := tip.y - (ml.y - 0.09)
			if over <= 0.0:
				break
			tgt += Vector3(0, -over, over * 0.6)
		if E.in < 1.0:
			_ease_arms(E.arms, 1.0, _smoother01(E.in))   # (the spoon arm eases below, once it is placed)
		hand = person.to_local((elbows[0] as Node3D).to_global(hand_offs[0]))
		lap.position = Vector3(hand.x * 0.8, hand.y + 0.045 / scale.y, hand.z)   # on top of a Tripo mitten
		if plated:   # flat on the mitten, so out from the coat
			lap.position.z += 0.045 * IN_LAP / scale.z
		lap.rotation.x = 0.0
	else:
		if E.from == null:
			E.from = lap.position
		var mouth_l := person.to_local((head as Node3D).to_global(mouth_off + Vector3(0, -0.013, -0.01)))
		var th := -1.05 * drink_k
		var rim_y := 0.08 * cos(th) + 0.104 * sin(th)
		var rim_z := 0.08 * sin(th) - 0.104 * cos(th)   # the rim nearest the face (bowl-local -z), after the tilt
		var to := Vector3(mouth_l.x, mouth_l.y - rim_y / scale.y, mouth_l.z - rim_z / scale.z + mouth_guard / scale.z)
		lap.position = (E.from as Vector3).lerp(to, minf(1.0, drink_k * 1.6))
		lap.rotation.x = th
		# a mitten on each side of the bowl (one under its foot pointed up the face and hid it), the elbows hanging down
		var hr := (skin.body.get("hand_r", 0.05) as float)
		var k := _smoother01(E.drink / 0.3)   # the free hand takes the bowl's side, then the one under it: only then is it lifted
		var k0 := _smoother01((E.drink - 0.1) / 0.25)
		elbow_side = lerpf(0.75, 0.0, k)
		for i in 2:
			var side := hand_side * (1.0 if i == 1 else -1.0)
			var wide := 0.05 if look_key() in WIDE_BEARD else 0.0   # round the big beard, or the cuffs stretch flat across it
			(elbows[i] as Node3D).rotation = Vector3.ZERO
			reach_arm(i, lap.to_global(Vector3(side * (0.085 + hr * 0.6 + wide), -0.005 - wide, 0.0)))
		elbow_side = 0.75
		_ease_arms(E.arms, k, k0)
	if spoon and not last:
		var fwd := global_basis.z.normalized()
		var upv := global_basis.y.normalized()
		var rgt := global_basis.x.normalized() * hand_side
		var soup_w := lap.global_position
		if lap_soup:
			soup_w = lap_soup.to_global(lap_soup.mesh.get_aabb().get_center())   # the surface mesh's origin is not at the bowl: use its centre
		elif plated:
			soup_w += upv * 0.025 * IN_LAP   # the food stands on the china
		var sc: float = seg_.call(0.0, 0.26)   # one loop through the soup, back to where it began: down, across, up
		var low := soup_w + rgt * (0.012 + 0.012 * cos(sc * TAU)) + fwd * (-0.014 * sin(sc * TAU)) + upv * (0.032 - 0.036 * sin(sc * PI) ** 2)
		var lips: Vector3 = (head as Node3D).to_global(mouth_off) + fwd * (0.055 * (1.0 - seg_.call(bt0 - 0.07, bt0)) if hot else 0.0)
		var by := low.lerp(lips, 0.7) + fwd * 0.05   # up in front of the face first, then in
		reach_held(1, low.lerp(by, up).lerp(by.lerp(lips, up), up), spoon_tip, lerpf(SPOON_LOW[0], SPOON_HIGH[0], up), lerpf(SPOON_LOW[1], SPOON_HIGH[1], up))
		if E.in < 1.0:
			_ease_arms(E.arms, _smoother01(E.in), 1.0)
	if spoon_blob:
		spoon_blob.visible = E.full
	if mouth:
		var o := 0.45 if blow else mouth_open
		mouth.visible = o > 0.05
		mouth.scale = Vector3(0.55 if blow else 0.85 + o * 0.3, 0.3 + o * 1.25, 0.4)
	if (last and E.hold > 2.4) or (plated and E.bite >= E.bites and E.ph < 0.3):
		eat = null
		head.rotation = Vector3.ZERO
		if mouth:
			mouth.scale.x = 1.0
		_drop_spoon()
		if lap:
			Sfx.play("plate_serve" if plated else "bowl_down", lap.global_position, 0.7)
			lap.queue_free()
			lap = null
		pose_sit(true, mgr.seat(seat).h)
		_course_done()


const SIPS := 4      ## of a mug, and bites of a cookie
const BITES := 3


## A mug or a cookie in front of them, for both mittens. The node's origin is the thing's own middle; `r` and `top` are its half depth and height.
func _take_snack() -> void:
	var what := String(course.item)
	var o := Hands.clone_item(what if what.begins_with("Item_") else "Treat_" + what)
	if o == null:
		return
	if not what.begins_with("Item_"):   # one of the two mugs on the tray
		var one := o.find_child("*_p1", true, false) as Node3D
		o.remove_child(one)
		one.owner = null
		o.free()
		o = one
	if what == "Item_mug":
		CocoaMug.dress(o, 1.0, int(course.get("mallows", 0)))
	var body := o.find_child("MugBody", true, false) as MeshInstance3D
	var b := _aabb(o) if body == null else Hands._rel(body, o) * body.get_aabb()
	var mid := b.get_center()
	if course.k == "mug":   # round, but for its handle: the mittens go to its sides
		if absf(mid.x - o.position.x) < 0.04:
			mid.x = o.position.x
		b.size.x = b.size.z
	snack = Node3D.new()
	snack.add_child(o)
	o.position -= mid
	person.add_child(snack)
	snack.scale = Vector3.ONE * IN_LAP / scale
	snack.set_meta("half", b.size * 0.5 * IN_LAP)


## Both mittens come to it, lift it to the lips for each sip or bite and take it down again. Of a cookie nothing is left; a mug is set aside.
func _snacking(dt: float) -> void:
	if eat == null:
		eat = {"ph": 0.0, "bite": 0, "arms": _arm_pose(), "in": 0.0, "had": 0.0, "lifts": 0}
	var E: Dictionary = eat
	var mug: bool = course.k == "mug"
	var all := SIPS if mug else BITES
	E.in = minf(1.0, E.in + dt / 1.1)
	if E.in > 0.7:
		E.ph += dt / (3.0 if mug else 2.6)
	if E.ph >= 1.0 and E.bite < all:
		E.ph = 0.0
		E.lifts += 1
	var up := _smoother01(E.ph / 0.3) * (1.0 - _smoother01((E.ph - 0.55) / 0.27))
	if E.ph > 0.42 and E.bite == E.lifts:
		E.bite += 1
		Sfx.play("eat_drink" if mug else "eat_soft", (head as Node3D).global_position, 0.6)
	E.had = move_toward(E.had, E.bite, dt / 0.35)
	var left := 1.0 - float(E.had) / all
	var half: Vector3 = snack.get_meta("half")
	var size := 1.0
	if mug:
		var top := snack.find_child("C*Top*", true, false) as Node3D
		if top:
			if not top.has_meta("y0"):
				top.set_meta("y0", top.position.y)
			top.position.y = float(top.get_meta("y0")) - 0.036 * (1.0 - left)
			top.visible = left > 0.02
	else:   # smaller with every bite
		size = maxf(0.01, pow(left, 0.6))
		snack.scale = Vector3.ONE * IN_LAP * size / scale
		snack.visible = left > 0.02
	var chew := (0.5 - 0.5 * cos(E.ph * TAU * 5.0)) * _smoother01((E.ph - 0.5) / 0.08) * (1.0 - _smoother01((E.ph - 0.85) / 0.15)) if not mug else 0.0
	var ek := 1.0 - exp(-dt * 7.0)
	head.rotation = head.rotation.lerp(Vector3(lerpf(0.14, -0.16 if mug else 0.0, up) + chew * 0.025, 0.0, 0.0), ek)
	torso.rotation.x = lerpf(torso.rotation.x, 0.02 + up * 0.04, ek)
	# at rest in front of the chest, clear of a scarf or a beard; up, its near rim is at the lips
	var ml := person.to_local((head as Node3D).to_global(mouth_off))
	var sh := person.to_local((arms[0] as Node3D).global_position)
	var low := Vector3(0.0, minf(sh.y - 0.16, ml.y - 0.3), ml.z + 0.13)
	var rim := torso.to_local(person.to_global(low))
	low.z += skin.clear(rim).z - rim.z
	var th := -(0.25 + 0.2 * (1.0 - left)) * up if mug else lerpf(0.5, 1.1, up)   # a cookie is held with its face to you
	var near := Vector3(0.0, half.y * cos(th) + half.z * size * sin(th), half.y * sin(th) - half.z * size * cos(th))
	var lips := ml + (Vector3(0.0, 0.0, mouth_guard) - near) / scale
	var at := low.lerp(lips, up)
	var side := half.x * size / scale.x + (skin.body.get("hand_r", 0.05) as float) * 0.5
	var fold := _hand_at(-BEND, hand_offs[1], (elbows[1] as Node3D).position).length()   # no nearer than an arm folds: a child's mittens stayed in the air past the mug
	at.z = maxf(at.z, sh.z + sqrt(maxf(0.0, fold * fold - (absf(sh.x) - side) ** 2 - (at.y - sh.y) ** 2)))
	elbow_side = 0.2
	for i in 2:
		(elbows[i] as Node3D).rotation = Vector3.ZERO
		reach_arm(i, person.to_global(at + Vector3(signf((arms[i] as Node3D).position.x) * side, 0.0, 0.0)))
	elbow_side = 0.75
	var right := person.to_local((elbows[1] as Node3D).to_global(hand_offs[1]))
	if E.in < 1.0:
		_ease_arms(E.arms, _smoother01(E.in))
	snack.position = at + person.to_local((elbows[1] as Node3D).to_global(hand_offs[1])) - right   # it comes up with the right mitten, then the left takes its other side
	snack.rotation.x = th
	if mouth:
		var o := maxf(0.3 * up if mug else 0.0, _smoother01((E.ph - 0.24) / 0.1) * (1.0 - _smoother01((E.ph - 0.42) / 0.06)) * 0.6 if not mug else 0.0)
		o = maxf(o, chew * 0.32)
		mouth.visible = o > 0.05
		mouth.scale = Vector3(0.85 + o * 0.3, 0.3 + o * 1.25, 0.4)
	if E.bite >= all and E.ph > 0.9:
		eat = null
		if mug:
			Sfx.play("cup_set", snack.global_position, 0.6)
		snack.queue_free()
		snack = null
		_course_done()


## 1.0 setSoupLevel(): the soup drops as they eat, shrinking about the bowl's centre so it never pokes through the sides.
func _soup_level(prog: float) -> void:
	if plated and lap:   # what is on the plate gets smaller
		for m in lap.get_children():
			var brew := m.find_child("CoffeeTop*", true, false) as Node3D
			if brew:   # a mug stays as big as it is: the coffee goes down in it
				brew.position.y = -0.036 * minf(1.0, prog)
				brew.visible = prog < 1.0
			elif m.visible and m.name != "Tray":
				if not m.has_meta("y0"):
					m.set_meta("y0", m.position.y)
				var k := lerpf(1.0, 0.45, minf(1.0, prog))
				m.scale = Vector3.ONE * k
				m.position.y = 0.009 * (1.0 - k) + m.get_meta("y0") * k   # still lying on the china
				m.visible = prog < 1.0
	if lap_soup == null:
		return
	if not lap_soup.has_meta("p0"):
		lap_soup.set_meta("p0", lap_soup.position)
		lap_soup.set_meta("c0", lap_soup.mesh.get_aabb().get_center())
	var p0: Vector3 = lap_soup.get_meta("p0")
	var c0: Vector3 = lap_soup.get_meta("c0")
	var k := 1.0 - minf(1.0, prog) * 0.24
	lap_soup.scale = Vector3(k, 1, k)
	lap_soup.position = Vector3(p0.x + c0.x * (1.0 - k), p0.y - minf(1.0, prog) * 0.03, p0.z + c0.z * (1.0 - k))


func say(text: String, dur := 3.4) -> void:
	speech = {"text": text, "shown": 0.0, "until": mgr.now + dur}
	talk_until = mgr.now + dur
	if bubble:
		bubble.speak(text)


# ---------------------------------------------------------------- sleep: the chair, the cot and the loft

## 1.0 goToSleep(): fed and every wish seen to is a paying guest; then to the cot, the loft or doze in the chair.
func go_to_sleep() -> void:
	if state == "fed":
		mgr.guest_helps(self)
	state = "asleep"
	Sfx.person("yawn", data, global_position + Vector3.UP * 1.1)
	_drop_spoon()
	for x in [lap, snack]:
		if x:
			x.queue_free()
	lap = null
	snack = null
	course = null
	queue.clear()
	var s: Dictionary = mgr.seat(seat)
	if not lying and anim != "tobed":
		pose_sit(true, s.h)
	if data.get("look", {}).get("costume", "") == "snowman":   # a snowman would melt in a bed: he sleeps out in the snow
		path = [Vector3(position.x, 0, position.z), mgr.seat_front(s)]
		if seat in SNOW_VIA:
			path.append(SNOW_VIA[seat])
		path.append_array([Potties.HUB] + Potties.DOOR + SNOW_BED)
		walk = null
		rise = true
		rise_h = s.h
		anim = "tosnow"
		add_to_group("walkers")
		mgr.toast(data.name + " hops outside to sleep in the snow.")
		return
	if seat == 3 and GameState.has_up("loft") and not lying:
		if scale.y > 1.05:
			mgr.toast(data.name + " eyes the loft ladder, then naps in the chair.")
			return   # too tall for the headroom up there
		_to_loft()
		return
	if not GameState.has_up("cot") or lying:
		return
	if seat == 1:
		if mgr.guests.any(func(x): return x != self and ((x.lying and not x.in_loft) or x.anim == "tobed")):
			return
		path = []   # already at the cot: shuffle along its edge and lie back the way a walker does, not snap flat
		climb = {"k": 0.18, "from": position, "q0": basis.get_rotation_quaternion(), "ph": 0.0, "seated": true}
		walk = null
		walk_done = true
		anim = "tobed"
		add_to_group("walkers")
		return
	# one sleeper per cot: anyone booked on it (seat 1), already lying there or walking over counts
	var cot_busy: bool = mgr.guests.any(func(x): return x != self and ((x.lying and not x.in_loft) or x.anim == "tobed" or x.seat == 1))
	if cot_busy or randf() > 0.6:
		return
	var from := position
	from.y = 0
	var sry: float = s.ry
	var front := Vector3(from.x + sin(sry) * 0.6, 0, from.z + cos(sry) * 0.6)
	var mid := Vector3(-1.0, 0, 0.7) if seat == 2 else Vector3(0.9, 0, -0.3)
	path = [from, front, mid, Vector3(-1.9, 0, 0.3), Vector3(-2.55, 0, 0.35), Vector3(-2.72, 0, 0.69)]
	climb = null
	walk = null
	walk_done = false
	rise = true
	rise_h = s.h
	anim = "tobed"
	t_arrive = 0.0
	add_to_group("walkers")
	mgr.toast(data.name + " yawns and heads for the guest cot.")


## The snowman's way to bed: across the room, out of the front door (it opens and shuts for him) and round to the yard snowman's side.
const SNOW_VIA := {1: Vector3(-1.6, 0, 0.3), 2: Vector3(-0.6, 0, 0.9)}   ## round the furniture, as Potties.start
const SNOW_BED := [Vector3(2.25, 0, 5.75), Vector3(4.6, 0, 6.2), Vector3(5.05, 0, 7.3)]
var _snow_door := {"opened": false}
var outside := false   ## asleep on his feet in the yard


func _to_snow(dt: float) -> void:
	var there := path_walk(dt, 0.85)
	position.y = Potties.inst._step(_snow_door, position) if Potties.inst else 0.0
	if there:
		rotation.y += _ang_diff(0.35, rotation.y) * minf(1.0, dt * 4.0)   # round to face the road
		if absf(_ang_diff(0.35, rotation.y)) < 0.03:
			anim = ""
			outside = true
			remove_from_group("walkers")


func _to_bed(dt: float) -> void:
	if not walk_done:
		walk_done = path_walk(dt, 0.75)
		if not walk_done:
			return
	if climb == null:
		climb = {"k": 0.0, "from": position, "q0": basis.get_rotation_quaternion(), "ph": 0.0}
	var C: Dictionary = climb
	C.k = minf(1.0, C.k + dt / 2.2)
	var k_turn := _smooth01(C.k / 0.22)
	var k_sit := _smooth01((C.k - 0.18) / 0.3)
	var k_lie := _smooth01((C.k - 0.52) / 0.48)
	var sit_pos := Vector3(-3.26, 0.02, 0.74)
	var lie_pos := Vector3(-3.55, 0.43 + 0.16 * scale.z, 1.21)
	var q_sit := Quaternion.from_euler(Vector3(0, PI / 2.0, 0))
	var q_lie := Quaternion.from_euler(Vector3(-PI / 2.0, 0, 0))
	if k_lie <= 0.0:
		basis = Basis(C.q0.slerp(q_sit, k_turn)).scaled(scale)
		position = C.from.lerp(sit_pos, k_sit)
		pose_sit_blend(1.0 if C.get("seated", false) else k_sit, 0.41)
		if k_sit <= 0.0 and k_turn < 1.0 and not C.get("seated", false):
			gait(C, dt, 0.0)
	else:
		basis = Basis(q_sit.slerp(q_lie, k_lie)).scaled(scale)
		position = sit_pos.lerp(lie_pos, k_lie)
		pose_sit_blend(1.0 - k_lie, 0.41)
		_hands_home(k_lie, true)
	if C.k >= 1.0:
		climb = null
		remove_from_group("walkers")
		lie_down()


func _lie_common() -> void:
	anim = ""
	lying = true
	for a in arms:
		a.visible = false
	pose_sit(false)
	for l in legs:
		l.rotation.x = 0.0
	rotation = Vector3(-PI / 2.0, 0, 0)
	_hands_home(1.0, true)
	if bubble:
		bubble.hide_all()


func lie_down() -> void:
	_lie_common()
	position = Vector3(-3.55, 0.43 + 0.16 * scale.z - _sink_in(), 1.21)
	bed_at = [-3.55, 0.0, 0.52]
	_quilt(true)


func lie_in_loft() -> void:
	_lie_common()
	in_loft = true
	var L: Dictionary = D.LOFT
	position = Vector3(L.bed[0], L.deckY + L.frame + 0.19 + 0.16 * scale.z - _sink_in(), L.bed[1] + 0.87)
	bed_at = [L.bed[0], L.deckY + L.frame + 0.17 - 0.41, L.bed[1] + 0.18]   # the drape is shaped for a mattress top at .41
	_quilt(false)


## A Tripo body is thicker than the quilt was shaped for (a slim one): its sweater, an apron's towel and big boots
## came through the top, so it lies a little into the mattress, as a body does.
func _sink_in() -> float:
	return 0.05


static var _bulk := {}   ## Tripo body mesh -> Vector3(half width, front, back) of its trunk and legs, at rest


## How much bigger a Tripo sleeper's quilt is, across and up: a pack, Santa's belly or the snowman's ball is far
## thicker than the slim body the quilt was shaped for, and came out through it.
func _quilt_fit() -> Vector2:
	var b := Vector3(0.2, 0.15, -0.12)
	for mi: MeshInstance3D in person.find_children("*", "MeshInstance3D", true, false):
		if mi.skin == null:
			continue
		if not _bulk.has(mi.mesh):
			var xf := person.global_transform.affine_inverse() * mi.global_transform
			var neck := (head as Node3D).position.y
			var r := Vector3(0, -INF, INF)
			for si in mi.mesh.get_surface_count():
				var arr := mi.mesh.surface_get_arrays(si)
				var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				var bo: PackedInt32Array = arr[Mesh.ARRAY_BONES]
				var we: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
				var per := bo.size() / maxi(1, vs.size())
				for v in vs.size():
					var arm := 0.0
					for k in per:
						var nm := String(mi.skin.get_bind_name(bo[v * per + k]))
						if nm.contains("Arm") or nm.contains("Elbow") or nm.contains("Fing") or nm.contains("Head"):
							arm += we[v * per + k]
					if arm > 0.3:
						continue
					var q := xf * vs[v]
					if q.y > neck:
						continue
					r = Vector3(maxf(r.x, absf(q.x)), maxf(r.y, q.z), minf(r.z, q.z))
			_bulk[mi.mesh] = r
		b = _bulk[mi.mesh]
	# the quilt was shaped round a body about 0.3 wide each side of its middle and 0.18 thick in front: past those it grows
	# (capped, so a wide one still lies on its bed and off the wall)
	return Vector2(clampf((b.x * scale.x + 0.05) / 0.33, 1.0, 1.5), clampf((b.y * scale.z + 0.07) / 0.21, 1.0, 1.8))


func _quilt(wall_neg_x: bool) -> void:
	if blanket == null:
		blanket = SleeperQuilt.make(mgr.guests.find(self) * 3 + 2, wall_neg_x)
		mgr.add_child(blanket)
	var qf := _quilt_fit()
	blanket.position = Vector3(bed_at[0], bed_at[1] - (qf.y - 1.0) * 0.22, bed_at[2])   # a taller quilt's hems stay down on the bed
	blanket.scale = Vector3(qf.x, qf.y, 1.12)
	blanket.visible = true


## The loft: the fourth guest walks to the ladder by the bed, climbs it hand over hand on the real rungs, knees up over the
## tie beam, sits on the edge of the bed up there and lies down under their quilt.
func _to_loft() -> void:
	var from := position
	from.y = 0
	path = [from, mgr.seat_front(mgr.seat(seat)), Vector3(-1.2, 0, 0.45), Vector3(0.9, 0, 0.2), Vector3(D.LOFT.foot[0], 0, D.LOFT.foot[1])]
	walk = null
	walk_done = false
	rise = true
	rise_h = mgr.seat(seat).h
	anim = "toloft"
	loft = {"ph": "walk", "k": 0.0, "gw": {"ph": 0.0}}
	add_to_group("walkers")
	mgr.toast(data.name + " climbs the ladder to bed.")


func _ladder_x(y: float) -> float:
	return D.LOFT.x0 + (D.LOFT.x1 - D.LOFT.x0) * y / D.LOFT.top


## Where a hand grips the ladder: on rung i (or the rail tops above the last rung), on the climber's left (0) or right (1).
func _loft_grip(i: int, side: int) -> Vector3:
	var y := minf(D.LOFT.top - 0.06, D.LOFT.rung0 + i * D.LOFT.rungStep)
	return Vector3(_ladder_x(y) - 0.035, y + 0.01, D.LOFT.foot[1] + (0.15 if side else -0.15))


## A rung for a foot (i < 0: the floor at its foot), the ball of the boot on its middle.
func _loft_foot(i: int) -> Vector3:
	if i < 0:
		return Vector3(position.x + 0.04, 0, D.LOFT.foot[1])
	var y: float = D.LOFT.rung0 + i * D.LOFT.rungStep + 0.02
	return Vector3(_ladder_x(y) - 0.045, y, D.LOFT.foot[1])


func _loft_climb(dt: float, t: float) -> void:
	var L: Dictionary = loft
	var LF: Dictionary = D.LOFT
	var steps := roundi(LF.climbTo / LF.rungStep)
	var bump := func(k: float, a: float, b: float) -> float: return sin(clampf((k - a) / (b - a), 0.0, 1.0) * PI)
	var hand_world := func(j: int) -> Vector3: return elbows[j].to_global(hand_offs[j])
	if L.ph == "walk":
		if not path_walk(dt, 0.75):
			return
		L.ph = "turn"
		L.k = 0.0
		L.ry0 = rotation.y
		return
	if L.ph == "turn":   # face the ladder, reach up to take hold of two rungs
		L.k = minf(1.0, L.k + dt / 0.7)
		rotation.y = L.ry0 + _ang_diff(PI / 2.0, L.ry0) * _smooth01(L.k)
		L.h0 = roundi((1.38 * scale.y - LF.rung0) / LF.rungStep)
		if L.k > 0.4:
			var r := _smooth01((L.k - 0.4) / 0.6)
			for j in 2:
				var tg := par(_loft_grip(L.h0 + j, j))
				reach_arm(j, hand_world.call(j).lerp(tg, r))
		if L.k >= 1.0:
			L.ph = "climb"
			L.k = 0.0
		return
	if L.ph == "climb":
		# one rung per step: a hand lets go and reaches two rungs up while the opposite foot lifts to the next rung
		L.k = minf(float(steps), L.k + dt / 0.72)
		var s := mini(steps - 1, int(floor(L.k)))
		var f: float = 1.0 if L.k >= steps else L.k - s
		var side := s % 2
		var reach := _smooth01(f / 0.42)
		var lift := _smooth01((f - 0.3) / 0.7)
		var y: float = (s + lift) * LF.rungStep
		position = Vector3(_ladder_x(y + 0.55) - 0.3, y, LF.foot[1])
		rotation = Vector3(0, PI / 2.0, 0)
		hip_lean(0.08, (1.0 if side else -1.0) * 0.06 * sin(f * PI))   # a slight lean in to the ladder
		for j in 2:
			var moves := ceili((s - j) / 2.0) if s > j else 0
			var i0: int = L.h0 + j + 2 * moves
			var tg := _loft_grip(i0, j)
			if side == j:
				tg = tg.lerp(_loft_grip(i0 + 2, j), reach)
				tg.x -= 0.09 * sin(reach * PI)   # off the rung, up, back on
			reach_arm(j, par(tg))
		# the feet stand on real rungs: the foot opposite the moving hand comes off its rung, clear of the ladder and up two
		var up := 1 - side
		var sw := _smooth01(f / 0.62)
		leg_ik(1 - up, _loft_foot(s - 1))
		var ft := _loft_foot(s - 2).lerp(_loft_foot(s), sw)
		ft.x -= 0.12 * sin(sw * PI)
		ft.y += 0.04 * sin(sw * PI)
		leg_ik(up, ft)
		head.rotation.x = -0.25 + 0.1 * sin(f * PI)
		if L.k >= steps:
			L.ph = "over"
			L.k = 0.0
			L.from = position
		return
	if L.ph == "over":   # up off the top of the ladder, a knee onto the beam, the other leg after it, down onto the rug
		L.k = minf(1.0, L.k + dt / 2.6)
		var k: float = L.k
		var top: float = LF.beamTop - 0.14
		var x := lerpf(L.from.x, LF.stand, _smooth01(k / 0.85))
		var y: float
		if k < 0.4:
			y = lerpf(L.from.y, top, _smooth01(k / 0.4))
		elif k < 0.68:
			y = top
		else:
			y = lerpf(top, LF.deckY, _smooth01((k - 0.68) / 0.32))
		position = Vector3(x, y, LF.foot[1])
		rotation = Vector3(0, PI / 2.0, 0)
		hip_lean(0.1 + 0.45 * bump.call(k, 0.1, 1.0), 0.0)   # ducking forward under the roof
		var b0: float = bump.call(k, 0.12, 0.74)
		var b1: float = bump.call(k, 0.36, 0.92)
		legs[0].rotation.x = -1.55 * b0
		knees[0].rotation.x = 0.2 + 1.75 * b0
		legs[1].rotation.x = (0.25 if k < 0.36 else 0.0) - 1.4 * b1
		knees[1].rotation.x = 0.2 + 1.85 * b1
		head.rotation.x = lerpf(-0.25, -0.1, k)
		if k < 0.7:   # hands from the rail tops onto the beam
			var r := _smooth01(k / 0.25)
			for j in 2:
				var from_h := _loft_grip(L.h0 + j + steps, j)
				var to_h := Vector3(LF.beamX + 0.02, LF.beamTop + 0.03, LF.foot[1] + (0.17 if j else -0.17))
				reach_arm(j, par(from_h.lerp(to_h, r)))
		else:
			var r := minf(1.0, dt * 6.0)
			for j in 2:
				arms[j].rotation = arms[j].rotation.lerp(Vector3(0, 0, _hang(j)), r)
			for e in elbows:
				e.rotation.x = lerpf(e.rotation.x, -0.25, r)
		if L.k >= 1.0:
			L.ph = "bed"
			L.k = 0.0
			L.from = position
			hip_lean(0.0, 0.0)
			for l in legs:
				l.rotation.x = 0.0
			for q in knees:
				q.rotation.x = 0.0
			head.rotation.x = 0.0
		return
	if L.ph == "bed":   # turn round on the rug, back up to the bed and sit on its edge, swing the legs up and lie back
		L.k = minf(1.0, L.k + dt / 3.2)
		var k_turn := _smooth01(L.k / 0.3)
		var k_sit := _smooth01((L.k - 0.22) / 0.3)
		var k_lie := _smooth01((L.k - 0.58) / 0.42)
		var h: float = LF.frame + 0.16
		var sit_pos := Vector3(LF.sit[0], LF.deckY + 0.02, LF.sit[1])
		var lie_pos := Vector3(LF.bed[0], LF.deckY + LF.frame + 0.19 + 0.16 * scale.z, LF.bed[1] + 0.87)
		var q_sit := Quaternion.from_euler(Vector3(0, -PI / 2.0, 0))
		var q_lie := Quaternion.from_euler(Vector3(-PI / 2.0, 0, 0))
		if k_lie <= 0.0:
			rotation = Vector3(0, PI / 2.0 + PI * k_turn, 0)   # turning round on the spot, then backing up to the bed
			position = L.from.lerp(sit_pos, k_sit)
			pose_sit_blend(k_sit, h)
			if k_sit <= 0.0:
				gait(L.gw, dt, 0.0)
		else:
			basis = Basis(q_sit.slerp(q_lie, k_lie)).scaled(scale)
			position = sit_pos.lerp(lie_pos, k_lie)
			pose_sit_blend(1.0 - k_lie, h)
			_hands_home(k_lie, true)
		if L.k >= 1.0:
			loft = null
			remove_from_group("walkers")
			lie_in_loft()


func _sleeping(dt: float, t: float) -> void:
	toss_t = (4.0 + randf() * 6.0 if toss_t < 0.0 else toss_t) - dt
	if toss_t <= 0.0:
		toss_t = 7.0 + randf() * 12.0
		var opts := [0.0, 0.24, -0.24, 0.12, -0.12] if lying else [-0.22, 0.22, 0.0]
		var n: float = pose
		while is_equal_approx(n, pose):
			n = opts[randi() % opts.size()]
		pose = n
	pose_now = lerpf(pose_now, pose, 1.0 - pow(0.25, dt))
	# drifting off takes a few seconds: the eyes droop and close, the head sinks, not all at once (it looked like fainting)
	doze_k = minf(1.0, doze_k + dt / 3.5)
	var dk := _smooth01(doze_k)
	face.doze(dt, _smooth01(doze_k * 1.4))
	var k := pose_now * dk
	var side := absf(k)
	if lying:
		rotation = Vector3(-PI / 2.0, k, 0)   # roll onto a side and back
		head.rotation = Vector3(sin(t * 0.3 + seat) * 0.05, 0.45 * signf(k if k != 0.0 else 1.0) * (0.4 + side), 0)
		legs[0].rotation.x = -side * 0.18
		legs[1].rotation.x = -side * 0.12
		knees[0].rotation.x = side * 0.3
		knees[1].rotation.x = side * 0.22
		arms[0].rotation = Vector3(0.08, 0, 0.04)
		arms[1].rotation = Vector3(0.08, 0, -0.04)
		for e in elbows:   # straight and slack at their sides, not still bent from the last gesture
			e.rotation.x = lerpf(e.rotation.x, -0.15, 1.0 - exp(-dt * 2.0))
		# a Tripo body's rest arms angle out, so those stuck out through the quilt: the hands lie by the hips
		for i in 2:   # each by its own hip: after a meal they were swapped, the arms crossed and the elbows stuck out
			reach_arm(i, _by_hip(i))
		legs[0].rotation.x += 0.14   # and the legs sink a little, so big boots' toes stay under the quilt's foot end
		legs[1].rotation.x += 0.14
		if blanket:   # the blanket rides with the sleeper
			blanket.rotation.z = -k * 0.12
			var qf := _quilt_fit()
			blanket.position = Vector3(bed_at[0] + k * 0.05, bed_at[1] + side * 0.04 - (qf.y - 1.0) * 0.22, bed_at[2])
			blanket.scale = Vector3((1 + side * 0.2) * qf.x, (1 + side * 0.45) * qf.y, 1.12)
	elif outside:   # standing, his head sunk on his scarf
		head.rotation.x = lerpf(head.rotation.x, (0.2 + sin(t * 0.5) * 0.03) * dk, 1.0 - pow(0.1, dt))
		head.rotation.z = lerpf(head.rotation.z, k * 0.4, 1.0 - pow(0.1, dt))
	else:
		head.rotation.x = lerpf(head.rotation.x, (0.35 + sin(t * 0.5 + seat) * 0.04) * dk, 1.0 - pow(0.1, dt))   # nod and slump to one side
		head.rotation.z = lerpf(head.rotation.z, (0.15 + k) * dk, 1.0 - pow(0.1, dt))
		torso.rotation.z = k * 0.25
		# the hands sink slowly into the lap as they drift off (they stayed where the last gesture left them)
		if face.hands == null:
			face.hands = {"L": Vector3(0.13, 0.72, 0.24), "R": Vector3(-0.13, 0.72, 0.24), "ty0": torso.position.y}
		var hk := 1.0 - exp(-dt * 1.2)
		var cross: bool = hash(String(data.name)) % 3 == 1 and carry_at != "lap"   # one in three folds their arms over their belly
		face.hands.L = face.hands.L.lerp(Vector3(-0.07, 0.84, 0.25) if cross else face._want([0.09, 0.72, 0.22], 0.0), hk)
		face.hands.R = face.hands.R.lerp(Vector3(0.07, 0.80, 0.27) if cross else face._want([-0.09, 0.72, 0.22], 0.0), hk)
		elbow_side = 0.12   # the elbows hang by their sides: out wide they slept like gorillas (Christian)
		reach_arm(0, torso.to_global(face.hands.L))
		reach_arm(1, torso.to_global(face.hands.R))
		elbow_side = 0.75
	if doze_k < 0.6:
		return   # the z's start once they are really asleep
	z_t -= dt
	if z_t <= 0.0:
		z_t = 1.5 + randf() * 0.9
		mgr.zzz(head.global_position + Vector3(0.05, 0.2, 0))
		if hash(String(data.name)) % 3 == 0 and randf() < 0.4:   # one in three snores, and not at every z
			Sfx.person("snore", data, head.global_position, 0.8)
		elif randf() < 0.025:
			Sfx.play("bed_turn", head.global_position, 0.17)


func free_extras() -> void:
	if carry and is_instance_valid(carry):
		carry.queue_free()
	if blanket and is_instance_valid(blanket):
		blanket.queue_free()
	if bubble and is_instance_valid(bubble):
		bubble.queue_free()


## Visible within the person (the guest node itself may be hidden while it is still on the road).
func shown(n: Node3D) -> bool:
	while n != null and n != self:
		if not n.visible:
			return false
		n = n.get_parent() as Node3D
	return true
